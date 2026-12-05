# `share/` — host/container shared files

`share/` is mounted at `/share` in the container. Use it for files that need
to be visible on both the host and in the agent container but do not belong
to the project repository under `work/`: shared datasets, figures, scratch
files, or coordination notes.

The contents of this directory are ignored by git except for this README. To
track a specific file or directory, unignore it in the repository's
`.gitignore`. Do not put secrets here: the agent can read everything under
`/share`.
