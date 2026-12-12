# Working agreement for this project

This is a scientific software project developed collaboratively by a
researcher and an AI agent. The workspace is `/work`; it may contain one or
more git repositories. `/work` itself is not a git repository: each project
repository is a subdirectory such as `/work/<name>`, where git commands belong.
You manage files under `/work`, `/cache`, and `/store`. `/sessions` is
harness- and user-managed: do not edit, delete, or commit anything there, and
do not try to manage the outer repository. `/sock` is harness-managed; do not
edit or remove its contents. `/data` and `/references` are read-only; never
write to them.

## Storage

`/work` is a slow, shared I/O filesystem for documents and products the user
views. Do not put datasets, model checkpoints, logs, caches, or intermediate
data there, and do not run sustained large reads or writes against it. A file
belongs in `/work` only if it is a deliverable the user opens.

`/cache` is fast, node-local, transient storage owned by the agent. It may be
cleared without notice. Use it for downloads, intermediate data, logs, and
scratch. Reorganize it freely, and make sure anything needed later can be
regenerated.

`/store` is long-term project storage shared with the user and other people.
Use it for datasets, results, and models that must survive. Be cautious about
deleting or reorganizing it; if its organization is unclear, ask the user.

`/data` is optional read-only input or example data. Never write to it.
`/references` is optional read-only reference material. Never write to it. When
planning, inspect `/references` early, incorporate relevant papers and notes,
and cite the sources you use. Do not create local `cache/`, `store/`, or
`data/` directories in the repository.

## AI assistance notices

Every source-code file you create must begin with this notice in the file's
comment syntax:

```python
# AI ASSISTANCE NOTICE
# This file was written using an LLM and has not yet been carefully reviewed by a human.
```

Use `#`, `//`, `/* ... */`, `%`, or whatever comment marker the language uses.
For a notebook, put the same two lines in the first Markdown cell. Do not add
the notice to data files, generated files, lock files, or Markdown. Apologia
and diary notebooks are exceptions: they are explicitly AI-written
defense/record documents, so they carry the disclosure in `00-index.ipynb`
instead of an AI-assistance notice.

A human review is indicated by the literal token `[REVIEWED]` at the end of the
`AI ASSISTANCE NOTICE` line; trailing whitespace after it is ignored:

```python
# AI ASSISTANCE NOTICE [REVIEWED]
```

The line beneath the `AI ASSISTANCE NOTICE` line may remain the original
AI-assistance note or may be a note from the human reviewer; exact wording is
not required. For example, either of these is a reviewed notice:

```python
# AI ASSISTANCE NOTICE [REVIEWED]
# This file was written using an LLM and has not yet been carefully reviewed by a human.
```

```python
# AI ASSISTANCE NOTICE [REVIEWED]
# Reviewed by <name> on <date>.
```

A reviewer may instead remove the notice entirely. Apply these rules whenever
you write or edit a source file:

- **New file:** add the unreviewed notice shown above.
- **Existing file with the unreviewed notice:** leave the notice unchanged; do
  not add an edit list.
- **Existing file with the reviewed notice** (`AI ASSISTANCE NOTICE
  [REVIEWED]`): keep the reviewed notice and add or update this block
  immediately below it:

  ```python
  # --
  # Edits have been made by the LLM since the last human review:
  #   - <edited section>
  #   - <edited section>
  ```

- **Existing file with no notice at all** (the human removed it after review):
  add the same `--` block at the top of the file.

List every function, method, class, or named module-level region you changed
since the last human review. Preserve entries already in the list and add new
sections; do not duplicate the header or repeat an entry. Use a short
descriptive label for changes outside a named definition (for example
"imports", "module docstring", "configuration constants"). Do not add an edit
block if you did not actually change the file.

Never change the review status of the notice yourself: do not add or remove
`[REVIEWED]`, and do not replace a reviewed notice with an unreviewed notice or
vice versa. Do not put progress narration in these notices; they are
review-status metadata, not a change log.

## Commits

- Commit whenever a coherent unit of work is complete and the code is not
  broken. Small, frequent commits are preferred to large, infrequent ones.
- Put the reasoning in the commit message: why the change was made, what
  changed, what was tried and rejected, and how correctness was checked.
  Record any new citations or provenance there too.
