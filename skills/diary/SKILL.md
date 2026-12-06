---
name: diary
description: Use when the user asks for a diary, journal, logbook, or chronological record of executing a plan, or asks you to document a multi-step task as a sequence of Jupyter notebooks.
---

# Plan-execution diary

A diary is a chronological, evidence-backed record of executing a plan. It
documents what the agent did, what it observed, what it concluded, and what
changed in the plan. It is written for the user to read in numeric order and
for a future agent to resume from, not as a raw transcript, a code review, or a
commit message.

## Non-negotiables

- Write one diary per plan under `/work/diary/<timestamp>_<plan-slug>/`.
- Keep notebooks, plots, and exported HTML under `/work`; put full redacted
  logs and intermediate data under `/cache/diary/<timestamp>_<plan-slug>/`;
  put durable final datasets and models under a user-approved `/store`
  location. Do not create log or data directories under `/work`.
- Write and update the diary while executing; do not reconstruct it from memory
  at the end, except for work explicitly marked `reconstructed`.
- Keep one readable narrative in numeric order, from `00-index.ipynb` through
  the final notebook.
- `00-index.ipynb` carries the AI-authorship disclosure. Diary notebooks carry
  no per-file AI-assistance notice.
- Put historical commands, edits, outputs, and conclusions in Markdown cells.
  Use executable code cells only for safe analysis and plots.
- Record every substantive command or action, its result, the conclusion, and
  the consequence for the plan. The only omission is a minor error corrected
  immediately with no side effects.
- Explain every concept at or before its first use. Use backward
  `(see also: ...)` links for concepts already introduced, Wikipedia for
  foundational background, and DOI/primary sources for complex methods.
- Plot quantitative, comparative, distributional, diagnostic, or convergence
  results whenever a plot is relevant.
- Every executable code cell must run in the base conda environment, which the
  user uses to view the notebooks.
- Make the notebooks and exported HTML accessible under WCAG 2.2 AA: one H1,
  unskipped headings, meaningful alt text and captions, no color-only encoding,
  and static figures with high-contrast, colorblind-safe palettes.
- Export all evaluated notebooks to `<diary>/html/` and pass the
  `notebook-a11y` checks before reporting completion.
- The complete original plan must appear verbatim in Markdown cells at the end
  of `00-index.ipynb`.
- Never record secrets, credentials, private keys, tokens, or personal data.
  Redact saved logs as well as notebook text.
- The diary lives outside project repositories. Do not commit it from a project
  repository; the user commits the outer workspace.
- Read the manual final checklist and verify the notebooks before reporting
  completion.

## When to use

Use this skill when the user asks for a diary, journal, logbook, or
chronological record of executing a plan, including requests such as “keep a
diary of this plan” or “record what you do as you go.”

Do not use it for an apologia or code justification (use `code-apologia`), a
one-line summary, a commit message, or ordinary code changes. A diary records
plan execution, not the defense of a finished codebase.

If the plan is not yet approved or its acceptance criteria are unclear, settle
the plan first. The diary starts when execution starts.

## Location, timestamp, and plan name

Create:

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

- Use local container time from `date +%Y-%m-%dT%H:%M`, for example
  `2026-12-05T19:55_add-baseline-metrics`.
- The timestamp is an ordering and disambiguation prefix, not precise
  provenance. File modification times are sufficient for fine chronology; do
  not add timestamps to every action.
- If the filesystem rejects `:`, use `-` in the time and note the deviation in
  the index.
- Derive the plan slug from the approved plan title or a short user-provided
  name: lowercase ASCII, replace non-alphanumeric runs with `-`, trim leading
  and trailing hyphens, and limit it to 60 characters. Ask the user if the plan
  name is ambiguous.
- If the directory already exists, append `-2`, `-3`, etc. to the slug. Never
  overwrite an existing diary. Reuse an existing directory only when resuming
  the same execution.

The diary is outside the project repository. Do not run `git add` or
`git commit` inside it from a project repository. Record project commit SHAs
and changes when they matter, and leave ownership of the outer workspace to the
user.

