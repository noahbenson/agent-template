# Scientific verification

The purpose of verification is to make a wrong scientific result detectable, not
merely to exercise code paths. A test that only checks that a function returns a
value does not establish correctness.

## The oracle ladder

Use the strongest practical oracle for the risk:

1. **Closed form or analytic solution** — compare with an exact result.
2. **Independent slow implementation** — a straightforward reference that is
   obviously correct enough to trust for small cases.
3. **Invariants and symmetries** — conservation, normalization, scaling,
   permutation, transpose, or unit relations that must hold.
4. **Limiting and degenerate cases** — zero, empty, constant, infinite, singular,
   or boundary regimes with known behavior.
5. **Convergence or manufactured solutions** — verify the expected order and
   error trend, not just a single value.
6. **Randomized/property tests** — check relations over generated inputs.
7. **Golden/snapshot regression** — detects change; it does not establish
   correctness. Use it only after an independent check.

For numerical kernels, a slow reference implementation can remain as a
permanent test oracle even after the optimized version exists. Compare both on
small randomized cases; do not delete the slow reference merely because the
optimized path is faster.

## Risk-scaled rigor

| Code | Minimum evidence |
|---|---|
| One-off script or simple deterministic transform | Smoke or end-to-end run; edge cases; inspect output |
| Numerical function or library API | Analytic/invariant/limiting-case tests; documented tolerances |
| Solver, simulation, or iterative method | Residual/convergence checks plus one independent case |
| Statistical/data analysis | Assumptions, missing-data handling, uncertainty, and a known-answer or synthetic check |
| Long-running or experimental computation | The above plus a run manifest and preserved artifacts |

Use the lighter path for exploratory or one-off code, but say which checks were
skipped and why. Increase rigor when the result may support a scientific claim.

## Test patterns

- **Smoke test:** runs the entry point on a tiny, valid input and checks the
  output type/shape and basic invariants.
- **Known-answer test:** compares with an analytic or published value.
- **Slow reference test:** compares optimized and obvious implementations over
  random small inputs.
- **Property/metamorphic test:** checks relations such as identity,
  associativity where valid, scaling, or round-trip behavior. Use Hypothesis
  only when it is already available or the user approves adding it.
- **Convergence study:** refines resolution/step size and checks the observed
  error order.
- **Regression test:** pins a previously verified output or bug case.

A test should be able to fail. When practical, deliberately corrupt the
implementation (flip a sign, perturb a constant, transpose an axis) and confirm
that the test detects it. A test nobody has seen fail is weak evidence.

## Tolerances

Derive tolerances from precision, conditioning, and operation count. State
whether they are absolute, relative, or scale-aware. Use
`numpy.testing.assert_allclose`, `pytest.approx`, or explicit error norms.
Never loosen a tolerance solely to make a test pass; investigate the cause.

Be explicit about exact equality: valid for integers, indices, booleans, and
exact combinatorial results; usually invalid for floating-point reductions.

## Reproducibility and run manifests

For experiments, simulations, model training, and long jobs, write a manifest
before or during execution and keep it with the outputs. A practical minimum:

- command and working directory;
- repository commit, branch, and dirty/clean state;
- resolved parameters after defaults and overrides;
- Python and dependency versions, or a lockfile/container identifier;
- random seeds and named RNG streams;
- CPU/GPU/BLAS/MPI/thread configuration;
- input paths and checksums;
- output paths, checksums, status, and timing;
- known deviations or failed attempts.

Keep raw outputs immutable. Derive figures and summaries from preserved
artifacts, not by editing data in place. Small manifests can live with project
results; large outputs and logs belong in `/store` or `/cache` according to
`CLAUDE.md`, never in `/work`.

## Tooling

Use the project's existing stack:

- `pytest` for tests;
- `numpy.testing` and `pytest.approx` for numerical comparisons;
- standard `typing` for annotations;
- `pytest.mark.slow`, `skipif`, and fixtures to separate expensive checks.

Do not install Hypothesis, jaxtyping, beartype, pint, or another dependency into
the base environment without asking. If such a tool is already present, use it
where it genuinely improves the contract or evidence.

## Reporting

Report:

- checks run and their results;
- checks intentionally skipped and why;
- numerical tolerances and their justification;
- known assumptions, limitations, and residual risk;
- whether results are reproducible from recorded inputs and environment;
- any test that could not be run because of missing data or hardware.

Do not claim that a result is verified merely because the process exited
successfully. Do not hide a failed or inconclusive check; mark it clearly.
