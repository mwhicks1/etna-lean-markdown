import Basalt.Combinators
import Basalt.Fuzz.Measure
import Basalt.Fuzz.Runner
import Basalt.IO.Backend
import BasaltMarkdown.Gens
import BasaltMarkdown.Props
import BasaltMarkdown.Rescue

/-!
# The `basalt_fuzz` executable

The workload's properties, run by Basalt's backends:
`basalt_fuzz [--backend=…] <property> [flags]` (Basalt's `fuzz-run/README.md`). Built by Basalt's
`fuzz-run/build.sh`, never by `lake build`, since it links libFuzzer.

A failure's message is the input's `repr` on one line, then the property's reason on the next, so
that the runner can read the input back even when it holds `: `.
-/

open Basalt.PBT

namespace BasaltMarkdown

/-- With `BASALT_DESCRIBE` set, every test fails with `<pass|fail> <inputs>`, the inputs a JSON
array of their `repr`s, so that a replay by Basalt's `measure` backend reports every test's inputs. -/
initialize describeMode : Bool ← return (← IO.getEnv "BASALT_DESCRIBE").isSome

/-- `s` as a JSON string. -/
def jsonStr (s : String) : String :=
  "\"" ++ s.foldl (fun acc c =>
    if c == '"' then acc ++ "\\\"" else if c == '\\' then acc ++ "\\\\"
    else if c.toNat < 32 then acc ++ "\\u00" ++ (if c.toNat < 16 then "0" else "") ++
      String.ofList (Nat.toDigits 16 c.toNat)
    else acc.push c) "" ++ "\""

/-- Fail with the input's `repr` (one line) and the property's reason. -/
def report [Repr α] [Monad G] (x : α) (r : Except String Unit) : PropM G Unit :=
  if describeMode then
    throw (.fail s!"{if r matches .ok () then "pass" else "fail"} [{jsonStr ((repr x).pretty 1000000)}]")
  else match r with
  | .ok () => pure ()
  | .error e => throw (.fail s!"{(repr x).pretty 1000000}\n{e}")

/-- A property of `parseDocument` on any string (domain `parseDocumentAny`). -/
def onAny (p : BenchInput.CommonMark_parseDocument → Except String Unit) : Property :=
  fun G _ => do
    let x ← BenchGens.genParseDocumentAny (G := G)
    assume (BenchDomains.parseDocumentAny x)
    report x (p x)

/-- A property of `parseDocumentWith` on any options and string (domain `parseDocumentWithAny`). -/
def onWithAny (p : BenchInput.CommonMark_parseDocumentWith → Except String Unit) : Property :=
  fun G _ => do
    let x ← BenchGens.genParseDocumentWithAny (G := G)
    assume (BenchDomains.parseDocumentWithAny x)
    report x (p x)

/-- A property of `parseDocumentWith` with only the math option on (domain
`parseDocumentWithMath`). -/
def onWithMath (p : BenchInput.CommonMark_parseDocumentWith → Except String Unit) : Property :=
  fun G _ => do
    let x ← BenchGens.genParseDocumentWithMath (G := G)
    assume (BenchDomains.parseDocumentWithMath x)
    report x (p x)

/-! The properties that detect a variant. (`property_<name>` is the name `etna workload check`
looks for.) -/

/-- S7.1-S7.10: a one-paragraph document has the inlines the inline rules give. Detects
`entity_flanking_decoded_de85faf_1`. -/
def property_inline_paragraph : Property := onAny BenchProps.inlineParagraph

/-- S8.3 (with S7): with the math option, `$`/`$$` spans give math. Detects
`entity_flanking_decoded_de85faf_1`. -/
def property_inline_paragraph_math : Property := onWithMath BenchProps.inlineParagraphMath

/-- S5.7: link labels match after Unicode case folding. Detects `label_full_case_fold_f993ee7_1`
and `unicode_classes_ascii_only_8d70285_1`. -/
def property_label_case_fold2 : Property := onAny BenchProps.rescue2LabelCaseFold

/-- S7.2: no character reference puts U+0000 into the result. Detects
`surrogate_char_ref_93ab4c9_1`. -/
def property_no_nul_from_reference : Property := onAny BenchProps.rescueNoNulFromReference

/-- S7.4: emphasis flanking treats Unicode punctuation as punctuation. Detects
`unicode_classes_ascii_only_8d70285_1`. -/
def property_flanking_punctuation_class2 : Property := onAny BenchProps.rescue2FlankingPunctuation

/-! The properties of `large_input_performance_d02d857_1`, which is inactive in `etna.toml`: they
detect it only by the stack overflow of a very large input. -/

/-- S4.2/S5.8: a document of blank lines has no blocks. -/
def property_blank_document : Property := onAny BenchProps.blankDocument
/-- S5.4/S5.5: every code block literal is empty or ends in a line ending. -/
def property_code_literal_lines : Property := onAny BenchProps.codeLiteralLines
/-- S6.2/S6.3: lists are well formed. -/
def property_list_well_formed : Property := onAny BenchProps.listWellFormed
/-- S7.3: code span contents contain no line endings. -/
def property_code_span_no_line_ending : Property := onAny BenchProps.codeSpanNoLineEnding
/-- S7.9: spaces around a soft break are removed. -/
def property_soft_break_spaces : Property := onAny BenchProps.softBreakSpaces
/-- S5.8/S5.2/S5.3: paragraph and heading content is trimmed of spaces and tabs. -/
def property_content_trimmed : Property := onAny BenchProps.contentTrimmed
/-- S7.9: no hard or soft break at the end of a paragraph or heading. -/
def property_no_break_at_block_end : Property := onAny BenchProps.noBreakAtBlockEnd
/-- S8.3: `parseDocument` never produces math. -/
def property_no_math_parse_document : Property := onAny BenchProps.noMathParseDocument
/-- S4.1/S8.2: `parseDocumentWith` returns a document for every input. -/
def property_parse_document_with_total : Property := onWithAny BenchProps.parseDocumentWithTotal
/-- S8.3: math spans contain no line endings, and only arise from `$`. -/
def property_math_span_no_line_ending : Property := onWithMath BenchProps.mathSpanNoLineEnding

/-- The properties, by the names Etna uses. -/
def props : List (String × Property) :=
  [("InlineParagraph", property_inline_paragraph),
   ("InlineParagraphMath", property_inline_paragraph_math),
   ("LabelCaseFold2", property_label_case_fold2),
   ("NoNulFromReference", property_no_nul_from_reference),
   ("FlankingPunctuationClass2", property_flanking_punctuation_class2),
   ("BlankDocument", property_blank_document),
   ("CodeLiteralLines", property_code_literal_lines),
   ("ListWellFormed", property_list_well_formed),
   ("CodeSpanNoLineEnding", property_code_span_no_line_ending),
   ("SoftBreakSpaces", property_soft_break_spaces),
   ("ContentTrimmed", property_content_trimmed),
   ("NoBreakAtBlockEnd", property_no_break_at_block_end),
   ("NoMathParseDocument", property_no_math_parse_document),
   ("ParseDocumentWithTotal", property_parse_document_with_total),
   ("MathSpanNoLineEnding", property_math_span_no_line_ending)]

end BasaltMarkdown

def main (args : List String) : IO Unit :=
  Basalt.PBT.dispatch "basalt_fuzz" BasaltMarkdown.props args