## Workflow

1. **Confirm the plan.** Identify the approved plan, acceptance criteria,
   project root, and any non-goals. If the user asks for a diary after work has
   started, record the known earlier actions and mark them `reconstructed`.
2. **Scaffold.** Create the diary directory, `00-index.ipynb`,
   `90-summary.ipynb`, `99-references.ipynb`, `artifacts/README.md`,
   `artifacts/plots/`, and `/cache/diary/<diary-directory>/{logs,data}/`.
3. **Write the index.** Add the disclosure, how-to-read notes, plan and
   acceptance-criteria table, notebook map, concept ledger, deviations table,
   artifact map, verification table, and resume block. Append the complete
   original plan verbatim at the end.
4. **Execute one step at a time.** Create the step notebook before the work,
   record each substantive action, and finish with results, interpretation,
   plan impact, and the next action.
5. **Update the index after each step.** Update status, notebook map, concept
   ledger, deviations, artifacts, and the resume block.
6. **Save evidence.** Save full redacted logs and small intermediate plotting
   data under `/cache/diary/<diary-directory>/`; save figures under
   `artifacts/plots/` and embed them with Markdown alt text and captions. Put
   durable final results in `/store`, not `/cache`.
7. **Write the summary.** Compare results with the acceptance criteria, list
   delivered changes, verification, deviations, remaining work, and risks.
8. **Consolidate references.** Put numbered DOI/documentation/Wikipedia entries
   in `99-references.ipynb`.
9. **Export and audit accessibility.** Use `notebook-a11y` to write `html/`,
   run the static checks, complete the manual review, and record the result in
   the index and summary.
10. **Review and verify.** Read the diary in numeric order, check concept order
    and links, execute notebooks with code cells in base, and run the manual
    checklist.
11. **Report.** Give the user the diary path, status, verification result,
    accessibility result, artifacts, deviations, and open risks.

## Notebook hierarchy

```text
00-index.ipynb
01-<step>.ipynb
02-<phase>.ipynb
02-<phase>/
  02.01-<topic>.ipynb
  02.02-<topic>.ipynb
03-<step>.ipynb
90-summary.ipynb
99-references.ipynb
```

- Every numeric component is two zero-padded digits.
- Slugs are lowercase ASCII kebab-case.
- Numeric depth-first order is the reading order; do not rely on filesystem or
  JupyterLab sorting.
- `01`–`89` are execution steps, `90` is the summary, and `99` is references.
- A directory uses the same stem as its introduction notebook
  (`02-<phase>.ipynb` introduces `02-<phase>/`).
- Leave gaps rather than renumbering existing notebooks. Split a large phase
  recursively with the same prefix scheme.
- Do not put scratch notebooks, `.ipynb_checkpoints`, or unrelated notebooks
  under the diary root.
- See `reference/notebooks.md` for the full grammar and templates.

## The index

`00-index.ipynb` is navigation, status, and the plan of record. It opens with:

> This diary was written by the AI agent while executing a plan. It records
> what the agent did, what it observed, and what it concluded. It is a
> chronological record, not a substitute for human review or independent
> verification.

It contains:

- how to read the diary, including that fenced historical commands must not be
  rerun and that executable cells are safe plots/analysis;
- the plan and acceptance-criteria table with notebook links and status;
- the notebook map and outcome summary;
- the concept ledger;
- the decisions and deviations table;
- the artifact map;
- the verification table;
- the resume block;
- links to every notebook;
- the complete original plan, verbatim, at the end.

The original-plan section is mandatory. Copy the entire approved plan into
Markdown cells at the end of the index, preserving its headings, numbered
steps, acceptance criteria, code fences, constraints, and wording. Do not
paraphrase, summarize, or omit parts. If the plan changes during execution,
leave the original plan untouched and record the change in a separate “Plan
revisions” section before the original-plan section (or in the decisions and
deviations table) so the original plan remains the final section.

