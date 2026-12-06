# Apologia coverage and checker

The checker verifies text coverage and quote consistency. It does **not**
execute project code, write files, access the network, or judge whether an
explanation is true or whether concepts are introduced in the right order. It
also does not audit `html/` or accessibility; use `notebook-a11y` for that.

## Invocation

Inside the container:

```sh
python3 "$CLAUDE_CONFIG_DIR/skills/code-apologia/scripts/check_apologia.py" \
  --project /work/<project> \
  --apologia /work/apologia/<project>
```

The script is stdlib-only and runs in the base conda environment. It is
read-only.

Useful options:

```text
--project PATH              project repository root (required)
--apologia PATH             default: <project-parent>/apologia/<project-name>
--inventory                 list included/excluded files and reasons; no check
--json                      machine-readable report
--quiet                     failures and summary only
--strict                    warnings (moved quotes, structure issues) fail
--trailing-whitespace ignore|exact   default: ignore
--max-file-bytes N          default: 1048576; larger files are excluded+warned
--include-ext EXT            add an extension (repeatable or comma-separated)
--include-dir NAME           un-prune a default-excluded directory (repeatable)
--exclude GLOB               additional path exclusion (repeatable)
--include GLOB               re-include after exclusions (repeatable)
```

Exit codes:

- `0` — all included non-empty lines covered; no quote errors; warnings allowed
  unless `--strict`.
- `1` — verification failure: uncovered lines, missing targets, mismatched or
  ambiguous quotes, malformed markers, invalid notebooks, or `--strict`
  warnings.
- `2` — usage/configuration error: bad paths, missing project/apologia, invalid
  arguments.

## Marker grammar

A marker occupies its own line in a Markdown cell, followed by zero or more
blank lines and a fenced code block starting at column 0:

```markdown
<!-- apologia: file=src/foo.py lines=12-14 -->
```python
<the exact source lines 12-14>
```
```

- `file` is relative to the project root, uses `/`, and may not be absolute or
  contain `..`.
- `lines` is `N` or `N-M`, 1-based inclusive; `N <= M`; leading zeros are not
  accepted.
- One marker per fence; the marker and fence must be in the same Markdown cell.
- Fences use three or more backticks or tildes; the closing fence must use the
  same character and be at least as long as the opening fence.
- The fence must start at column 0. Do not put it inside a list or blockquote.
- An info string is only a language hint (`python`, `toml`, `text`, ...), not a
  marker.
- Markers in code/raw cells are warnings; narrative quotes belong in Markdown.
- Marker-looking text inside an unmarked fence is ignored.
- Source AI-assistance notices and `--` edit blocks are ordinary source lines
  and must be quoted like any other non-empty line.

## Quote matching

- Source text is decoded as UTF-8 (BOM removed), CRLF/CR are normalized to LF,
  and lines are split on `\n` (not `splitlines()`).
- Leading/internal whitespace must match exactly. Trailing spaces/tabs are
  ignored by default; `--trailing-whitespace exact` requires them.
- A quote that matches at the marker's range covers that range.
- If the quoted block does not match the claimed range but occurs exactly once
  elsewhere in the source, it is treated as **moved**: coverage is credited at
  the new location and a warning reports the new range. `--strict` makes moved
  quotes a failure.
- Multiple candidate locations are an error; make the line range unambiguous or
  quote a larger unique block.
- No candidate is a mismatch error; the quote and explanation must be updated.
- Overlapping and duplicate quotes are allowed; coverage is the union.
- Only exact or uniquely moved quotes count toward coverage.

## Included and excluded files

The checker walks the project filesystem (it does not rely on `.gitignore` or
`git ls-files`). It includes first-party source, tests, scripts, and config:

- common source extensions (Python, C/C++/CUDA, Fortran, Julia, R, MATLAB,
  shell, JavaScript/TypeScript, SQL, etc.);
- configuration extensions (`.toml`, `.yaml`, `.yml`, `.json`, `.ini`, `.cfg`,
  `.conf`, `.xml`, ...);
