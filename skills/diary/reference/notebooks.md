# Diary notebook conventions

## Identity and naming

```text
/work/diary/<YYYY-MM-DDTHH:MM>_<plan-slug>/
  artifacts/README.md
  artifacts/plots/   # user-viewed figures
  html/              # generated accessible HTML mirror
  *.ipynb

/cache/diary/<YYYY-MM-DDTHH:MM>_<plan-slug>/
  logs/              # full redacted command output, transient
  data/              # small intermediate plotting inputs, transient
```

- The timestamp is local container time from `date +%Y-%m-%dT%H:%M`.
- The timestamp is an ordering and disambiguation prefix; file modification
  times are sufficient for fine chronology. Do not add a timestamp to every
  action.
- If the filesystem rejects `:`, use `-` in the time and record the deviation in
  the index.
- The plan slug is lowercase ASCII kebab-case, uses `-` between words, is
  trimmed, and is at most 60 characters.
- Ask the user if the plan name is ambiguous. If the directory exists, append
  `-2`, `-3`, etc. to the slug; never overwrite.

Exact pattern:

```text
^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}_[a-z0-9]+(?:-[a-z0-9]+)*$
```

## Hierarchy and numbering

```text
00-index.ipynb
01-<step>.ipynb
02-<phase>.ipynb
02-<phase>/
  02.01-<topic>.ipynb
  02.02-<topic>.ipynb
02.02-<topic>/
  02.02.01-<subtopic>.ipynb
03-<step>.ipynb
90-summary.ipynb
99-references.ipynb
```

Rules:

- Every numeric component is two zero-padded digits.
- A notebook filename ends with a lowercase ASCII kebab-case slug:
  `[a-z0-9]+(-[a-z0-9]+)*`.
- Numeric depth-first order is the reading order. Do not rely on filesystem or
  JupyterLab lexicographic sorting.
- `01`–`89` are execution steps, `90` is the summary, and `99` is references.
  Do not use `91`–`98`.
- A directory uses the same stem as its introduction notebook:
  `02-<phase>.ipynb` introduces `02-<phase>/`.
- Sibling numbers may have gaps. Use a gap to insert a notebook without
  renumbering existing files. Never renumber an existing diary notebook unless
  the user asks.
- Split an oversized step recursively with the same prefix scheme.
- Do not put scratch notebooks, `.ipynb_checkpoints`, or unrelated notebooks
  under the diary root.

Regexes:

```text
Root step notebook:
^(0[1-9]|[1-8][0-9])-[a-z0-9]+(?:-[a-z0-9]+)*\.ipynb$

Nested notebook:
^(0[1-9]|[1-8][0-9])(?:\.\d{2})+-[a-z0-9]+(?:-[a-z0-9]+)*\.ipynb$

Directory:
^(0[1-9]|[1-8][0-9])(?:\.\d{2})*-[a-z0-9]+(?:-[a-z0-9]+)*$

Special root notebooks:
00-index.ipynb
90-summary.ipynb
99-references.ipynb
```

## `00-index.ipynb`

The index is navigation, status, and the plan of record. It opens with:

> This diary was written by the AI agent while executing a plan. It records
> what the agent did, what it observed, and what it concluded. It is a
> chronological record, not a substitute for human review or independent
> verification.

### Required sections

