# `skills/` — Claude Code skills

Each subdirectory is a skill:

```text
skills/
└── <skill-name>/
    ├── SKILL.md          # required: frontmatter + instructions
    ├── reference/        # optional supporting files
    └── scripts/          # optional helper scripts
```

On container start, the entrypoint copies everything under this directory to
`$CLAUDE_CONFIG_DIR/skills/` (`/sessions/claude/skills/`). Claude Code loads
those as user skills. Restart the container after adding or editing a skill
(or run `/reload-skills` inside a session).

The included `scientific-python-coder` skill is the default for Python code:
scripts, analysis, tests, notebooks, and libraries. It covers risk-scaled
numerical verification and provenance, explicit units/shapes/dtypes/tolerances,
NumPy-style docstrings with type hints, immutable and pure-functional design
using `@dataclass(frozen=True)`, `namedtuple`, `pcollections`, or `immlib`, real
and appropriate citations, and a pre-commit review of comments and docstrings.
Use its lighter path for one-off utilities. When code uses `immlib` or
`pcollections`, invoke both skills.

The included `immlib` skill documents the `immlib`/`pcollections` lazy immutable
paradigm, workflows, units, and NumPy/PyTorch/pint-tolerant math. Read it before
writing scientific code that uses those libraries.

The included `code-apologia` skill defines how to write a line-by-line,
concept-ordered defense of a project as notebooks under `/work/apologia/`. It
includes a stdlib-only coverage checker in `scripts/check_apologia.py`.

The included `diary` skill defines how to keep a chronological, evidence-backed
notebook diary of executing a plan under `/work/diary/`. It includes notebook
and recording references and reuses the apologia's narrative rules; the
complete original plan is appended verbatim to `00-index.ipynb`.

The included `notebook-a11y` skill defines WCAG 2.2 AA authoring and auditing
for apologia/diary notebooks and their exported HTML. It covers alt text,
caption, heading, color/contrast, and colorblind-safe plotting rules, and
includes `scripts/export_notebooks_html.py` and
`scripts/check_notebook_a11y.py`.

Keep `SKILL.md` focused and under 500 lines; put long API details in
`reference/` files and link to them from `SKILL.md`.
