# `references/` — read-only reference material

`references/` is mounted read-only at `/references` in the container. Put papers,
textbooks, notes, and other reference material here when the agent should be
able to consult them.

- The agent must inspect `/references` early when planning and incorporate any
  relevant material, with citations to the source.
- Do not edit `/references` from inside the container. Add or change files on
  the host; the mount is intentionally read-only.
- Only this README is tracked by git. Other contents are ignored by default so
  that PDFs and licensed material are not committed accidentally. Unignore a
  specific file in `.gitignore` if it should be shared through the repository.
- To use a different directory, replace the default `./references` source in
  `docker-compose.yml`, or set `AGENT_APPTAINER_REFERENCES_DIR` for Apptainer.
  The replacement is still mounted read-only.
- Do not put secrets, credentials, or private keys here. The agent can read
  everything under `/references`.

PDF tooling is available in the image: `pdftotext`/`pdfinfo` from
`poppler-utils`, and `pypdf` in the base Python environment.
