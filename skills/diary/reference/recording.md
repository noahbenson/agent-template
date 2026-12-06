# Recording plan execution

## Step and action granularity

- A **plan step** is an item in the approved plan with a concrete outcome or
  acceptance criterion. It normally gets one notebook.
- An **action** is a command, file edit, test run, plot, decision, error,
  observation, or user interaction inside a step. Use one `###` section per
  substantive action.
- An **observation** is what the action showed; a **conclusion** is what it
  means; a **plan impact** is what changes because of it.
- Split a step into nested notebooks when it has independent sub-steps, more
  than roughly eight to ten actions, or more than roughly 600 lines. Preserve
  numeric prefixes and add a same-stem introduction notebook.

Record every substantive command or action. Record a read or inspection when a
conclusion depends on it; do not dump whole files or every file read.

## Chronology and timestamps

- The notebook order is the primary chronology. File modification times are
  sufficient for fine timing.
- The diary directory timestamp is only an ordering and disambiguation prefix.
- A notebook may state its date or start/end time, but do not add timestamps to
  every action unless the user asks.
- Write as you execute. If the diary starts after work has begun, record the
  known earlier actions, mark them `reconstructed`, give lower-confidence
  conclusions, and state the diary’s true start time.

## Required fields by action kind

| Kind | Required record |
|---|---|
| Shell command | Working directory, exact command, exit status, salient output, files/state changed, conclusion, plan impact, full-log path |
| File edit | Path, intent, changed definitions or sections, key diff hunks, verification (test/lint/import/visual), conclusion, plan impact |
| Test run | Exact command, pass/fail counts, failures with messages, interpretation, plan impact |
| Plot | Input artifact, code cell, axes labels and units, seed, saved path, Markdown alt text/caption, palette/contrast note, interpretation |
| Decision | Options considered, chosen option, reason, alternatives rejected, approver, plan impact |
| Error | Command, exact error text, diagnosis, fix, state effects, plan impact |
| External/network | Request or URL (redacted), response summary, data provenance, rate limits, failure handling |
| Long job | Start/end, resources, monitoring, output path, exit status, conclusion |
| User interaction | Question asked, answer, effect on the plan |

Every action ends with a **Conclusion** and a **Plan impact**. “None” is a valid
plan impact and is useful.

## Minor-immediate-error exception

Omit a failure only when all five conditions hold:

1. It is a local typo, syntax error, wrong flag, or equally minor mistake.
2. It had no side effects on files, data, environments, networks, or jobs.
3. It was corrected in the immediately following action, before other work.
4. The correction preserved the approach and produced the intended result.
5. It did not change the plan, acceptance criteria, evidence, or interpretation.

If any condition is uncertain, add a one-line note. Never omit a failure that:

- produced partial output or changed any state;
- consumed significant resources or started a long-running job;
- revealed a wrong assumption, a data problem, or a project defect;
- required a change of approach or user approval; or
- is likely to recur.

For an omitted minor error, record the corrected command and result. There is no
need to narrate the typo itself.

## Long outputs

- Keep the first and last relevant lines and every error line.
- Insert an explicit omission marker, for example:
  `[... 1,234 lines omitted; full log: /cache/diary/<diary-directory>/logs/02.02-fit-baselines.log ...]`
- Save the complete redacted output at execution time, preferably with `tee`.
- Do not rerun a destructive or expensive command just to recover a missing
  log. Record the limitation and what is known.

## Secrets and redaction

- Never paste API keys, tokens, passwords, cookies, private keys, credentialed
  URLs, personal data, or session transcripts.
- Prefer commands that read secrets from environment variables rather than
  echoing them.
- Redact consistently as `<redacted>` in notebooks and saved logs.
- Logs under `/cache` are outside the repository and transient, but treat them
  as public and redact them before saving.
- If a secret appears in output, remove it from the notebook and any saved log,
  and tell the user that it may have been exposed.

## Plan deviations

- Record the deviation in the step notebook under **Plan impact**.
- Add a row to the index **Decisions and deviations** table.
- State what changed, why, the evidence, the effect on remaining steps, and who
  approved it.
- Ask the user before a material change. Mark the original plan item
  `superseded`; keep the original plan text unchanged.

## Destructive and irreversible actions

- Flag the action in the notebook before executing it.
- Require explicit user approval for irreversible operations.
- Keep the command in Markdown, never in an executable code cell.
- Record the exact command, its effects, and a “do not rerun” note.
- Add the command to the index **Resume here** block.

## Resume support

Update the index **Resume here** block after each notebook:

- last completed action and notebook;
- current repository state: branch, commit SHA, and uncommitted changes;
- environment state and any running processes;
- next action;
- commands that must not be rerun;
- open questions or user decisions.

A resuming agent reads `00-index.ipynb` first, then the last step notebook and
`90-summary.ipynb`, then continues with unused notebook numbers.

## Reconstructed actions

If the diary starts after execution has begun:

- record only what is supported by the conversation, logs, or artifacts;
- mark the entry `reconstructed`;
- state the source of the reconstruction and its uncertainty;
- give lower-confidence conclusions;
- state the diary’s true start time and what is missing.

Never present reconstructed material as a live record.

## Voice

Use past tense for actions (“Ran…”, “Observed…”, “Changed…”) and present tense
for current conclusions (“The baseline now…”, “The remaining risk is…”). Be
neutral, specific, and concise. The diary is a chronological narrative, not a
chatty transcript or a raw terminal dump.
