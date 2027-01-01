# markdown-lean — Injected Bugs

ETNA workload for lean-markdown (paulbutcher/lean-markdown), a CommonMark and GitHub Flavored
Markdown parser and HTML renderer in Lean 4. Each variant puts back one historical bug by applying
a patch to a pinned base commit.

Total mutations: 5

## Bug Index

| # | Variant | Name | Location | Injection | Fix Commit |
|---|---------|------|----------|-----------|------------|
| 1 | `entity_flanking_decoded_de85faf_1` | `entity_flanking_decoded` | `CommonMark/Parser/Inline.lean:660` | `patch` | `de85faf16eb21881524258420d3ed984a501316d` |
| 2 | `label_full_case_fold_f993ee7_1` | `label_full_case_fold` | `CommonMark/Parser/Inline.lean:29` | `patch` | `f993ee7dd8ef1607d65fc7d09af57eebf9154e2d` |
| 3 | `large_input_performance_d02d857_1` | `large_input_performance` | `CommonMark/Parser/Block.lean:822` | `patch` | `d02d857a3f46e042cf13dc2db5fd47be1d468c59` |
| 4 | `surrogate_char_ref_93ab4c9_1` | `surrogate_char_ref` | `CommonMark/Parser/Inline.lean:123` | `patch` | `93ab4c903b337a6f094d3e2efd9ce90c0515ae5a` |
| 5 | `unicode_classes_ascii_only_8d70285_1` | `unicode_classes_ascii_only` | `CommonMark/Parser/Inline.lean:29` | `patch` | `8d702852e08af8a66f1a1d2a77d64cecb78239f4` |

## Property Mapping

| Variant | Property | Witness(es) |
|---------|----------|-------------|
| `entity_flanking_decoded_de85faf_1` | `InlineParagraph` | `"&#65;_foo_\n"` |
| `entity_flanking_decoded_de85faf_1` | `InlineParagraphMath` | `({ math := true, gfmStrikethrough := false, gfmTables := false }, "&#65;_foo_\n")` |
| `label_full_case_fold_f993ee7_1` | `LabelCaseFold2` | `"[SS]: /url\n\n[ß]\n"` |
| `large_input_performance_d02d857_1` | `BlankDocument` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `CodeLiteralLines` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `ListWellFormed` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `CodeSpanNoLineEnding` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `SoftBreakSpaces` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `ContentTrimmed` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `NoBreakAtBlockEnd` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `NoMathParseDocument` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `NoNulFromReference` | `String.ofList (List.replicate 30000000 '\n')` |
| `large_input_performance_d02d857_1` | `ParseDocumentWithTotal` | `({ math := false, gfmStrikethrough := false, gfmTables := false }, String.ofList (List.replicate 30000000 '\n'))` |
| `large_input_performance_d02d857_1` | `MathSpanNoLineEnding` | `({ math := true, gfmStrikethrough := false, gfmTables := false }, String.ofList (List.replicate 30000000 '\n'))` |
| `surrogate_char_ref_93ab4c9_1` | `NoNulFromReference` | `"&#xD800;\n"` |
| `unicode_classes_ascii_only_8d70285_1` | `FlankingPunctuationClass2` | `"foo*“bar”*\n"` |
| `unicode_classes_ascii_only_8d70285_1` | `LabelCaseFold2` | `"[Д]: /url\n\n[д]\n"` |

## Framework Coverage

| Property | basaltPlain | basaltBytes | basaltPlainLex | basaltBytesLex | basaltFuzzLex | basaltFuzzCmpLex | basaltRandom | basaltFuzz | basaltFuzzCmp | basaltHybrid | basaltHybridCmp |
|----------|------------:|------------:|---------------:|---------------:|--------------:|-----------------:|-------------:|-----------:|--------------:|-------------:|----------------:|
| `InlineParagraph` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `InlineParagraphMath` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `LabelCaseFold2` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `BlankDocument` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `CodeLiteralLines` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `ListWellFormed` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `CodeSpanNoLineEnding` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `SoftBreakSpaces` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `ContentTrimmed` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `NoBreakAtBlockEnd` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `NoMathParseDocument` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `NoNulFromReference` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `ParseDocumentWithTotal` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `MathSpanNoLineEnding` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `FlankingPunctuationClass2` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