- named files such as `Dockerfile*`, `Makefile`, `CMakeLists.txt`,
  `requirements*.txt`, `environment*.yml`, `pyproject.toml`, `setup.py`,
  `setup.cfg`, `tox.ini`, `.gitignore`, `.gitattributes`, `.dockerignore`,
  `.editorconfig`, `.pre-commit-config.yaml`, `.env.example`, `.env.sample`,
  `.env.template`, `CITATION.cff`.

It excludes by default:

- documentation and notebooks (`.md`, `.rst`, `.tex`, `.bib`, `.ipynb`, `.txt`
  unless a named allowlist entry applies);
- generated/vendored trees (`.git`, `vendor`, `third_party`, `node_modules`,
  build/dist/target directories, caches, virtualenvs, etc.);
- lock files, minified files, generated bindings;
- data and binary files (archives, images, arrays, models, tables, databases,
  compiled objects, etc.);
- secrets (`.env`, `.env.*` except examples, keys, credentials, tokens); secret
  files are never included even with `--include`;
- the apologia directory itself.

`--include-dir` un-prunes a default-excluded directory. `--exclude` adds
exclusions. `--include` re-includes paths after default/user exclusions
(secret files remain excluded). `--include-ext` adds extensions.

Secret detection is filename-based. The checker does not scan file contents for
credentials, so if a first-party source or config file contains a real secret,
exclude that file manually, tell the user, and do not quote the secret.

The `--inventory` report is the source of truth for what the checker considered
included or excluded and why. Record deliberate exclusions in
`00-index.ipynb`.

## Coverage semantics

- Every non-empty line in an included file (including comments and docstrings)
  is required.
- Blank/whitespace-only lines are not required but may be included in a quote.
- Quoted line ranges cover their lines; quotes may overlap.
- Test files are included like any other first-party file; the checker also
  prints a separate test coverage summary. It cannot verify that tests are
  quoted *beside* the relevant code; that is a manual rule.

## Notebook structure checks

The checker warns (and `--strict` fails) on:

- missing `00-index.ipynb`, `01-overview.ipynb`, or `99-references.ipynb`;
- unexpected notebook names or demo notebook names;
- duplicate numeric prefixes among siblings;
- a narrative directory without a same-stem introduction notebook.

These checks support navigation; they do not replace the index review.

## Output

Text output reports each uncovered line with its text, each error/warning with
the notebook/cell/marker location, and a summary:

```text
UNCOVERED src/foo.py:12:     value = compute(inputs)
WARNING 02-utils/02.03-foo.ipynb cell 3: quote for src/foo.py lines=12-14 moved to lines=15-17
SUMMARY files=42 excluded=118 notebooks=18 lines=3811 covered=3811 ...
TESTS lines=420 covered=420
OK
```

`--json` emits a stable object with `project`, `apologia`, `summary`, `files`,
`excluded`, `quotes`, `uncovered`, `errors`, and `warnings`.

## Multi-project use

Run the checker once per project:

```sh
python3 .../check_apologia.py --project /work/foo --apologia /work/apologia/foo
python3 .../check_apologia.py --project /work/bar --apologia /work/apologia/bar
```

Do not cross-quote files from one project into another project's narrative.

## Updating an apologia

1. Run the checker and read the summary.
2. Moved quotes: update `lines=` using the reported new range.
3. Mismatched quotes: re-copy the source lines and revise the explanation if
   behavior changed.
4. Missing targets: remove or reassign the quote if a file was renamed.
5. Uncovered lines: add quotes in the relevant notebook or a new section.
6. Re-run until exit 0, then re-run demos if behavior changed.
7. Update the revision marker in `00-index.ipynb`.

## Fixture testing

A useful fixture should include source with comments/docstrings, a test file, a
config file, a script, and excluded generated/vendored/data/binary/secret files.
Exercise:

- a fully covered apologia that exits 0;
- removal of one quote → uncovered line;
- a changed quote → mismatch;
- a moved quote → warning (and failure under `--strict`);
- a missing target and an excluded target;
- a marker not followed by a fence and a marker in a code cell;
- `--include`/`--exclude`/`--include-dir`/`--inventory`;
- a notebook containing a four-backtick quote of a three-backtick line.
