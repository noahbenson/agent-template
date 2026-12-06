---
name: code-apologia
description: Use when the user asks for an apologia, code justification, line-by-line defense of a codebase, or a notebook narrative that lets a human verify the code.
---

# Code apologia

An apologia is a written defense of a project's code. Its purpose is to let a
human reader verify the code line by line: understand what each piece is for,
why it is correct, what assumptions it makes, and how the tests establish its
behavior. It is not a code review, a changelog, or a summary of the development
process.

## Non-negotiables

- Write one apologia per project under `/work/apologia/<project>/`.
- Write a single narrative, read from the first notebook to the last.
- Quote and explain every non-empty line of first-party source, tests, scripts,
  and configuration, including comments and docstrings.
- Quote source text exactly; never paraphrase or elide it.
- Quote tests beside the code they test and explain what they establish.
- Introduce every concept before or at its first use; use `(see also: ...)`
  links only for concepts already introduced.
- Put large composed/end-to-end demonstrations at the end.
- Never quote secrets, credentials, or private keys.
- The apologia notebooks themselves carry no AI-assistance notice. The first
  notebook discloses that the apologia is an AI-written defense for human review.
- The human evaluates the notebooks in the **base conda environment**. Every
  import and executable demo must work there before you report completion.
- Make every notebook and its exported HTML accessible under WCAG 2.2 AA:
  one H1, no skipped headings, meaningful alt text and captions, no color-only
  encoding, and static figures with high-contrast, colorblind-safe palettes.
- Export all evaluated notebooks to `/work/apologia/<project>/html/` and pass
  the `notebook-a11y` checks before reporting completion.

## Output location and ownership

Create:

```text
/work/apologia/<project>/
  html/             # generated accessible HTML mirror
  90-demos/figures/ # saved demo figures

/cache/apologia/<project>/
  logs/             # full redacted command output, transient
  data/             # intermediate demo data, transient

/store/<project>/   # durable datasets, results, and models
```

Keep notebooks, figures, and HTML under `/work`. Put full logs and intermediate
demo data under `/cache`; put final datasets or models under `/store`. `/data`
is read-only input data and `/references` is read-only reference material.
Never write to either.

The project's code lives at `/work/<project>` (or another repository root under
`/work`). The apologia is outside the project repository; the user commits the
outer workspace separately. Do not `git add` or commit the apologia from inside
the project repository. If the project root or name is ambiguous, ask the user
before writing.

## Workflow

1. **Inventory.** Read the project, tests, scripts, and configuration. Identify
   the project root, first-party languages, generated/vendored/data/secret
   exclusions, and the test layout.
2. **Plan the concept ledger.** In `00-index.ipynb`, list each concept, where it
   is first introduced, how it is explained (local explanation, Wikipedia link,
   citation), and any prerequisite links.
3. **Plan the narrative.** Assign every source file to a section; order sections
   by dependencies. Create the notebook hierarchy and index. Do not write later
   notebooks first.
4. **Write in reading order.** Quote code and tests as you go; explain intent,
   invariants, edge cases, and correctness. Update the concept ledger and index.
5. **Add demos.** Write executable end-to-end notebooks under `90-demos/`, run
   them in `base`, save figures under `90-demos/figures/`, and embed them with
   Markdown alt text and captions.
6. **Add references.** Consolidate citations in `99-references.ipynb`; use DOI
   links where they exist.
7. **Audit coverage.** Run `scripts/check_apologia.py` and fix uncovered lines,
   stale/mismatched quotes, missing targets, and structural warnings.
8. **Export and audit accessibility.** Use `notebook-a11y` to write `html/`,
   run the static checks, complete the manual review, and record the result in
   `00-index.ipynb`.
9. **Manual review.** Read the narrative in order and check concept order,
   readability, test pairing, claims, and limitations. The checker does not
   verify these.
