# Writing an apologia

## Reader and purpose

Write for a competent programmer or scientist who has not seen this project.
They know the general language and basic science, but not your project-specific
terms, notation, invariants, or design choices. The apologia is a defense of
the current code, not a review, a changelog, or a tutorial on the language.

The reader should be able to follow the notebooks in order and decide, for each
piece of code, whether they accept the claim that it is correct. Give them the
evidence they need: interfaces, invariants, edge cases, test claims, numerical
behavior, assumptions, limitations, and sources.

## Notebook voice and structure

- Each notebook opens with its purpose, prerequisites, and concepts introduced.
- Explain the design before the mechanics: what problem the unit solves, what
  its interface promises, how data flows, and what can go wrong.
- Then walk the implementation in reading order, quoting exact code and
  explaining intent and correctness block by block.
- Quote tests immediately after the code they exercise, with a sentence on what
  each test establishes and what it does not.
- End with a short "what you should be able to verify" list and references.
- Keep paragraphs readable; do not produce a line-by-line transcription that
  repeats the code in prose. Group contiguous trivial lines into one explicable
  block while still quoting every line.
- Define acronyms, notation, units, coordinate conventions, and assumptions once,
  then use them consistently.
- Use markup for navigation: headings, short lists, tables for interfaces and
  invariants, and relative links to earlier notebook sections.

## Concept ledger and ordering

Maintain a ledger in `00-index.ipynb`:

```markdown
| Concept | First introduced | Treatment |
|---|---|---|
| matched filtering | 03.02-filters | explanation + DOI |
| broadcasting | 01-overview | explanation + NumPy docs |
```

For every concept used in the narrative:

- **Introduced earlier:** add `(see also: [name](notebook.ipynb#anchor))`.
- **Not introduced yet:** add an explanation at first use. For foundational
  material, a valid Wikipedia link may replace the explanation.
- **Complex/specialized:** cite a primary source, preferably with a DOI, and add
  it to `99-references.ipynb`.

A link to a later notebook is a forward reference, not an introduction. If a
later chapter needs a concept that is not yet available, move or add a
sufficient local explanation at the first use.

Tests and configuration introduce concepts too: fixtures, parametrization,
tolerances, mocks, property-based testing, CI matrices, file formats, tool
options, and units all need ledger entries.

## Certifying correctness

For each unit, explain:

- preconditions, postconditions, and invariants;
- the data flow and the meaning of each argument/return value;
- edge cases: empty inputs, boundary values, missing/duplicate keys, NaNs,
  infinities, numerical stability, dtypes/units, concurrency if relevant;
- why the implementation satisfies the claim, not just what it computes;
- what the tests establish and what they do not;
- assumptions, limitations, and known failure modes;
- provenance for methods, parameters, and data.

Do not claim correctness without evidence. If the analysis reveals a defect,
report it to the user; do not silently change the project as part of writing
the apologia.

## Tests

- Place each test quote next to the code it tests, even if the test file lives
  elsewhere in the tree.
- State the correctness claim: what property the assertions check, on what
  inputs, and with what tolerance.
- Explain the test framework concepts at first use.
- For tests spanning several modules, put the quote in the most relevant
  notebook and link to the other modules.
- The checker covers every non-empty test line; it cannot verify that the
  explanation is adequate.

## Configuration

- Treat first-party configuration as code: quote non-empty lines and explain
  keys/blocks, defaults, effects, and documentation/version provenance.
- Record generated/lock/vendored/data/secret exclusions in `00-index.ipynb`.
- Never quote secrets. If a first-party config contains a real secret, exclude
  it, report it to the user, and do not redact inside a quote.

## Demos and the base environment

- End-to-end/integration demos belong in `90-demos/`, after the narrative.
- The human evaluates the notebooks in the **base conda environment**. All
  imports, quoted examples that the reader may run, and demos must work in
  `base`.
- Before reporting completion, run the demos with the base kernel (for example
  `jupyter nbconvert --to notebook --execute --inplace ...`) and confirm their
  outputs.
- If a user-facing dependency is missing from base, prefer the installed stack
  or a documented project environment. Ask the user before installing into base,
  and do not leave the apologia requiring an unstated environment.
- Demos use deterministic seeds, small/synthetic or safely checked-in data,
  stored outputs, and no secrets, destructive operations, network dependencies,
  or long-running jobs.
- Explain what each demo composes, the expected result, and how to interpret it.
- Save figures under `90-demos/figures/`, embed them with Markdown images that
  have meaningful alt text and visible captions, and use high-contrast,
  colorblind-safe palettes without color-only encoding.

## Provenance and citations

- Cite papers with DOI links where possible; include author/title/venue/year.
- Use versioned software documentation for APIs and tool behavior.
- Use Wikipedia for foundational background only; use a primary source when one
  exists.
- Do not invent citations. If a source is uncertain, ask the user or mark the
  claim as unsupported rather than fabricating a DOI.
- Consolidate references in `99-references.ipynb` and keep inline citations
  consistent.

## Accessibility and HTML export

- Apply the `notebook-a11y` skill to every narrative notebook.
- One H1, no skipped heading levels, and real heading markup.
- Every figure has meaningful alt text and a visible caption; alt text states
  the finding, not the pixels.
- Never encode meaning only with color; use labels, line styles, markers, or
  annotation and colorblind-safe palettes.
- Use high contrast and avoid red-yellow-green/rainbow comparisons.
- Export evaluated notebooks to `html/` and run the static checks plus the
  manual review before reporting completion.
- Record the HTML path, checker result, and known limitations in `00-index`.

## No development narration

The apologia explains the current code, not how it was developed. Do not write
"first I tried", "this was changed later", "we refactored", or a changelog.
Explain why the code is what it is now and why that is correct. Development
history belongs in the commit log.

## Common failures

- Unexplained acronyms, notation, units, or assumptions.
- Forward references disguised as `(see also:)` links.
- Describing what each line does without explaining why the unit is correct.
- Missing edge cases, tolerances, data provenance, or test limits.
- Quoting code but not the tests that establish its behavior.
- Using a later chapter's concept in an early chapter.
- Quoting a shortened or reformatted version of the source.
- Adding AI-assistance notices to the apologia instead of the `00-index`
  disclosure.
- Leaving demos or imports that only work in an unstated environment.
- Presenting generated/vendored/data/secret files as first-party code.
- Missing alt text, captions, heading order, or colorblind/contrast review.
- Exporting HTML that still contains image outputs without alt text.

## Manual review checklist

- [ ] Read the notebooks in numeric order, without skipping.
- [ ] Every concept is introduced before use; see-also links point backward.
- [ ] Every correctness claim has evidence or a citation.
- [ ] Every test is beside its code and its assertions are explained.
- [ ] Assumptions, units, limitations, and data provenance are explicit.
- [ ] The narrative is readable and free of development history.
- [ ] Demos run in `base` and their outputs are understandable.
- [ ] Every figure has meaningful alt text and a caption; color is not the only
      encoding; the HTML export and accessibility checks pass.
- [ ] Exclusions are documented and no secret is quoted.
- [ ] The checker reports zero uncovered lines and zero quote errors.
