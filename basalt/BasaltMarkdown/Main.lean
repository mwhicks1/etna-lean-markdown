import EtnaLean.Runner
/-!
# `etna_basalt`: the lean-markdown workload's runner, with Basalt strategies

    lake exe etna_basalt Markdown active <property|all> <strategy> [--seed N] [--attempts N]

For each selected property, runs the fuzz executable `fuzz-run/basalt_fuzz` (`FuzzMain.lean`,
built by Basalt's `fuzz-run/build.sh`) once, with the strategy's backend and flags, and prints one
JSON line, as etna-lean-lib's `Etna.runMain` does.

Strategies (Basalt's `fuzz-run/README.md`):
- `basaltRandom`: `--backend=io-cov`, random testing in the fuzz executable, with coverage counted
  as the fuzzing backend counts it, so that its speed is comparable to the others';
- `basaltFuzz`: `--backend=fuzz`, coverage-guided fuzzing with libFuzzer;
- `basaltFuzzCmp`: `--backend=fuzz --cmp`, fuzzing that plants values from the code's comparisons;
- `basaltHybridCmp`: `--backend=fuzz --hybrid --cmp`, random and fuzzing rounds in turn, with
  `--cmp`.

`--seed N` becomes `-seed=N`, except `0`, which libFuzzer and Basalt read as "pick a random seed":
it becomes `-seed=2147483648`, outside the seeds Etna gives (below 2^31).

There is no test budget by default: as in most Etna workloads, a trial runs until it finds the bug
or the experiment's `timeout` stops it. Basalt's random backend runs 100000 tests when given no
`-runs`, so `-runs=2147483647` (libFuzzer's largest) is passed, which no trial reaches in practice.
`--attempts N`, for runs by hand, passes `-runs=N` instead.

The result is read from the executable's exit code and output: `0` is a pass; `77` with Basalt's
failure report is a failure (or, with "gave up", too many discards); any other end, such as a
crash or libFuzzer's time or memory limit, is `Aborted`.

`size` is `null`: the generator takes no size. `gen_errors` is always 0. `discards` is `null` when
the output does not give it (a fuzzing campaign that passed). The counterexample is the input's
`repr`: the first line of Basalt's `counterexample` field (`FuzzMain.lean`).
-/

namespace BasaltMarkdown

/-- libFuzzer's largest `-runs` (a C `int`): no trial reaches it before a timeout. -/
def noBudget : Nat := 2147483647

def properties : List String :=
  ["InlineParagraph", "InlineParagraphMath", "LabelCaseFold2", "NoNulFromReference",
   "FlankingPunctuationClass2", "BlankDocument", "CodeLiteralLines", "ListWellFormed",
   "CodeSpanNoLineEnding", "SoftBreakSpaces", "ContentTrimmed", "NoBreakAtBlockEnd",
   "NoMathParseDocument", "ParseDocumentWithTotal", "MathSpanNoLineEnding"]

/-- Each strategy's backend flag and the Basalt flags that follow the property name. -/
def strategies : List (String × String × List String) :=
  [("basaltPlain", "--backend=io", []),
   ("basaltBytes", "--backend=bytes", []),
   ("basaltRandom", "--backend=io-cov", []),
   ("basaltFuzz", "--backend=fuzz", []),
   ("basaltFuzzCmp", "--backend=fuzz", ["--cmp"]),
   ("basaltHybrid", "--backend=fuzz", ["--hybrid"]),
   ("basaltHybridCmp", "--backend=fuzz", ["--hybrid", "--cmp"])]

/-- The fuzz executable: `fuzz-run/basalt_fuzz` in this package, found from this executable's own
path (`<package>/.lake/build/bin/etna_basalt`), so the runner works from any directory. -/
def fuzzExe : IO System.FilePath := do
  let some pkg := (← IO.appPath).parent >>= (·.parent) >>= (·.parent) >>= (·.parent)
    | throw (IO.userError "cannot find the package from this executable's path")
  return pkg / "fuzz-run" / "basalt_fuzz"

/-- The uninstrumented executable `basalt_plain`, beside this one (`basaltPlain`). -/
def plainExe : IO System.FilePath := do
  let some bin := (← IO.appPath).parent
    | throw (IO.userError "cannot find this executable's directory")
  return bin / "basalt_plain"

def contains (s part : String) : Bool := (s.splitOn part).length > 1

/-- The text after `label` (padded with spaces, then `:`) on the first line that starts with it. -/
def field (out label : String) : Option String :=
  (out.splitOn "\n").findSome? fun l =>
    if l.startsWith label then
      let rest := (l.drop label.length).trimLeft
      if rest.startsWith ":" then some (rest.drop 1).trimLeft.toString else none
    else none

/-- The leading number of `s`. -/
def leadingNat (s : String) : Option Nat :=
  (s.takeWhile Char.isDigit).toString.toNat?

/-- The number before `" discarded"` in `s`, as in `84 (3 discarded)`. -/
def discardsIn (s : String) : Option Nat :=
  match s.splitOn " discarded" with
  | before :: _ :: _ => ((before.splitOn "(").getLast!).toNat?
  | _ => none

/-- How many tests a passing campaign ran: `[basalt] <label>: N runs, no counterexample (D
discarded)` from `io-cov`, or `[basalt] runs N, …` from a fuzzing campaign. -/
def passCounts (out : String) : Option Nat × Option Nat :=
  let lines := out.splitOn "\n"
  let tag := " runs, no counterexample"
  match lines.find? (fun l => l.startsWith "[basalt]" && contains l tag) with
  | some l => (((l.splitOn tag).head!.splitOn " ").getLast!.toNat?, discardsIn l)
  | none =>
    match lines.find? (·.startsWith "[basalt] runs ") with
    | some l => (leadingNat (l.drop "[basalt] runs ".length).toString, none)
    | none => (none, none)

def optNat : Option Nat → String
  | some n => toString n
  | none => "null"

structure Result where
  status : String
  tests : Option Nat
  discards : Option Nat
  counterexample : Option String

/-- Read a campaign's result from its exit code and its output (stdout and stderr together). -/
def readResult (code : UInt32) (out : String) : Result :=
  let failed := contains out "*** BASALT PROPERTY FAILED ***"
  let runs := field out "runs"
  let tests := runs >>= leadingNat
  let discards := runs >>= discardsIn
  match code, failed, field out "counterexample" with
  | 0, _, _ => let (t, d) := passCounts out; ⟨"Passed", t, d, none⟩
  | 77, true, some c =>
    if c.startsWith "none" then ⟨"GaveUp", tests, discards, none⟩
    -- the property's message is the input's `repr`, then its reason on the next line
    else ⟨"FoundBug", tests, discards, some c⟩
  | _, _, _ => ⟨"Aborted", tests, discards, none⟩

def runMain (args : List String) : IO UInt32 := do
  match args with
  | w :: v :: p :: s :: rest =>
    if w != "Markdown" then IO.eprintln s!"unknown workload {w}"; return 2
    if v != "active" then IO.eprintln s!"unknown variant {v}"; return 2
    -- `<strategy>Lex` is `<strategy>` on the generator's lexical rung (BASALT_CHARSET=lex)
    let (sb, lex) := if s.endsWith "Lex" then ((s.dropEnd 3).toString, true) else (s, false)
    let some (_, backend, flags) := strategies.find? (·.1 == sb)
      | IO.eprintln s!"unknown strategy {s}"; return 2
    let sel := if p == "all" then properties else properties.filter (· == p)
    if sel.isEmpty then IO.eprintln s!"unknown property {p}"; return 2
    let seed := Etna.flag rest "--seed" 0
    -- `--attempts`, if given; otherwise no budget (`noBudget`, reported as `null`)
    let attempts? := if rest.contains "--attempts" then some (Etna.flag rest "--attempts" 0)
      else none
    let exe ← if sb == "basaltPlain" || sb == "basaltBytes" then plainExe else fuzzExe
    unless ← exe.pathExists do
      IO.eprintln s!"{exe} is missing: build it (steps.json's build steps)"; return 2
    for name in sel do
      -- libFuzzer writes a failing input to a file: it goes to a folder of its own, removed after
      let dir ← IO.FS.createTempDir
      let argv := #[backend, name] ++ flags.toArray ++
        #[s!"-seed={if seed == 0 then 2147483648 else seed}", s!"-runs={attempts?.getD noBudget}",
          s!"-artifact_prefix={dir}/"]
      let t0 ← IO.monoNanosNow
      let env : Array (String × Option String) := if lex then #[("BASALT_CHARSET", some "lex")] else #[]
      let o ← IO.Process.output { cmd := exe.toString, args := argv, env := env }
      let t1 ← IO.monoNanosNow
      IO.FS.removeDirAll dir
      if o.exitCode == 2 then
        IO.eprintln s!"usage error from {exe}:\n{o.stderr}"; return 2
      let r := readResult o.exitCode (o.stdout ++ "\n" ++ o.stderr)
      let secs := (Float.ofNat (t1 - t0)) / 1e9
      let cex := match r.counterexample with
        | some c => "[" ++ Etna.jsonStr c ++ "]"
        | none => "null"
      IO.println <| "{" ++ ", ".intercalate [
        s!"\"variant\": {Etna.jsonStr v}", s!"\"property\": {Etna.jsonStr name}",
        s!"\"strategy\": {Etna.jsonStr s}", s!"\"seed\": {seed}", "\"size\": null",
        s!"\"attempts\": {optNat attempts?}", s!"\"tests\": {optNat r.tests}",
        s!"\"discards\": {optNat r.discards}", "\"gen_errors\": 0",
        s!"\"status\": {Etna.jsonStr r.status}", s!"\"foundbug\": {r.status == "FoundBug"}",
        s!"\"time_s\": {secs}", s!"\"counterexample\": {cex}"] ++ "}"
    return 0
  | _ =>
    IO.eprintln
      "usage: etna_basalt Markdown active <property|all> <strategy> [--seed N] [--attempts N]"
    return 2

end BasaltMarkdown

def main (args : List String) : IO UInt32 := BasaltMarkdown.runMain args