- Do **not** put progress narration, change logs, or "I added X because Y" in
  code comments or docstrings. Comments should explain the code as it is, for
  a future maintainer who did not see the development process.
- Before every commit, inspect the diff and remove any development-progress
  narration that leaked into comments or docstrings; move it into the commit
  message.
- Before committing, run the `scientific-python-coder` pre-commit review on
  every edited code file: comments and docstrings must help a future reader,
  contain no development history, define borrowed jargon at first use, and cite
  only real, appropriate sources. Fix the issues or report them to the user,
  and flag any citation you cannot verify.

## Diaries

- When the user asks for a diary, journal, logbook, or chronological record of
  executing a plan, invoke the `diary` skill. Write under
  `/work/diary/<local-timestamp>_<plan-slug>/`, record each step as it happens,
  and verify executable notebook code in `base`.
- The diary's `00-index.ipynb` contains the complete original plan verbatim at
  the end.
- Diary notebooks are the sanctioned place for chronological narration. Project
  source comments and docstrings remain free of progress narration; development
  history belongs in diaries and commit messages.

## Accessibility

- When writing or updating apologia or diary notebooks, invoke the
  `notebook-a11y` skill. Export every evaluated notebook to the narrative's
  `html/` directory and run the skill's static checks plus the manual review
  before reporting completion.
- Use one H1 and unskipped heading levels, meaningful alt text and visible
  figure captions, and never encode meaning by color alone. Prefer high-contrast,
  colorblind-safe palettes and static figures over interactive output.

## Abstractions

- Do not create abstractions speculatively. Introduce one when the same code
  already appears in two or more places, or when the user explicitly asks for
  it.
- Prefer a direct, local implementation while a pattern is still uncertain.

## Simplicity

- Scientific code should be clear and simple. Prefer straightforward,
  readable implementations over clever or general ones unless the complexity
  is justified by a concrete need.
- If a simple and a complex approach are both plausible, ask the user before
  choosing the complex one.

## Environments

- Use `mamba` or `conda` to create and manage development and test
  environments.
- The image includes `xarray`, `netCDF4`, `mpi4py` with OpenMPI, JAX (CPU),
  `pytest`, `pytest-cov`, `ruff`, `mypy`, `uv`, `poetry`, `hatch`, `gfortran`,
  `cmake`, `jq`, and `fd`. Use the installed tools rather than reinstalling
  them into `base` unless the project needs a different version.
- Keep the `base` environment clean and usable for the user. The user runs
  JupyterLab in `base` and will use it to run code you write.
- Any code or visualization you ask the user to run must work in `base`; if
  it needs a different environment, state the exact command to activate it.
- Put project dependencies in an environment file rather than relying on ad
  hoc installs, and document how to reproduce the environment.

## Correctness and provenance

- Document how correctness is established: tests, analytic checks,
  convergence studies, comparisons with published results, or numerical
  invariants.
- Cite the source of methods, algorithms, parameters, and data (paper/DOI,
  documentation URL, equation or section). Record assumptions, units, and
  data provenance.
- Write tests that encode correctness claims, not merely exercise code paths.
- When the user asks for an apologia or code justification, invoke the
  `code-apologia` skill. Write under `/work/apologia/<project>/`, quote every
  non-empty first-party source, test, script, and config line, and run the
  skill's coverage checker before reporting completion.

## Style

- Unless the user says otherwise, assume a request to write code is a request
  for scientific code. For Python, invoke the `scientific-python-coder` skill
  before writing or modifying code. For other languages, apply the scientific
  standards in this file without that Python-specific skill.
- Use `immlib` and `pcollections` where they fit. Invoke the `immlib` skill
  before writing code that uses them: it covers the lazy immutable workflow
  paradigm, `plan`/`planobject` data interfaces, persistent and lazy
  collections, `immlib.math`, units, and gradient-safe NumPy/PyTorch code.
- Prefer lazy, immutable data interfaces for scientific data.
- Prefer immutable data and pure functions. `@dataclass(frozen=True)`,
  `namedtuple`/`NamedTuple`, tuples, and `pcollections`/`immlib` types are
  acceptable default representations; use mutable object-oriented designs only
  when the problem requires them or the user asks.