```markdown
# Diary: <plan title>

## Disclosure

> This diary was written by the AI agent while executing a plan. ...

## Identity

- **Plan:** <name>
- **Plan source:** <path, commit, or conversation summary>
- **Project:** `/work/<project>` at `<git SHA>`, branch `<branch>`
- **Diary started:** `<YYYY-MM-DDTHH:MM>` (local container time)
- **Diary finished:** `<YYYY-MM-DDTHH:MM>` or `in progress`
- **Status:** `in progress` | `complete` | `partial` | `blocked` | `abandoned`
- **Environment:** base conda; Python and key library versions
- **Agent/session:** optional session id or transcript reference

## How to read this diary

Read the notebooks in numeric order. Fenced commands and their outputs are a
historical record: do not rerun them. Executable code cells are safe
analysis/plots that read saved artifacts. Links to logs, data, and figures are
relative to this directory.

## Plan and acceptance criteria

| # | Plan item | Acceptance criterion | Notebook | Status |
|---|---|---|---|---|
| 1 | ... | ... | [01-...](01-....ipynb) | planned |

Status values: `planned`, `in progress`, `done`, `blocked`, `skipped`,
`superseded`.

## Notebook map

| Notebook | Purpose | Outcome |
|---|---|---|

## Concept ledger

| Concept | First introduced | Treatment |
|---|---|---|
| baseline model | 01-plan-and-inventory | explanation + Wikipedia |
| residual | 02.03-validate-baselines | explanation + plot |
| paired bootstrap | 03-compare-metrics | explanation + DOI |

## Decisions and deviations

| Step | Decision or deviation | Reason | Plan impact | Approved by |
|---|---|---|---|---|

Plan-impact values: `none`, `confirms step`, `changes next step`,
`requires user decision`, `blocks`, `supersedes`.

## Artifacts

| Artifact | Produced by | Description |
|---|---|---|
| `/cache/diary/<diary-directory>/logs/02.02-fit-baselines.log` | 02.02 | full command output (transient) |
| [plot](artifacts/plots/02.03-residual-histogram.png) | 02.03 | residual histogram |

## Verification

| Check | Command | Result | Evidence |
|---|---|---|---|

## Accessibility and HTML export

- The exported HTML mirror lives at `html/`; link `html/00-index.html`.
- Record the `check_notebook_a11y.py` result and the manual-review outcome.
- Note any complex widgets, raw HTML/JS, media, or math that remain a
  limitation.

## Resume here

- **Last completed:** ...
- **Current state:** ...
- **Next action:** ...
- **Do not rerun:** ...
- **Open questions / user decisions:** ...

## Notebooks

- [00-index](00-index.ipynb)
- [01-...](01-....ipynb)
- ...
- [90-summary](90-summary.ipynb)
- [99-references](99-references.ipynb)

## Original plan

<!-- The complete approved plan follows verbatim in Markdown cells. -->

<the complete original plan, unchanged>
```

### The original-plan section

The index must end with the complete original plan rendered in Markdown cells.
Copy the entire approved plan, preserving:

- headings, numbering, and ordering;
- acceptance criteria and constraints;
- code fences and inline code;
- names, paths, commands, and citations;
- the original wording.

Do not summarize, paraphrase, trim, or reorganize it. If the plan is long, use
several Markdown cells in order; do not split it across notebooks.

If the plan is revised during execution, leave the original-plan cells
unchanged. Put a separate “Plan revisions” section before the original-plan
section (or in the Decisions and deviations table), so the original plan remains
the final section:

```markdown
## Plan revisions

| When (notebook) | Original item | Revision | Reason | Approved by |
|---|---|---|---|---|
```

If the plan is unavailable verbatim, include the best reconstruction marked
`reconstructed` and explain why the original is not available. A reconstruction
must not be presented as the original.

## Step notebook template

````markdown
# 02 — Fit baseline models

> **Historical record.** The fenced commands and outputs below are a record of
> what the agent ran. Do not rerun them. Only executable code cells, which read
> saved artifacts, are intended to be run.

## Purpose

One paragraph explaining what this step accomplishes and why it matters to the
plan.

## Plan step

- **Plan item:** ...
- **Acceptance criterion:** ...
- **Status:** in progress | done | blocked

## Prerequisites

