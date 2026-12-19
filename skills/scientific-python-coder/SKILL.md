---
name: scientific-python-coder
description: Use when writing, modifying, or reviewing scientific Python code — scripts, analysis, tests, notebooks, scientific libraries/APIs, numerical methods, data, simulations, units, arrays/tensors, reproducibility, and scientific documentation. Use for ordinary Python too unless the user says ordinary tooling standards suffice.
---

# Scientific Python coder

Scientific code is code whose output may support a scientific claim. Its most
dangerous failure is often a plausible wrong number, not an exception. This
skill defines the default standards for Python code in this project: explicit
scientific reasoning, numerical evidence, useful documentation, verified
citations, and simple APIs built from immutable data and pure functions.

## Scope

- Apply this skill to all Python by default: scripts, analysis, tests,
  notebooks, and libraries. Use the lighter path in
  [verification.md](reference/verification.md) for one-off utilities and
  exploratory code.
- For languages other than Python, follow the scientific standards in
  `CLAUDE.md`; this skill's Python-specific details do not apply.
- When code uses `immlib` or `pcollections`, invoke the `immlib` skill as well.
  That skill owns the exact APIs, version behavior, units, and NumPy/PyTorch
  dispatch; this skill owns the coding, documentation, and verification
  standards.
- Chronological narration belongs in diaries, apologia, commit messages, and
  project changelogs. It does not belong in source comments or docstrings.

## Non-negotiables

- **Write for a future human reader.** Comments and especially docstrings must
  explain the code as it currently is: purpose, invariants, assumptions, units,
  shapes, and non-obvious mechanisms. Never use them to narrate the code's
  history, describe what was changed, or explain why the code arrived in its
  current state unless the user explicitly requests it.
- **Audit documentation before every commit.** Review every edited code file,
  not only the diff. Remove history narration, define borrowed jargon at first
  use, make docstrings useful with little surrounding context, and verify that
  every citation is real and supports the claim it accompanies. Fix issues or
  report blockers before committing.
- **Do not confuse passing tests with correct science.** Choose evidence that
  can detect a plausible wrong result: analytic solutions, independent slow
  implementations, invariants, limiting cases, convergence studies, or
  carefully justified regression tests.
- **Prefer the simplest readable implementation.** Do not introduce
  abstractions, frameworks, class hierarchies, or generality until the same
  need already appears in multiple places or the user asks for it.
- **Prefer immutable data and pure functions.** Use mutable object-oriented
  design only when the problem genuinely requires identity, stateful
  resources, or mutation, or when the user asks for it.
- **Verify APIs against installed versions.** Do not invent function
  signatures, parameters, defaults, or deprecation advice. Inspect the installed
  package, official versioned documentation, and existing project patterns.

## Workflow

1. **Frame the scientific problem.** Identify the observable, inputs, expected
   outputs, units, shapes, dtypes, assumptions, data provenance, and what
   evidence would establish correctness.
2. **Inspect before editing.** Read the relevant source, tests, docs,
   dependency pins, and existing conventions. Check `/references` when planning
   or when the problem may depend on prior work.
3. **Design the smallest useful interface.** Make inputs and outputs explicit,
   state units/shapes/dtypes and error behavior, and choose an oracle for
   correctness before optimizing or generalizing.
4. **Implement directly.** Use established scientific libraries rather than
   hand-rolled numerical methods unless the project specifically requires a
   new implementation. Keep pure computation separate from I/O and presentation.
5. **Verify in proportion to risk.** Apply the oracle ladder and tolerances in
   [verification.md](reference/verification.md) and
   [numerics.md](reference/numerics.md). Record checks run, checks skipped, and
   residual uncertainty.
6. **Document the current code.** Write useful comments and docstrings while
   implementing; do not save documentation for a later rewrite. Public APIs
   require NumPy-style docstrings and type hints, with units/shapes/dtypes where
   relevant.
7. **Audit before committing.** Run the checklist below on every edited code
   file. Treat unresolved history narration, misleading documentation, and
   unverifiable citations as blockers unless the user explicitly accepts them.
8. **Report honestly.** State the evidence, commands, environment, limitations,
   and any correctness risk that remains.

## Immutable and functional design

Prefer, in order:

1. `immlib` and `pcollections` interfaces for lazy/immutable scientific data,
   unit-bearing values, and multi-step calculation workflows.
2. `@dataclass(frozen=True)` for simple immutable records.
3. `namedtuple`/`NamedTuple`, tuples, and read-only mappings for very small
   value objects.
4. Mutable classes only when the problem requires mutable state or the user
   asks for an object-oriented design.

`@dataclass` and `namedtuple` are pre-approved; do not ask the user for
permission merely to use them. Use the frozen form when the value is meant to
be immutable. `immlib`'s workflow and `planobject` paradigms are preferred when
the computation is complex, unit-bearing, lazy, gradient-bearing, or likely to
be adjusted by another user. Invoke the `immlib` skill before writing those
interfaces.

