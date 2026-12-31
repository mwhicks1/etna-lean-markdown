import BasaltMarkdown.InputTypes
import BasaltMarkdown.InputConstraints
import Basalt.Combinators

namespace BenchGens

/-! Size bounds (stated in coverage). -/
def strBound : Nat := 8      -- free-text pieces
def anyBound : Nat := 40     -- whole "any string" documents
def seqBound : Nat := 5      -- inline elements / blocks / lines / items
def runBound : Nat := 6      -- extra delimiter run length beyond the minimum
def depthBound : Nat := 2    -- nesting depth of containers / emphasis / link text

/-- Uniform pick from a list (first element when input runs out). -/
def pick [Gen G] [Inhabited α] (xs : List α) : G α := do
  let i ← chooseNat 0 (xs.length - 1)
  pure (xs.getD i default)

/-- A Unicode scalar value, uniform. -/
def uniformChar [Gen G] : G Char := do
  let n ← chooseNat 0 (0x10FFFF - 0x800)
  let c := if n < 0xD800 then n else n + 0x800
  pure (Char.ofNat c)

/-- The character classes CommonMark distinguishes (spec 2.1, 2.3): line endings, space and tab,
ASCII punctuation, ASCII letters, digits, U+0000, Unicode whitespace beyond ASCII (Zs), and Unicode
punctuation beyond ASCII. The last is approximated by its main blocks (Latin-1 punctuation and
symbols, General Punctuation, CJK Symbols and Punctuation), since Lean has no category tables. Any
other scalar value is the ninth class, `uniformChar`. -/
def lexClasses : List (List Char) :=
  let r (a b : Nat) := (List.range' a (b - a + 1)).map Char.ofNat
  [['\n', '\r'], [' ', '\t'], "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~".toList,
   "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".toList, "0123456789".toList,
   [Char.ofNat 0],
   ([0xA0, 0x1680] ++ List.range' 0x2000 11 ++ [0x202F, 0x205F, 0x3000]).map Char.ofNat,
   r 0xA1 0xBF ++ [Char.ofNat 0xD7, Char.ofNat 0xF7] ++ r 0x2010 0x2027 ++ r 0x2030 0x205E ++
     r 0x3001 0x3003 ++ r 0x3008 0x3011]

/-- The lexical rung: one of the nine classes uniformly, then a character of it uniformly. -/
def lexChar [Gen G] : G Char := do
  let k ← chooseNat 0 lexClasses.length
  match lexClasses[k]? with
  | some cs => pick cs
  | none => uniformChar

/-- The ladder's rung, set for a whole run by `BASALT_CHARSET` (the runner's `…Lex` strategies):
`lex` draws every character by `lexChar`, otherwise uniformly. -/
initialize charsetLex : Bool ← do return (← IO.getEnv "BASALT_CHARSET") == some "lex"

/-- A character, by the run's rung (`charsetLex`). -/
def anyChar [Gen G] : G Char :=
  if charsetLex then lexChar else uniformChar

def anyStringN [Gen G] (b : Nat) : G String := do
  let cs ← listOfMaxLength b anyChar
  pure (String.mk cs)

def anyString [Gen G] : G String := anyStringN strBound

def insertSorted (x : Nat) : List Nat → List Nat
  | [] => [x]
  | y :: ys => if x ≤ y then x :: y :: ys else y :: insertSorted x ys

/-- Code points (all below 0xD800, distinct) that the format forbids, sorted ascending. -/
def sortedBad (bad : List Nat) : List Nat :=
  (bad.eraseDups).foldr insertSorted []

/-- A Unicode scalar value uniform over all scalar values except `bad`
(each `bad` code point below 0xD800). -/
def charAvoidN [Gen G] (bad : List Nat) : G Char :=
  if charsetLex then suchThat lexChar (fun c => !bad.contains c.toNat) else do
  let sb := sortedBad bad
  let i ← chooseNat 0 (0x10FFFF - 0x800 - sb.length)
  let j := sb.foldl (fun j b => if j ≥ b then j + 1 else j) i
  pure (Char.ofNat (if j < 0xD800 then j else j + 0x800))

/-- Any string avoiding the given code points: length uniform 0..strBound, each character
uniform over the allowed scalar values. -/
def strAvoidN [Gen G] (bad : List Nat) : G String := do
  let cs ← listOfMaxLength strBound (charAvoidN bad)
  pure (String.mk cs)

def strAvoid [Gen G] (bad : List Char) : G String := strAvoidN (bad.map Char.toNat)

/-- ASCII control characters and space (0..32) and DEL. -/
def ctrlSpace : List Nat := List.range 33 ++ [127]

def rep (n : Nat) (s : String) : String := String.join (List.replicate n s)

def lineEnd [Gen G] : G String := pick ["\n", "\r", "\r\n"]

def indent03 [Gen G] : G String := do
  let n ← chooseNat 0 3
  pure (rep n " ")

def spTab [Gen G] : G String := do
  let cs ← listOfMaxLength 3 (pick [' ', '\t'])
  pure (String.mk cs)

def asciiPunct : List Char := "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~".toList
def asciiLetters : List Char := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".toList
def digits : List Char := "0123456789".toList
def hexDigits : List Char := "0123456789abcdefABCDEF".toList

def repeatG [Gen G] (g : G α) : Nat → G (List α)
  | 0 => pure []
  | n + 1 => do
    let x ← g
    let xs ← repeatG g n
    pure (x :: xs)

/-- Uniform in `lo..hi` (assumes `lo ≤ hi`). -/
def range [Gen G] (lo hi : Nat) : G Nat := do
  let k ← chooseNat 0 (hi - lo)
  pure (lo + k)

def wordOf [Gen G] (alphabet : List Char) (lo hi : Nat) : G String := do
  let n ← range lo hi
  let cs ← repeatG (pick alphabet) n
  pure (String.mk cs)

/-- Joins lines with randomly chosen line endings. -/
def joinLines [Gen G] : List String → G String
  | [] => pure ""
  | [l] => pure l
  | l :: ls => do
    let e ← lineEnd
    let r ← joinLines ls
    pure (l ++ e ++ r)

/-! ## Inline content -/

def escapeG [Gen G] : G String :=
  oneOf [fun _ => do let c ← pick asciiPunct; pure ("\\" ++ c.toString),
         fun _ => do let c ← anyChar; pure ("\\" ++ c.toString)]

def entityG [Gen G] : G String :=
  oneOf [fun _ => do
           let n ← wordOf asciiLetters 1 runBound
           pure ("&" ++ n ++ ";"),
         fun _ => do let d ← wordOf digits 1 7; pure ("&#" ++ d ++ ";"),
         fun _ => do
           let x ← pick ["x", "X"]
           let d ← wordOf hexDigits 1 6
           pure ("&#" ++ x ++ d ++ ";"),
         fun _ => do
           -- other (literal) forms: missing ';' or empty number
           oneOf [fun _ => do let n ← wordOf asciiLetters 1 runBound; pure ("&" ++ n),
                  fun _ => pure "&#;",
                  fun _ => pure "&#x;"]]

def codeSpanG [Gen G] : G String := do
  let n ← chooseNat 1 3
  let c ← strAvoid ['`']
  pure (rep n "`" ++ c ++ rep n "`")

def destG [Gen G] : G String :=
  oneOf [fun _ => do let d ← strAvoid ['<', '>', '\n', '\r']; pure ("<" ++ d ++ ">"),
         fun _ => strAvoidN (ctrlSpace ++ ['('.toNat, ')'.toNat])]

def titleG [Gen G] : G String :=
  oneOf [fun _ => do let t ← strAvoid ['"']; pure ("\"" ++ t ++ "\""),
         fun _ => do let t ← strAvoid ['\'']; pure ("'" ++ t ++ "'"),
         fun _ => do let t ← strAvoid ['(', ')']; pure ("(" ++ t ++ ")")]

def labelG [Gen G] : G String := do
  let l ← strAvoid ['[', ']', '\\']
  pure ("[" ++ l ++ "]")

/-- Open / closing tags: input-structure.md gives no tag format, so each is any string. -/
def openTagG [Gen G] : G String := anyString

def closeTagG [Gen G] : G String := anyString

def rawHtmlG [Gen G] : G String :=
  oneOf [fun _ => openTagG,
         fun _ => closeTagG,
         fun _ => do let c ← strAvoid ['-', '>']; pure ("<!--" ++ c ++ "-->"),
         fun _ => do let c ← strAvoid ['?']; pure ("<?" ++ c ++ "?>"),
         fun _ => do
           let a ← pick asciiLetters
           let c ← strAvoid ['>']
           pure ("<!" ++ a.toString ++ c ++ ">"),
         fun _ => do let c ← strAvoid [']']; pure ("<![CDATA[" ++ c ++ "]]>")]

def autolinkG [Gen G] : G String :=
  oneOf [fun _ => do
           let a ← pick asciiLetters
           let r ← wordOf (asciiLetters ++ digits ++ ['+', '.', '-']) 1 31
           let rest ← strAvoidN (ctrlSpace ++ ['<'.toNat, '>'.toNat])
           pure ("<" ++ a.toString ++ r ++ ":" ++ rest ++ ">"),
         fun _ => do
           -- e-mail form: `<` address `>`; the address format is not given, so any string
           let u ← anyString
           pure ("<" ++ u ++ ">")]

def breakG [Gen G] : G String := do
  let e ← lineEnd
  oneOf [fun _ => do let k ← chooseNat 2 (2 + runBound); pure (rep k " " ++ e),
         fun _ => pure ("\\" ++ e),
         fun _ => pure e]

def mathG [Gen G] : G String :=
  oneOf [fun _ => do let c ← strAvoid ['$']; pure ("$" ++ c ++ "$"),
         fun _ => do let c ← strAvoid ['$']; pure ("$$" ++ c ++ "$$"),
         fun _ => do
           -- `$` that does not form a span
           oneOf [fun _ => do
                    let a ← pick (asciiLetters ++ digits)
                    let c ← strAvoid ['$']
                    pure (a.toString ++ "$" ++ c ++ "$"),
                  fun _ => do
                    let a ← pick (asciiLetters ++ digits)
                    let c ← strAvoid ['$']
                    pure ("$" ++ c ++ "$" ++ a.toString)]]

def leafInline [Gen G] (math : Bool) : G String :=
  if math then
    oneOf [fun _ => anyString, fun _ => escapeG, fun _ => entityG, fun _ => codeSpanG,
     fun _ => autolinkG, fun _ => rawHtmlG, fun _ => breakG, fun _ => mathG]
  else
    oneOf [fun _ => anyString, fun _ => escapeG, fun _ => entityG, fun _ => codeSpanG,
     fun _ => autolinkG, fun _ => rawHtmlG, fun _ => breakG]

mutual
/-- One inline element; `d` bounds the nesting depth. -/
def inlineG [Gen G] (math : Bool) : Nat → G String
  | 0 => leafInline math
  | d + 1 => do
    -- uniform over the inline cases (10, or 11 with math)
    let k ← if math then chooseNat 0 10 else chooseNat 0 9
    if k == 10 then mathG
    else if k == 1 then escapeG
    else if k == 2 then entityG
    else if k == 3 then codeSpanG
    else if k == 4 then do
         let c ← pick ["*", "_"]
         let n ← chooseNat 1 3
         let inner ← inlinesG math d
         pure (rep n c ++ inner ++ rep n c)
    else if k == 5 then linkG math d
    else if k == 6 then do let l ← linkG math d; pure ("!" ++ l)
    else if k == 7 then autolinkG
    else if k == 8 then rawHtmlG
    else if k == 9 then breakG
    else anyString
termination_by d => (d, 0)

def linkG [Gen G] (math : Bool) (d : Nat) : G String := do
  let t ← inlinesG math d
  oneOf [fun _ => do
           -- destination: either documented form; its length may be 0 by uniform drawing
           let dest ← destG
           -- title optional (documented): absent / present
           let ttl ← oneOf [fun _ => pure "", fun _ => do let x ← titleG; pure (" " ++ x)]
           pure ("[" ++ t ++ "](" ++ dest ++ ttl ++ ")"),
         fun _ => do let l ← labelG; pure ("[" ++ t ++ "]" ++ l),
         fun _ => do let l ← labelG; pure (l ++ "[]"),
         fun _ => labelG]
termination_by (d, 2)

def inlinesG [Gen G] (math : Bool) (d : Nat) : G String := do
  let n ← range 0 seqBound
  let xs ← repeatG (inlineG math d) n
  pure (String.join xs)
termination_by (d, 1)
end

/-! ## Blocks (each block is a list of lines) -/

def thematicBreakG [Gen G] : G (List String) := do
  let i ← indent03
  let c ← pick ["-", "_", "*"]
  let n ← chooseNat 3 (3 + runBound)
  let parts ← repeatG (do let s ← spTab; pure (c ++ s)) n
  pure [i ++ String.join parts]

/-- Text inside one line: any string without line-ending characters (uniform length 0..strBound,
uniform over the other scalar values). -/
def lineText [Gen G] : G String := strAvoid ['\n', '\r']

def oneLine (s : String) : String :=
  String.mk (s.toList.filter (fun c => c != '\n' && c != '\r'))

def atxG [Gen G] (math : Bool) : G (List String) := do
  let i ← indent03
  let n ← chooseNat 1 6
  let sp ← pick [" ", "\t"]
  let c ← inlinesG math depthBound
  let close ← oneOf [fun _ => pure "",
                     fun _ => do
                       let k ← chooseNat 1 (1 + runBound)
                       let s ← spTab
                       pure (" " ++ rep k "#" ++ s)]
  pure [i ++ rep n "#" ++ sp ++ oneLine c ++ close]

def paraLinesG [Gen G] (math : Bool) : G (List String) := do
  let n ← range 1 seqBound
  repeatG (inlinesG math depthBound) n

def setextG [Gen G] (math : Bool) : G (List String) := do
  let ls ← paraLinesG math
  let i ← indent03
  let c ← pick ["=", "-"]
  let n ← chooseNat 1 (1 + runBound)
  let s ← spTab
  pure (ls ++ [i ++ rep n c ++ s])

def indentedCodeG [Gen G] : G (List String) := do
  let n ← range 1 seqBound
  repeatG (oneOf
    [fun _ => do
       let ind ← pick ["    ", "\t"]
       let extra ← indent03
       let t ← lineText
       pure (ind ++ extra ++ t),
     fun _ => spTab]) n

def fencedG [Gen G] : G (List String) := do
  let i ← chooseNat 0 3
  let c ← pick ["`", "~"]
  let n ← chooseNat 3 (3 + runBound)
  let info ← oneOf [fun _ => pure "",
                    fun _ => (if c == "`" then strAvoid ['`', '\n', '\r'] else lineText)]
  let body ← listOfMaxLength seqBound lineText
  let close ← oneOf [fun _ => do
                       let k ← chooseNat n (n + runBound)
                       let j ← indent03
                       let s ← spTab
                       pure [j ++ rep k c ++ s],
                     fun _ => pure []]
  pure ([rep i " " ++ rep n c ++ info] ++ body ++ close)

def blockTagNames : List String :=
  -- exactly the examples input-structure.md gives for start condition 6
  ["div", "table", "p", "ul", "h1"]

def caseVary [Gen G] (s : String) : G String := do
  let cs ← s.toList.mapM (fun c => pick [c.toLower, c.toUpper])
  pure (String.mk cs)

def htmlBodyLines [Gen G] : G (List String) :=
  listOfMaxLength seqBound lineText

def htmlBlockG [Gen G] : G (List String) := do
  let i ← indent03
  let ls ← oneOf
    [fun _ => do
       let t ← pick ["pre", "script", "style", "textarea"]
       let t ← caseVary t
       let after ← pick [" ", "\t", ">", ""]
       let b ← htmlBodyLines
       pure (["<" ++ t ++ after] ++ b ++ ["</" ++ t ++ ">"]),
     fun _ => do let b ← htmlBodyLines; pure (["<!--"] ++ b ++ ["-->"]),
     fun _ => do let b ← htmlBodyLines; pure (["<?"] ++ b ++ ["?>"]),
     fun _ => do
       let a ← pick asciiLetters
       let b ← htmlBodyLines
       pure (["<!" ++ a.toString] ++ b ++ [">"]),
     fun _ => do let b ← htmlBodyLines; pure (["<![CDATA["] ++ b ++ ["]]>"]),
     fun _ => do
       let t ← pick blockTagNames
       let t ← caseVary t
       let sl ← pick ["<", "</"]
       let after ← pick [" ", "\t", "", ">", "/>"]
       let b ← htmlBodyLines
       pure ([sl ++ t ++ after] ++ b),
     fun _ => do
       let tg ← oneOf [fun _ => openTagG, fun _ => closeTagG]
       let s ← spTab
       let b ← htmlBodyLines
       pure ([tg ++ s] ++ b)]
  match ls with
  | [] => pure []
  | l :: rest => pure ((i ++ l) :: rest)

def linkRefDefG [Gen G] : G (List String) := do
  let i ← indent03
  let l ← labelG
  let d ← destG
  let t ← oneOf [fun _ => pure [""],
                 fun _ => do let x ← titleG; pure [" " ++ x],
                 fun _ => do let x ← titleG; pure ["", x]]
  match t with
  | [a] => pure [i ++ l ++ ":" ++ " " ++ d ++ a]
  | _ => pure [i ++ l ++ ":" ++ " " ++ d, String.join (t.drop 1)]

def blankG [Gen G] : G String := spTab

def prefixLines (first rest : String) : List String → List String
  | [] => [first]
  | l :: ls => (first ++ l) :: ls.map (fun x => rest ++ x)

def leafBlockG [Gen G] (math : Bool) : G (List String) := oneOf
    [fun _ => thematicBreakG,
     fun _ => atxG math,
     fun _ => setextG math,
     fun _ => indentedCodeG,
     fun _ => fencedG,
     fun _ => htmlBlockG,
     fun _ => linkRefDefG,
     fun _ => paraLinesG math,
     fun _ => do let s ← blankG; pure [s]]

mutual
def blockG [Gen G] (math : Bool) : Nat → G (List String)
  | 0 => leafBlockG math
  | d + 1 => oneOf
    [fun _ => thematicBreakG,
     fun _ => atxG math,
     fun _ => setextG math,
     fun _ => indentedCodeG,
     fun _ => fencedG,
     fun _ => htmlBlockG,
     fun _ => linkRefDefG,
     fun _ => paraLinesG math,
     fun _ => do let s ← blankG; pure [s],
     fun _ => do
       let ls ← blocksG math d
       let i ← indent03
       let sp ← pick ["", " "]
       pure (prefixLines (i ++ ">" ++ sp) (i ++ ">" ++ sp) ls),
     fun _ => listG math d]
termination_by d => (d, 0)

def listG [Gen G] (math : Bool) (d : Nat) : G (List String) := do
  let ordered ← pick [false, true]
  let bullet ← pick ["-", "+", "*"]
  let delim ← pick [".", ")"]
  let start ← chooseNat 0 999999999
  let n ← range 1 seqBound
  let loose ← pick [false, true]
  let items ← repeatG (do
    let num ← (do
      let k := (toString start).length
      let z ← chooseNat 0 (9 - k)
      pure (rep z "0" ++ toString start))
    let marker := if ordered then num ++ delim else bullet
    let sp ← chooseNat 1 4
    let body ← blocksG math d
    let w := marker.length + sp
    pure (prefixLines (marker ++ rep sp " ") (rep w " ") body)) n
  let sep : List String := if loose then [""] else []
  pure (items.foldl (fun acc it => if acc.isEmpty then it else acc ++ sep ++ it) [])
termination_by (d, 2)

def blocksG [Gen G] (math : Bool) (d : Nat) : G (List String) := do
  let n ← range 0 seqBound
  let bs ← repeatG (blockG math d) n
  pure bs.flatten
termination_by (d, 1)
end

/-! ## Documents and entry-point inputs -/

def docG [Gen G] (math : Bool) : G String :=
  oneOf [fun _ => anyStringN anyBound,
         fun _ => do
           let ls ← blocksG math depthBound
           joinLines ls]

def gfmOptsG [Gen G] : G CommonMark.Parser.Options := do
  let st ← pick [(true, false), (false, true), (true, true)]
  let m ← pick [false, true]
  pure { math := m, gfmStrikethrough := st.1, gfmTables := st.2 }

def withOpts [Gen G] (o : CommonMark.Parser.Options) : G BenchInput.CommonMark_parseDocumentWith := do
  let s ← docG o.math
  pure (o, s)

def cmOpts : CommonMark.Parser.Options := { math := false, gfmStrikethrough := false, gfmTables := false }
def mathOpts : CommonMark.Parser.Options := { math := true, gfmStrikethrough := false, gfmTables := false }

def genParseDocumentAny [Gen G] : G BenchInput.CommonMark_parseDocument := docG false

def genParseDocumentWithAny [Gen G] : G BenchInput.CommonMark_parseDocumentWith := do
  let o ← oneOf [fun _ => gfmOptsG, fun _ => pure cmOpts, fun _ => pure mathOpts]
  withOpts o

def genParseDocumentWithSpecified [Gen G] : G BenchInput.CommonMark_parseDocumentWith := do
  let o ← oneOf [fun _ => pure cmOpts, fun _ => pure mathOpts]
  withOpts o

def genParseDocumentWithCommonMark [Gen G] : G BenchInput.CommonMark_parseDocumentWith :=
  withOpts cmOpts

def genParseDocumentWithMath [Gen G] : G BenchInput.CommonMark_parseDocumentWith :=
  withOpts mathOpts

end BenchGens
