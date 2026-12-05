# `sessions/` — agent session history

This directory is mounted at `/sessions` in the container. It belongs to the
outer repository and is managed by the user; the agent must not modify or
commit it.

Claude Code is launched with:

```text
CLAUDE_CONFIG_DIR=/sessions/claude
```

so its settings, per-project trust state, and transcripts live here:

```text
sessions/
└── claude/
    ├── settings.json                 # cleanup period, theme (committable)
    ├── .claude.json                  # generated trust/onboarding state (ignored)
    ├── CLAUDE.md                     # copied from ../CLAUDE.md each start (ignored)
    ├── skills/                       # copied from ../skills each start (ignored)
    ├── sessions/                     # runtime session locks (ignored)
    └── projects/
        └── -work/                    # project slug for cwd /work
            ├── <session-id>.jsonl
            └── <session-id>/         # subagent transcripts, tool results
```

Other agents can use `sessions/<agent>/` in the same way.

## Resuming and handing off

Inside the container:

```sh
claude --resume              # pick a previous session
claude --resume <session-id> # resume a specific one
```

To hand work to another person or machine, commit the transcript files (and
whatever config you want to share) in the outer repository. On the other
machine, clone the outer repository, start the container, and resume.

The repository's `.gitattributes` marks `sessions/**/*.jsonl` with
`merge=union`. Two people who both append to the same session file will get a
union merge rather than a conflict, but the result can be semantically messy;
prefer separate sessions and document any handoff.

## What not to commit

Transcripts are plaintext. They can contain file contents, command output,
data, and anything a tool read. Do not commit secrets. The recommended cache
and log exclusions are in `.gitignore`; transcripts under `projects/` are
intentionally not ignored so handoff works.

`cleanupPeriodDays` is seeded to a high value (3650) in `settings.json`; lower
it if you do not want to retain histories.

## Ownership

The user commits sessions. The agent runs in `/work` and is instructed not to
manage the outer repository or `/sessions`.
