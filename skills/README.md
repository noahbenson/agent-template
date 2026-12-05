# `skills/` — Claude Code skills

Each subdirectory is a skill:

```text
skills/
└── <skill-name>/
    ├── SKILL.md          # required: frontmatter + instructions
    └── reference/        # optional supporting files
```

On container start, the entrypoint copies everything under this directory to
`$CLAUDE_CONFIG_DIR/skills/` (`/sessions/claude/skills/`). Claude Code loads
those as user skills. Restart the container after adding or editing a skill
(or run `/reload-skills` inside a session).

The included `immlib` skill documents the `immlib`/`pcollections` lazy immutable
paradigm, workflows, units, and NumPy/PyTorch/pint-tolerant math. Read it before
writing scientific code that uses those libraries.

Keep `SKILL.md` focused and under 500 lines; put long API details in
`reference/` files and link to them from `SKILL.md`.