10. **Report.** Give the user the apologia path, checker and accessibility
    summaries, demo/`base` status, exclusions, and any suspected code defects.

## Notebook hierarchy

```text
00-index.ipynb
01-overview.ipynb
02-<section>.ipynb
02-<section>/
  02.01-<topic>.ipynb
  02.02-<topic>.ipynb
  02.02-<dir>/
    02.02.01-<topic>.ipynb
90-demos/
  90.01-<demo>.ipynb
99-references.ipynb
```

- Two-digit components; numeric depth-first order is the reading order.
- Slugs are lowercase ASCII kebab-case. A section directory uses the same stem
  as its same-prefix introduction notebook.
- Narrative sections use `02`–`89`; demos use `90`–`98`; `99` is references.
- Leave gaps in sibling numbering rather than renumbering existing notebooks.
- `00-index.ipynb` is navigation only; `01-overview.ipynb` begins the narrative.
- A notebook too large for one file may be split recursively, preserving the
  prefix scheme.
- See `reference/notebooks.md` for the full grammar, reading order, and templates.

`00-index.ipynb` must state:

> This apologia was written by the AI agent to defend the project's code and
> assist the human user in verifying it. It is not a substitute for human
> review.

It also contains the reading order, a file-to-notebook map, the concept ledger,
the coverage/exclusion notes, and instructions for running demos.

Each narrative notebook starts with its purpose, prerequisites (with
`(see also: ...)` links), and the concepts it introduces. It walks the relevant
code and tests, then states what the reader should now be able to verify.

## Quoting and line coverage

Put a marker on its own line in a Markdown cell, followed only by blank lines
and then an exact fenced code block starting at column 0:

````markdown
<!-- apologia: file=src/foo.py lines=12-14 -->
```python
<the exact source lines 12-14>
```
````

- Paths are relative to the project root; line ranges are 1-based inclusive.
- Use three or more backticks/tildes; the closing fence must be at least as
  long. Quotes may overlap; coverage is their union.
- Quote exactly: preserve indentation and content. The checker ignores trailing
  whitespace by default (see `reference/coverage.md` for the exact option).
- Tests use the same marker and appear immediately beside the code they test.
- Narrative notebooks are Markdown-only. Demos use executable code cells and
  are not part of line coverage.
- Every non-empty first-party source, test, script, and config line must appear
  in at least one quote. Excluded categories are listed in `00-index.ipynb`.
- Source AI-assistance notices and `--` edit blocks are non-empty source lines;
  quote and explain them as review-status metadata.
- Never quote `.env`, credentials, private keys, or other secrets.

Run:

```sh
python3 "$CLAUDE_CONFIG_DIR/skills/code-apologia/scripts/check_apologia.py" \
  --project /work/<project> \
  --apologia /work/apologia/<project>
```

The checker must exit 0 with zero uncovered lines and zero quote errors before
you report completion. It verifies text coverage and marker consistency only; it
does not verify that explanations are true, that concepts are ordered, or that
the code is correct.

## Concepts, citations, and readability

- Write for a competent programmer/scientist who has not seen this project.
  Define project-specific terms, notation, units, assumptions, and invariants.
- Use the concept ledger to ensure every term is introduced before use. A link
  to a later notebook is a forward reference, not an introduction.
- For concepts introduced earlier, add `(see also: [name](notebook.ipynb#anchor))`.
  For foundational concepts, a valid Wikipedia link may replace an explanation.
- For complex or specialized methods, cite primary sources, preferably with
  DOI links, and add them to `99-references.ipynb`.
- Explain why code is correct: pre/postconditions, invariants, edge cases,
  numerical behavior, test evidence, and limitations. Do not narrate the
  development process or claim correctness without evidence.

## Tests and configuration

- Quote each test immediately after the code it exercises, before moving on.
- Explain what the test asserts, why that establishes the intended property,
  and what it does not establish.
- Quote configuration lines and explain each key or block, its default, effect,
  and tool documentation/version.