Persistent and frozen types are often only **shallowly** immutable. A frozen
dataclass or namedtuple prevents attribute rebinding, but a nested list,
dictionary, or NumPy array can still be mutated; the same is true of a value
stored inside a persistent collection. Freeze arrays when sharing them (for
example with `immlib.freezearray`), use persistent collections for nested
structures, never mutate caller-owned inputs, and document ownership and
lifetime. See [design.md](reference/design.md).

## Data contracts and units

Make units, shapes, dtypes, axis order, signs, coordinate conventions, and
tolerances explicit in signatures, docstrings, assertions, or tests. Validate
at boundaries; convert to the chosen backend once; then keep the computation
consistent.

When units matter, use `pint` through the interfaces documented by the
`immlib` skill. When both NumPy arrays and PyTorch tensors are plausible, use
`immlib.math` where reasonable. Keep `requires_grad` tensors in PyTorch and do
not route them through NumPy or `immlib.to_array` in the middle of a gradient
graph. Do not force a units library or a dual-backend API when it is not
meaningful.

## Verification is risk-scaled

Use the cheapest evidence that can actually detect the failure mode:

- simple deterministic code: smoke and edge-case tests;
- numerical kernels: analytic solutions, invariants, limiting cases, and
  convergence or independent-reference checks;
- scientific libraries: public-API tests, numerical oracles, version-compatible
  regression tests, and documented tolerances;
- experiments and long-running computations: the above plus a run manifest
  recording code state, environment, seeds, inputs, outputs, and status.

Do not add dependencies without asking. Use `pytest`, `numpy.testing`,
`pytest.approx`, and standard typing by default; mention Hypothesis, jaxtyping,
beartype, or similar tools only when they are already present or clearly
warranted by the problem. The base environment must remain usable for the user.

## Documentation and citations

Every non-trivial function and class needs a useful docstring, even if it is
private. Public APIs use NumPy-style sections: summary, extended summary,
Parameters, Returns/Yields, Raises/Warns when relevant, Notes, References,
Examples, and See Also. Include type hints and state units, shapes, and dtypes
where they are not obvious.

Comments should explain intent, invariants, assumptions, units, and non-obvious
mechanisms. They should not restate the code line by line or narrate its
history. If a comment contains history or a changelog entry, move it to the
project changelog when one exists, or report it to the user.

Define terminology and concepts imported from other files the first time they
appear. A reader should be able to understand a function from its own docstring
and the references it provides, without reconstructing the whole library. Every
citation must be real and appropriate to the specific claim; verify DOIs, URLs,
and source relevance and flag anything you cannot verify. See
[documentation.md](reference/documentation.md).

## Simplicity

- Do not create a helper, base class, registry, or abstraction for one use.
- When performance is not critical, prefer explicit or straightforward array to
  clever code when the simple version is easier to verify and maintain.
- Do not generalize for hypothetical future callers.
- If a simple and a complex design are both plausible, ask the user before
  choosing the complex one.
- Keep pure computation separate from I/O, plotting, and framework glue.

## Checklist before returning or committing

- [ ] Every edited source file was scanned for history/change-log comments and
      docstrings.
- [ ] Borrowed jargon and concepts are defined at first use; cross-references
      point to the right definitions.
- [ ] Every non-trivial docstring is useful without surrounding context and
      states units/shapes/dtypes where relevant.
- [ ] Citations exist, are appropriate to the claim, and were checked; failures
      are reported.
- [ ] No single-use abstraction or speculative generality was introduced.
- [ ] Immutable/pure design was used where reasonable; nested mutable values
      were frozen or copied.
- [ ] Correctness evidence is recorded; tolerances are justified; tests can
      fail if the implementation is wrong.
- [ ] Reproducibility/provenance is recorded for experiments and long jobs.
- [ ] No undeclared dependencies, base-environment changes, storage violations,
      or accessibility regressions were introduced.
- [ ] Unresolved issues and limitations are reported rather than hidden.

## References

- [design.md](reference/design.md) — pure functions, immutable representations,
  shallow-immutability caveats, mutable-class exceptions, and API design.
- [numerics.md](reference/numerics.md) — data contracts, floating-point hazards,
  convergence, statistics, backend dispatch, determinism, and tolerances.
- [verification.md](reference/verification.md) — risk-scaled oracle ladder, test
  patterns, run provenance, tooling, and reporting.
- [documentation.md](reference/documentation.md) — comments, NumPy docstrings,
  jargon, citation verification, and the pre-commit audit.
- [../immlib/SKILL.md](../immlib/SKILL.md) — exact `immlib`/`pcollections`
  workflow, units, and NumPy/PyTorch APIs.