If the original plan is unavailable verbatim, include the best reconstruction
and mark it `reconstructed`; do not present a reconstruction as the original.

## Step notebooks

Each plan step or phase gets a notebook. It contains:

- a title and a historical-record banner explaining that fenced commands are
  records and must not be rerun;
- purpose, plan item, acceptance criterion, and status;
- prerequisites and backward `(see also: ...)` links;
- the concepts introduced in this notebook, with explanations or citations;
- actions, one `###` section per substantive action;
- results and evidence, including limitations;
- plots with their interpretation;
- plan impact and the next action;
- “What you should be able to verify.”

For each action, record the exact command or code, working directory, exit
status, salient output, files or state changed, the conclusion, and the plan
impact. A timestamp is optional; notebook order and file mtimes are enough.

## Recording rules

Record every substantive command or action. For reads and inspections, record
them when a conclusion depends on them; do not dump entire files.

Omit a failure only when all of these hold:

1. it is a local typo, syntax error, wrong flag, or equally minor mistake;
2. it had no side effects on files, data, environments, networks, or jobs;
3. it was corrected in the immediately following action;
4. the approach and intended result were unchanged; and
5. it did not affect the plan, evidence, or interpretation.

If any condition is uncertain, add a one-line note. Never omit a failure that
changed state, consumed resources, revealed a wrong assumption, or affected
results.

Long outputs: keep the first and last relevant lines plus all error lines,
insert an explicit omission marker, and link the full redacted log. If a full
log was not captured and rerunning is destructive or expensive, record that
limitation instead of rerunning.

Secrets: never record API keys, tokens, passwords, cookies, private keys,
credentialed URLs, personal data, or session transcripts. Redact consistently
as `<redacted>`, including saved logs, and tell the user if a secret may have
been exposed.

Plan deviations: record them in the step notebook and in the index deviations
table. State what changed, why, the effect on remaining steps, and who approved
it. Ask before a material change and mark the original item `superseded`.

Destructive or irreversible actions: flag them before execution, require user
approval, keep them out of executable code cells, and record a “do not rerun”
note.

See `reference/recording.md` for the full action grammar and checklist.

## Narrative, concepts, and citations

Read `../code-apologia/reference/writing.md` for the full reader model,
notebook structure, concept-ledger, evidence, and citation rules. The essential
rules are repeated here so the diary stands on its own.

- Write for a competent programmer or scientist who has not seen this session.
  Define project-specific terms, notation, units, assumptions, and invariants.
- Explain concepts at or before first use. Add backward
  `(see also: [name](notebook.ipynb#anchor))` links for earlier concepts.
- Use a valid Wikipedia link for foundational background; cite primary
  sources, preferably with DOIs, for complex or specialized methods. Use
  versioned documentation for software behavior.
- Explain why the result supports the conclusion, not merely what command was
  run. State limitations and what the evidence does not establish.
- Keep prose readable; group repetitive actions, but record every substantive
  action. Do not turn the diary into a raw terminal dump.
- The apologia’s “No development narration” rule does not apply: a diary is
  explicitly chronological. Chronological narration belongs here and in commit
  messages, not in project source comments or docstrings.
- If an earlier notebook used a concept before it was explained, add a clearly
  marked clarification or addendum rather than rewriting the historical record,
  and update the concept ledger.

## Plots and the base environment

- Use executable code cells only for safe analysis and plotting. Historical
  commands, edits, and outputs belong in Markdown fences.
- Do not use `!` shell escapes, `%pip`, `%conda`, `%run`, `subprocess`,
  `os.system`, network access, or destructive operations in code cells.
- Code cells must run top-to-bottom from a clean kernel in the base conda
  environment. Verify imports rather than assuming a package is present.
- If a result requires a project environment, compute it during execution, save
  a small CSV/JSON/NumPy artifact under
  `/cache/diary/<diary-directory>/data/`, and plot from that artifact with
  base-only libraries. Cache data is transient; record how to regenerate it or
  place durable final data in `/store`.