- Exclude generated, vendored, data, binary, lock, documentation, notebook, and
  secret files from coverage; document the exclusions in `00-index.ipynb`.
- If a first-party config contains a real secret, exclude it and tell the user;
  do not redact inside a quote.

## Demos and the base environment

- Put end-to-end/integration demos in `90-demos/` at the end of the narrative.
- Demo notebooks are executable code cells with stored outputs, deterministic
  seeds, small/synthetic data, and no destructive operations or secrets.
- The human evaluates the notebooks in the **base conda environment**. Verify
  every import and demo with the base kernel before finishing. If a user-facing
  dependency is missing from base, prefer the installed stack or a documented
  project environment; ask the user before changing base, and do not require an
  unstated environment.
- Run demos with `jupyter nbconvert --to notebook --execute --inplace` (or the
  equivalent JupyterLab run) and check their outputs.
- Save demo figures under `90-demos/figures/`; embed them with Markdown images
  that have meaningful alt text and visible captions. Do not rely on code-cell
  image outputs for the exported HTML.
- Write intermediate demo data to `/cache/apologia/<project>/`; save final
  datasets or models that the narrative needs to `/store`. Do not create data
  directories under `/work`.
- Use high-contrast, colorblind-safe palettes and do not encode meaning by
  color alone. See the `notebook-a11y` skill.
- Export evaluated notebooks to `html/` with
  `export_notebooks_html.py`, run `check_notebook_a11y.py` on the notebooks and
  HTML, and complete the manual review. `html/` is generated and outside source
  coverage.
- Demos do not replace line coverage; all source lines are quoted in the
  narrative.

## Updating an existing apologia

1. Read `00-index.ipynb` for the scope, revision, reading order, and concept
   ledger.
2. Run the checker and capture its summary.
3. Update moved quotes, mismatched quotes, missing files, and uncovered lines.
4. Add new concepts at their first use; update the ledger and `(see also:)` links.
5. Add new notebooks using unused sibling numbers; preserve existing numbers.
6. Re-run the checker until exit 0; rerun demos if behavior changed.
7. Re-export `html/` and rerun the accessibility checks after notebook, plot,
   link, or asset changes.
8. Update the index revision, verification, and accessibility notes.
9. Do not modify the project repository unless the user asks; report defects.

## Final checklist

- [ ] `00-index.ipynb`, `01-overview.ipynb`, and `99-references.ipynb` exist.
- [ ] The hierarchy is numbered correctly and the index maps every file.
- [ ] Every first-party non-empty source/test/script/config line is quoted.
- [ ] The checker exits 0 with zero uncovered lines and zero quote errors.
- [ ] Tests are quoted beside their code and explained.
- [ ] Every concept is introduced before use; links/citations are valid.
- [ ] Demos are at the end, executable, output-storing, and work in `base`.
- [ ] Every evaluated notebook is exported to `html/`, and the static
      accessibility checks pass.
- [ ] Every figure has meaningful alt text and a visible caption; no meaning is
      carried only by color; the manual accessibility review is recorded.
- [ ] No AI-assistance notice is in the apologia; `00-index` has the disclosure.
- [ ] No secrets are quoted; exclusions are documented.
- [ ] The narrative is readable, accurate, and does not narrate development history.

## References

- [notebooks.md](reference/notebooks.md) — hierarchy, numbering, index and
  notebook templates, demo conventions.
- [coverage.md](reference/coverage.md) — marker/fence grammar, checker CLI,
  include/exclude defaults, output, and update workflow.
- [writing.md](reference/writing.md) — reader model, concept ledger, citations,
  tests/config, correctness writing, and common failures.
- [check_apologia.py](scripts/check_apologia.py) — the read-only coverage checker.
- [../notebook-a11y/SKILL.md](../notebook-a11y/SKILL.md) — WCAG 2.2 AA
  authoring, HTML export, and audit rules.