- (see also: [01-plan-and-inventory](01-plan-and-inventory.ipynb))
- (see also: [baseline model](01-plan-and-inventory.ipynb#baseline-model))

## Concepts introduced

- **<concept>** — explanation; Wikipedia link for foundational background, or a
  DOI/official documentation link for a specialized method.
- **<concept>** — ...

## Actions

### Action 1 — <short title>

- **Kind:** command | edit | test | plot | decision | error | observation
- **Working directory:** `/work/<project>`
- **Command:**

```sh
<exact command>
```

- **Exit status:** `0`
- **Salient output:**

```text
<first/last relevant lines; mark omissions explicitly>
```

- **Files or state changed:** `<paths>` or `none`
- **Conclusion:** what the output means for the project and the plan.
- **Plan impact:** `none` | `confirms step` | `changes next step` | ...
- **Evidence:** `/cache/diary/<diary-directory>/logs/02.02-fit-baselines.log`

### Action 2 — <short title>

...

## Results and evidence

Narrative: what the step established, which commands and artifacts support it,
and what it does not establish. Mention limitations and uncertainty.

## Plots

Explain why a plot is relevant. If none is relevant, state why.

```python
from pathlib import Path

import matplotlib.pyplot as plt
import pandas as pd

DIARY = Path("/work/diary/<diary-directory>")
CACHE = Path("/cache/diary/<diary-directory>")
PLOTS = DIARY / "artifacts" / "plots"
PLOTS.mkdir(parents=True, exist_ok=True)

data = pd.read_csv(CACHE / "data" / "baseline-metrics.csv")

fig, ax = plt.subplots(figsize=(6, 4))
ax.hist(data["residual"], bins=30, color="steelblue", edgecolor="black")
ax.set_xlabel("Residual [target units]")
ax.set_ylabel("Count")
ax.set_title("Baseline residuals")
fig.savefig(PLOTS / "02.03-residual-histogram.png", dpi=150, bbox_inches="tight")
plt.close(fig)
```

![Residuals cluster near zero with a few positive outliers](artifacts/plots/02.03-residual-histogram.png)

**Figure 1.** Residuals from the baseline model. The dashed line marks zero.

Use a high-contrast, colorblind-safe palette and add a second channel such as
line style or marker shape when color distinguishes groups. The alt text states
the finding; the visible caption supplies the details.

## Plan impact

What this step changed in the remaining plan; deviations with reasons and
approval; anything the user must decide before the next step.

## What you should be able to verify

- [ ] ...
- [ ] ...

## Next

Link to the next notebook or state the next action.
````

## Action record template

Use one `###` section per substantive action. A compact record is acceptable
when the action is simple, but include the exact command/code, working
directory, exit status, salient result, conclusion, and plan impact.

Command record:

````markdown
### Action — run the baseline test suite

- **Kind:** test
- **Working directory:** `/work/<project>`
- **Command:**

```sh
pytest -q tests/test_baselines.py
```

- **Exit status:** `0`
- **Salient output:**

```text
12 passed in 3.42s
```

- **Conclusion:** the baseline implementation satisfies the tested invariants.
- **Plan impact:** none; continue to the next step.
- **Evidence:** `/cache/diary/<diary-directory>/logs/03-baseline-tests.log`
````

File-edit record: state the path, intent, changed definitions or sections, key
diff hunks, and the verification (test, lint, import, or visual check). Do not
paste an entire file unless the file is short and the content is necessary.

Decision record: state the options considered, the chosen option, the reason,
alternatives rejected, who approved it, and the plan impact.

Error record: state the command, exact error text, diagnosis, fix, state
effects, and plan impact. Do not omit consequential failures.

## `90-summary.ipynb`

```markdown
# Summary

Back-links: [00-index](00-index.ipynb),
[plan and acceptance criteria](00-index.ipynb#plan-and-acceptance-criteria).

## Outcome by acceptance criterion

| Plan item | Acceptance criterion | Result | Evidence |
|---|---|---|---|
| ... | ... | met / partially met / not met | [notebook/artifact] |

## Delivered changes

- Files, commits, data, environments, and external effects.

## Verification performed

| Check | Command | Result | Evidence |
|---|---|---|---|

## Accessibility and HTML export

- `html/` mirrors every evaluated notebook; the index links `html/00-index.html`.
- Static check result: ...
- Manual review: contrast, colorblind behavior, keyboard order, and any
  complex rendered content.

## Deviations from the plan

| Step | Deviation | Reason | Effect |
|---|---|---|---|

## Remaining work

- [ ] ...

## Risks, limitations, and follow-ups

...

## Where to look first

- [key notebook](...)
- [key artifact](...)
```

## `99-references.ipynb`

```markdown
# References

## Papers and methods

1. Author, A. et al. *Title*. Journal (Year). https://doi.org/10.xxxx/xxxxx

## Software and documentation

2. NumPy Developers. *NumPy documentation*, version X.Y.
   https://numpy.org/doc/stable/

## Foundational background

3. Wikipedia. *<Article>*. https://en.wikipedia.org/wiki/...
```

Number the entries, use inline numeric citations consistently, use DOIs where
available, use versioned documentation for software behavior, and use
Wikipedia only for foundational background. Do not invent a citation.

## Artifacts

```text
/work/diary/<diary-directory>/
└── artifacts/
    ├── README.md      # layout, naming, and redaction rules
    └── plots/         # PNG/SVG figures referenced by notebooks

/cache/diary/<diary-directory>/
├── logs/              # full command output, redacted, transient
└── data/              # small CSV/JSON/NumPy inputs for plots, transient
```

- From a root step notebook, link plots as `artifacts/plots/...`; from a nested
  notebook, use `../artifacts/plots/...` (add another `../` per directory
  level).
- Name artifacts with the notebook prefix, for example
  `02.02-fit-baselines.log` and `02.03-residual-histogram.png`.
- Cache logs and data are transient and may disappear. Record their absolute
  paths as inline code, not Markdown links, so exported HTML does not contain
  broken links. Put durable final datasets or models in `/store`; ask the user
  if the `/store` location is unclear.
- Use `/data` for read-only input data and `/references` for papers and notes;
  never write to either.
- Redact secrets from logs and artifacts before saving.
- Link plots from the index and from the notebook that produced them.
- `html/` is a generated sibling, not an artifacts directory. It mirrors the
  notebook tree and copies referenced local assets under the diary root; cache
  and store paths are not copied.

## Notebook mechanics

Create and update notebooks with `nbformat` (available in base) or standard
`.ipynb` JSON. Each notebook needs:

- a `cells` list with Markdown and code cells;
- a `python` or `python3` kernelspec;
- valid JSON and no scratch checkpoints.

Validate JSON after writing:

```sh
python3 -m json.tool 01-step.ipynb >/dev/null
```

Use standard Markdown headings, lists, tables, and fenced code blocks. Keep
executable code cells self-contained from a clean kernel and compatible with
the base environment. Use absolute `/work/diary/<diary-directory>/...` paths
for notebooks and plots, and absolute `/cache/diary/<diary-directory>/...` or
`/store/...` paths for evidence and durable data, so cells work both in
JupyterLab, whose kernel cwd is `/work`, and under `nbconvert`.

Export and audit after the notebooks are evaluated:

```sh
python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/export_notebooks_html.py" \
  --root /work/diary/<diary-directory>
python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/check_notebook_a11y.py" \
  --root /work/diary/<diary-directory> \
  --html /work/diary/<diary-directory>/html \
  --strict
```

The exporter strips inline image outputs; use saved figures with Markdown alt
text and captions. `html/` is generated, not source.

## Links, anchors, and updating

- Use relative links (`01-step.ipynb`) from the index and between notebooks.
- Use anchors for headings when linking to a concept, for example
  `01-step.ipynb#baseline-model`.
- Link backward with `(see also: ...)`; a link to a later notebook is a forward
  reference, not an introduction.
- Update the index after every step: statuses, notebook map, concept ledger,
  deviations, artifacts, verification, and the resume block.
- Append new notebooks with unused numbers. Preserve old entries and add
  clarifications or revisions in clearly marked sections.
- Re-run executable notebooks after changing plot code or artifacts, and verify
  their outputs.