## Bug Details

### 1. unnamed

- **Property**: `InlineParagraph`, `InlineParagraphMath`, `LabelCaseFold2`, `BlankDocument`, `CodeLiteralLines`, `ListWellFormed`, `CodeSpanNoLineEnding`, `SoftBreakSpaces`, `ContentTrimmed`, `NoBreakAtBlockEnd`, `NoMathParseDocument`, `NoNulFromReference`, `ParseDocumentWithTotal`, `MathSpanNoLineEnding`, `FlankingPunctuationClass2`

### 2. entity_flanking_decoded

- **Variant**: `entity_flanking_decoded_de85faf_1`
- **Location**: `CommonMark/Parser/Inline.lean:660` (inside `CommonMark.Parser.tokenizeF`)
- **Property**: `InlineParagraph`, `InlineParagraphMath`
- **Witness(es)**:
  - `"&#65;_foo_\n"` — `A_foo_` instead of `A` and emphasized `foo`
  - `({ math := true, gfmStrikethrough := false, gfmTables := false }, "&#65;_foo_\n")` — the same, with the math option on
- **Source**: Fix entity reference issue
  > After an entity or numeric character reference, delimiter flanking was judged on the decoded
  > character instead of the source `;`, so `&#65;_foo_` was not emphasized (the decoded `A` makes `_`
  > look intraword). The patch re-creates the bug at base_commit.
- **Fix commit**: `de85faf16eb21881524258420d3ed984a501316d` — Fix entity reference issue
- **Invariant violated**: After an entity or numeric character reference, a delimiter run's flanking is judged on the source `;`, so `&#65;_foo_` gives `A` followed by emphasis (CommonMark 6.2; specification S7.4).
- **How the mutation triggers**: Passing the decoded character instead of `;` to the flanking test makes `_` after `&#65;` look intraword: parseDocument "&#65;_foo_\n" gives the text `A_foo_` instead of `A` and emphasized `foo`.

### 3. label_full_case_fold

- **Variant**: `label_full_case_fold_f993ee7_1`
- **Location**: `CommonMark/Parser/Inline.lean:29` (inside `CommonMark.Parser.foldLabel`)
- **Property**: `LabelCaseFold2`
- **Witness(es)**:
  - `"[SS]: /url\n\n[ß]\n"` — `[ß]` stays text instead of a link to /url
- **Source**: Utilise the new UnicodeBasic case folding support
  > Link labels were normalized with Unicode simple lowercase mapping (plus a special case for
  > U+1E9E) rather than full Unicode case folding, so a reference `[ß]` did not match the definition
  > `[SS]: /url` (CommonMark 6.3 requires case-fold matching). The patch re-creates the bug at
  > base_commit.
- **Fix commit**: `f993ee7dd8ef1607d65fc7d09af57eebf9154e2d` — Utilise the new UnicodeBasic case folding support
- **Invariant violated**: Link labels match after full Unicode case folding (CommonMark 6.3; specification S5.7).
- **How the mutation triggers**: With simple lowercase mapping, `ß` and `SS` fold differently: in "[SS]: /url\n\n[ß]\n" the reference `[ß]` stays text instead of a link to /url.

### 4. large_input_performance

- **Variant**: `large_input_performance_d02d857_1`
- **Location**: `CommonMark/Parser/Block.lean:822` (inside `CommonMark.Parser.normalizeGo`)
- **Property**: `BlankDocument`, `CodeLiteralLines`, `ListWellFormed`, `CodeSpanNoLineEnding`, `SoftBreakSpaces`, `ContentTrimmed`, `NoBreakAtBlockEnd`, `NoMathParseDocument`, `NoNulFromReference`, `ParseDocumentWithTotal`, `MathSpanNoLineEnding`
- **Witness(es)**:
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `String.ofList (List.replicate 30000000 '\n')` — stack overflow instead of an empty document
  - `({ math := false, gfmStrikethrough := false, gfmTables := false }, String.ofList (List.replicate 30000000 '\n'))` — stack overflow
  - `({ math := true, gfmStrikethrough := false, gfmTables := false }, String.ofList (List.replicate 30000000 '\n'))` — stack overflow