- Do not install packages into base without asking. Record the base Python and
  library versions in the index.
- Plot results when they are numeric, comparative, distributional, time-series,
  residual, convergence-related, or diagnostic. If no plot is relevant, say why.
- Label axes and units, use deterministic seeds, save figures under
  `artifacts/plots/`, keep understandable outputs, and explain how to interpret
  the plot.
- Embed each narrative figure with Markdown alt text and a visible caption. Do
  not rely on inline code output for the exported HTML; the export strips image
  outputs.
- Use high-contrast, colorblind-safe palettes and do not encode meaning by
  color alone.
- Verify with:

  ```sh
  jupyter nbconvert --to notebook --execute --inplace <notebook> \
    --ExecutePreprocessor.timeout=120
  ```

  Inspect the stored outputs and confirm the saved figures exist.
- Export evaluated notebooks to `html/` with `export_notebooks_html.py`, run
  `check_notebook_a11y.py` on the notebooks and HTML, and complete the manual
  review. `html/` is generated and separate from `artifacts/`.

## Resuming or updating a diary

- Read `00-index.ipynb` first, then the last step notebook and
  `90-summary.ipynb`.
- Use the resume block to find the last completed action, current state, next
  action, commands that must not be rerun, and open questions.
- Add new notebooks with unused sibling numbers; do not renumber existing ones.
- Preserve historical entries. Add corrections, clarifications, and revisions in
  clearly marked sections rather than rewriting the past.
- Re-run executable notebooks after changing artifacts or plot code, and update
  the index links, statuses, and verification table.
- If the underlying plan changes materially, record the change and ask the user
  before continuing.

## Final checklist

- [ ] The diary directory and all notebook names follow the timestamp, numbering,
      and kebab-case rules.
- [ ] `00-index.ipynb`, `90-summary.ipynb`, and `99-references.ipynb` exist.
- [ ] The index links to every notebook and every notebook is reachable.
- [ ] The index contains the AI disclosure and the complete original plan,
      verbatim, at the end.
- [ ] Every plan step has a notebook, or its omission is documented.
- [ ] Every substantive command/action is recorded, with the minor-error
      exception applied correctly.
- [ ] Each action has a conclusion and plan impact.
- [ ] Concepts are introduced before use; see-also links point backward;
      citations are valid.
- [ ] Plot code is present where relevant, runs in base, and has labelled axes
      and stored output.
- [ ] Every narrative figure has meaningful alt text and a visible caption; no
      meaning is carried only by color; the manual accessibility review is
      recorded.
- [ ] Every evaluated notebook is exported to `html/`, and the static
      accessibility checks pass.
- [ ] Notebooks, plots, and HTML are under `/work`; full logs and intermediate
      data are under `/cache`; durable final data is under a user-approved
      `/store` path. No `artifacts/logs/` or `artifacts/data/` directory was
      created under `/work`.
- [ ] Historical commands are Markdown-only; no executable cell replays a
      destructive command.
- [ ] No secret, credential, token, private key, or personal data appears in a
      notebook or saved log.
- [ ] The summary compares results with acceptance criteria and lists remaining
      work and risks.
- [ ] The resume block reflects the final state.
- [ ] Diary notebooks have no per-file AI-assistance notice; the index disclosure
      is present.
- [ ] The diary is outside project repositories and was not committed from one.

## References

- [notebooks.md](reference/notebooks.md) — directory grammar, index and notebook
  templates, artifacts, notebook mechanics, and update rules.
- [recording.md](reference/recording.md) — action granularity, record fields,
  errors, long outputs, secrets, deviations, resume support, and voice.
- [writing.md](../code-apologia/reference/writing.md) — full narrative,
  concept-ledger, evidence, and citation rules; ignore its “No development
  narration” section for diaries.
- [../notebook-a11y/SKILL.md](../notebook-a11y/SKILL.md) — WCAG 2.2 AA
  authoring, HTML export, and audit rules.
