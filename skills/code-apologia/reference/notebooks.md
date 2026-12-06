# Apologia notebook conventions

## Location

```text
/work/apologia/<project>/
  90-demos/figures/  # saved demo figures
  html/              # generated accessible HTML mirror
```

Use one directory per project. The project code is at `/work/<project>` (or the
repository root under `/work`). The apologia is outside the project repository;
the user commits the outer workspace separately. Do not commit it from inside
the project repo.

## Hierarchy and numbering

```text
00-index.ipynb
01-overview.ipynb
02-<section>.ipynb
02-<section>/
  02.01-<topic>.ipynb
  02.02-<dir>.ipynb
  02.02-<dir>/
    02.02.01-<topic>.ipynb
90-demos/
  90.01-<demo>.ipynb
99-references.ipynb
```

Rules:

- Every numeric component is two zero-padded digits.
- Slugs are lowercase ASCII kebab-case: `[a-z0-9]+(-[a-z0-9]+)*`. Replace dots
  and other characters in source stems with hyphens.
- Numeric depth-first order is the reading order. Do not rely on filesystem or
  JupyterLab lexicographic sorting.
- A notebook and a directory may share a stem: `02-utils.ipynb` introduces the
  chapters in `02-utils/`; `02.02-paths.ipynb` introduces `02.02-paths/`.
- Narrative chapters use `02`–`89`; demos use `90`–`98`; `99` is references.
- Sibling numbers may have gaps. Use gaps to insert notebooks without
  renumbering existing files.
- Split an oversized notebook recursively using the same prefix scheme.
- Do not put scratch notebooks, `.ipynb_checkpoints`, or unrelated notebooks
  under the apologia root.
- If a directory has a same-prefix introduction notebook, keep it as the entry
  point for its children.

## `00-index.ipynb`

The index is navigation only; it is not a narrative chapter. It must open with
this disclosure:

> This apologia was written by the AI agent to defend the project's code and
> assist the human user in verifying it. It is not a substitute for human
> review.

Then include:

- scope and project revision (for example, the full git commit SHA);
- the canonical reading order;
- a file-to-notebook map;
- the concept ledger (concept, first notebook/anchor, treatment);
- coverage and exclusion notes (generated/vendored/data/docs/notebooks/secrets);
- instructions for running the demos in `base`;
- the accessibility/HTML-export section: WCAG 2.2 AA statement, link to
  `html/00-index.html`, checker result, and known limitations;
- links to every notebook.

Suggested index tables:

```markdown
| Notebook | Source files / topics |
|---|---|
| [01-overview](01-overview.ipynb) | project purpose, layout, environment |
| [02-utils](02-utils.ipynb) | `src/utils/` |
| [02.01-file-io](02-utils/02.01-file-io.ipynb) | `src/utils/file_io.py` |
```

```markdown
| Concept | Introduced in | Treatment |
|---|---|---|
| e.g. bilinear interpolation | 01-overview | explanation + Wikipedia |
| e.g. matched filtering | 03.02-filters | explanation + DOI |
```

## `01-overview.ipynb`

The overview starts the narrative:

- project purpose and scientific question;
- repository layout and build/environment;
- global architecture and data flow;
- test strategy;
- global concepts and notation that later chapters rely on;
- scope exclusions and how to run the demos.

Any source or config code discussed here uses the same quote markers as the
rest of the apologia.

## Narrative chapter template

Each chapter notebook (or chapter introduction) contains:

1. One H1 title and one-paragraph purpose. Use unskipped `##`/`###` headings
   for the rest of the outline; do not use bold text as a heading.
2. **Prerequisites** — `(see also: ...)` links to earlier concepts/notebooks.
3. **Concepts introduced** — each with an explanation, Wikipedia link, or DOI.
4. **Source map** — files covered by this notebook.
5. **Walkthrough** — narrative and exact quotes for code and tests.
6. **What you should be able to verify** — a checklist for the reader.
7. **References** — inline citations used here.

The narrative moves from purpose to interface, implementation, edge cases,
invariants, and tests. Do not write a file-by-file dump; explain the design and
why it is correct.

## Quote markers

Use an invisible HTML comment in a Markdown cell, followed only by blank lines
and a fenced code block starting at column 0:

````markdown
<!-- apologia: file=src/foo.py lines=12-14 -->
```python
<the exact source lines 12-14>
```
````

- The marker and fence must be in the same Markdown cell.
- Fences may use three or more backticks or tildes; the closing fence must be
  at least as long as the opening fence.
- If quoted content itself contains a three-backtick line, use four or more
  backticks for the outer fence.
- Do not use an info string as a marker; the info string is only a language
  hint.
- Markers render as nothing in JupyterLab; verify this before declaring the
  document readable.

Source AI-assistance notices and `--` edit blocks are source lines; quote them
and explain that they are review-status metadata. Apologia notebooks themselves
have no AI-assistance notice; only the `00-index` disclosure.

## Narrative notebooks are Markdown-only

Narrative notebooks use Markdown cells for prose and quoted code. Executable
code cells belong in `90-demos/`. This keeps the code in the narrative exact
(the checker compares fenced text) and avoids executing arbitrary code while
reading.

## Demo notebooks

`90-demos/` contains executable end-to-end/integration demonstrations at the
end of the narrative. Each demo:

- uses deterministic seeds and small synthetic or checked-in-safe data;
- runs in the **base conda environment**, like the rest of the apologia;
- stores its outputs;
- saves narrative figures under `90-demos/figures/` and embeds them with
  Markdown images that have meaningful alt text and visible captions;
- uses high-contrast, colorblind-safe palettes and does not encode meaning by
  color alone;
- explains what is being demonstrated, the expected result, and how to interpret
  it;
- avoids secrets, destructive operations, network dependencies, and long-running
  work.

Run demos with:

```sh
jupyter nbconvert --to notebook --execute --inplace 90-demos/90.01-example.ipynb
```

Demos do not replace line coverage; every source line is quoted in the narrative.
Export evaluated notebooks to `html/` and run the `notebook-a11y` static checks
before completion.

## References notebook

`99-references.ipynb` is the consolidated bibliography. Number entries and use
DOI links where available:

```markdown
1. Author, A. et al. *Title*. Journal (Year). https://doi.org/10.xxxx/xxxxx
```

Inline citations can be numeric (`[1]`) or author-year; be consistent. Wikipedia
links are acceptable for foundational background, not as a substitute for a
primary citation where one exists.

## Updating and renumbering

- Preserve existing numbers and links where possible.
- Use unused sibling numbers for new notebooks.
- Renumber only when a chapter is exhausted or a structural change requires it;
  update the index, all `(see also:)` links, and references.
- When a source file moves, move its explanation rather than duplicating it.
- Re-run the coverage checker after every structural or source change.
- Re-export `html/` and re-run the accessibility checks after notebook, figure,
  link, or asset changes.

## Accessibility references

See `../../notebook-a11y/SKILL.md`, `../../notebook-a11y/reference/wcag.md`, and
`../../notebook-a11y/reference/html-export.md` for the authoring, export, and
manual-review rules.