- **Source**: Fix a couple of performance issues
  > normalizeGo (newline normalization of the whole input) was not tail-recursive, using one stack
  > frame per input character, so a large document overflowed the stack and crashed; the fix also
  > restored the openers_bottom optimizations in emphasis and bracket resolution (quadratic on many
  > unmatched closers). The patch re-creates the bug at base_commit.
- **Fix commit**: `d02d857a3f46e042cf13dc2db5fd47be1d468c59` — Fix a couple of performance issues
- **Invariant violated**: parseDocument returns a document for every input, however large (specification S4.1).
- **How the mutation triggers**: A non-tail-recursive normalizeGo uses one stack frame per character: parseDocument of 30,000,000 line endings overflows the stack and the process aborts.

### 5. surrogate_char_ref

- **Variant**: `surrogate_char_ref_93ab4c9_1`
- **Location**: `CommonMark/Parser/Inline.lean:123` (inside `CommonMark.Parser.codepointToStr`)
- **Property**: `NoNulFromReference`
- **Witness(es)**:
  - `"&#xD800;\n"` — NUL instead of U+FFFD
- **Source**: Fix the replacement character known issue
  > A numeric character reference to a surrogate code point (U+D800..U+DFFF), e.g. `&#xD800;`, was
  > not replaced by U+FFFD as CommonMark 2.5 requires; Char.ofNat turned it into a NUL character
  > instead. The patch re-creates the bug at base_commit.
- **Fix commit**: `93ab4c903b337a6f094d3e2efd9ce90c0515ae5a` — Fix the replacement character known issue
- **Invariant violated**: Invalid code points and U+0000 become U+FFFD, so no character reference puts U+0000 into the result (CommonMark 2.5; specification S7.2).
- **How the mutation triggers**: Without the surrogate range check, Char.ofNat 0xD800 gives NUL: parseDocument "&#xD800;\n" gives the text "\x00" instead of U+FFFD.

### 6. unicode_classes_ascii_only

- **Variant**: `unicode_classes_ascii_only_8d70285_1`
- **Location**: `CommonMark/Parser/Inline.lean:29` (inside `CommonMark.Parser.foldLabel`)
- **Property**: `FlankingPunctuationClass2`, `LabelCaseFold2`
- **Witness(es)**:
  - `"foo*“bar”*\n"` — `“bar”` emphasized instead of literal asterisks
  - `"[Д]: /url\n\n[д]\n"` — `[д]` stays text instead of a link to /url
- **Source**: Use UnicodeBasic library to address some known issues
  > Unicode punctuation, Unicode whitespace and link-label case folding used small hand-written
  > tables (ASCII plus a few Latin-1, currency and Greek ranges) instead of the Unicode categories:
  > `foo*“bar”*` was wrongly emphasized, `*<EM SPACE>foo*` was wrongly emphasized, and `[д]` did not
  > match the definition `[Д]: /url`. The patch re-creates the bug at base_commit.
- **Fix commit**: `8d702852e08af8a66f1a1d2a77d64cecb78239f4` — Use UnicodeBasic library to address some known issues
- **Invariant violated**: Emphasis flanking uses the Unicode punctuation and whitespace classes, and link labels match after Unicode case folding (CommonMark 2.1, 6.2, 6.3; specification S7.4, S5.7).
- **How the mutation triggers**: With ASCII-only tables, `“` is not punctuation: parseDocument "foo*“bar”*\n" emphasizes `“bar”` instead of leaving the asterisks as text; and `[д]` does not match `[Д]: /url`.
