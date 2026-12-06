# `work/` — the agent's workspace

This directory is mounted at `/work` in the container and is the container's
working directory. It is for documents and products the user views: project
source, notebooks, figures, and exported HTML. Do not put datasets, logs,
caches, or intermediate data here; use `/cache` for transient scratch and
`/store` for long-term project data and results.

`work/` may contain one or more git repositories, user-viewed documents, or
nothing at all. `work/` itself is not a git repository; run git commands inside
the project repository, for example `work/<name>`. The template does not
require a particular project layout.

## Typical setup: one project as a submodule

```sh
# from the outer repository root
git submodule add <project-url> work/<name>
git commit -m "Add <name> as a work submodule"
bin/agent-start
```

Inside the container:

```sh
cd /work/<name>
git status
git commit ...
```

## How git metadata is made visible

`work/` is mounted at `/work`; `references/` is mounted read-only at
`/references`, and `/cache`, `/store`, and `/data` are separate storage paths.
A normal submodule keeps its git metadata in the outer repository's
`.git/modules/` and writes a `.git` file inside the submodule that points to
it, for example:

```text
gitdir: ../../.git/modules/<submodule-name>
```

Compose additionally mounts `./.git/modules` at `/.git/modules`. From
`/work/<name>` that relative pointer resolves to `/.git/modules/<submodule-name>`,
and the submodule's `core.worktree` resolves to `/work/<name>`. Git therefore
works normally inside the container: no wrapper, environment variable, or
special command is needed for `status`, `diff`, `log`, `add`, or `commit`.

The modules directory is keyed by the submodule *name*, not its path; mounting
the whole `.git/modules` directory handles any name. Only submodule git
metadata is exposed — the outer repository's main `.git/config`, refs, and
objects are not mounted. A submodule's own remote URL is visible in its config,
so avoid embedding credentials in remote URLs.

The container sets `safe.directory=*` (it is a single-user sandbox) and uses
the `GIT_AUTHOR_*` / `GIT_COMMITTER_*` values from `.env` (committer falls back
to author when blank), so commits work even if the host and container UIDs
differ.

If you add another submodule under `work/` while the container is running, it
works immediately: the `.git/modules` directory mount is live.

## If you have no submodule yet

`git submodule add` creates `.git/modules`. If `work/` contains no submodule,
that directory may not exist. Compose is configured not to create it as root,
so either run `bin/agent-start` (which creates it) or run:

```sh
mkdir -p .git/modules
docker compose up -d
```

## Pushing

The workspace, read-only references, and submodule git metadata are mounted. No
SSH keys or credential helper are mounted by default, so commits work inside
the container but pushes should normally be done on the host. If you want
pushes from inside, explicitly mount an SSH agent socket or configure a deploy
credential; do not copy private keys into the repository.

## Caveats

- The submodule's gitdir pointer must be relative (git's default). An outer
  repository that is itself a worktree or uses `--separate-git-dir` needs the
  Compose mount adjusted.
- A repository cloned directly into `work/` (not as a submodule) carries its own
  `.git` directory inside the mount and also works.
