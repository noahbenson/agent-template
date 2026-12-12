# Numerical and data contracts

Scientific code often fails silently: it runs, returns a plausible number, and
the error is discovered only after it has influenced a figure, a model, or a
claim. Numerical work therefore needs explicit contracts and evidence.

## Write the data contract down

At every public or scientific boundary, make these explicit:

- physical units and unit system;
- array shapes and the meaning of each axis;
- dtype and precision, including whether float32 is intentional;
- index base (0- or 1-based) and coordinate order;
- sign conventions, normalization, and Fourier/transform conventions;
- valid ranges, missing values, and boundary representations;
- tolerances and the scale on which they apply.

State the contract in the docstring, enforce it with a boundary check when the
cost is reasonable, and test it. Do not make callers infer a convention from
implementation details.

## Floating-point hazards

- **Cancellation:** subtracting nearly equal values loses precision. Rearrange
  formulas or use stable implementations.
- **Overflow/underflow:** prefer `expm1`, `log1p`, and `logsumexp` for
  exponentials and logarithms near zero or far from one.
- **Accumulation order:** floating-point addition is not associative. Parallel
  reductions, different BLAS thread counts, and reordered loops can change the
  last bits; use tolerances rather than bitwise equality unless the format is
  exact.
- **Narrow dtypes:** integer overflow and float32 accumulation can silently
  produce wrong results. Choose dtype deliberately and test at realistic scale.
- **Conditioning:** a correct algorithm can still amplify input error. Report or
  test conditioning for ill-posed inversions and linear solves.
- **NaN/Inf:** decide whether they are invalid, missing, a valid limit, or a
  sentinel; do not let them propagate unnoticed.
- **Special functions:** use library implementations and document their
  branch cuts, domains, and unit expectations.

Use exact equality only for exact integers, indices, booleans, or explicitly
exact representations. Use scale-aware absolute/relative tolerances for floating
point.

## Iterative and approximate methods

For iterative solvers, optimizers, and discretizations, record:

- the convergence criterion and the quantity it measures;
- the achieved residual or error estimate, not only the iteration count;
- the stopping rule and behavior at the iteration limit;
- the discretization/truncation error and its expected order;
- the effect of tolerances on the scientific conclusion.

A solver that exits successfully has not necessarily converged to the right
answer. Check residuals, limiting behavior, and at least one independent case.

## Statistical reasoning

When results are inferential:

- state the sampling unit, sample size, and data-generating assumptions;
- report uncertainty and effect sizes, not only p-values;
- account for multiple comparisons when the analysis makes many claims;
- distinguish missing data, non-detects, below-LOQ values, saturation, and true
  zeros;
- do not impute or filter silently;
- do not treat a high R², a low loss, or a significant test as sufficient
  validation by itself.

If the analysis is exploratory, say so and distinguish it from confirmatory
evidence.

## Array and tensor backends

When supporting NumPy and PyTorch:

- choose the backend at the boundary and keep it consistent inside a
  computation;
- document the return type and whether gradients are preserved;
- keep `requires_grad` tensors in PyTorch and avoid NumPy conversions in the
  middle of a graph;
- do not assume a NumPy scalar promotes a narrow array the way a Python scalar
  does;
- distinguish views from copies and avoid mutating a caller's buffer;
- use `immlib.math` where it provides the unit-aware, backend-tolerant
  interface; see the `immlib` skill for exact rules.

If JAX, CuPy, or another backend is present, state the portability contract
rather than assuming NumPy semantics.

## Determinism and parallelism

Record and control the sources of nondeterminism that matter:

- random seeds and named RNG streams;
- thread counts for BLAS/OpenMP and reduction order;
- MPI rank layout and collective order;
- GPU device, atomics, and library determinism settings;
- filesystem order when results depend on directory traversal.

A deterministic result on one machine is not proof of reproducibility on
another. State the environment and the level of reproducibility you verified.

## Tolerances

Choose tolerances from precision, conditioning, scale, and operation count.
Justify them in the test or docstring. A tolerance that is loosened only to make
a failing test pass is a bug report, not a fix. Prefer scale-aware checks:

```python
import numpy as np

np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)
```

Use `pytest.approx` for scalars and small structures when it expresses the
intent clearly. Use exact equality for exact integer/index results.

## Data provenance

Record where inputs came from, what transformations were applied, and which
software/parameters produced an output. Do not silently overwrite raw data.
Distinguish measured, simulated, derived, and imputed values. When a result is
used in a claim, make it traceable to the inputs and computation that produced
it.

## Review questions

- What is the unit, shape, dtype, and axis convention at this boundary?
- Which operation is most likely to lose precision or overflow?
- Is the solver's convergence independently checked?
- Are missing values and non-detects handled explicitly?
- Does the result change when thread count, seed, or backend changes?
- Is the tolerance justified rather than tuned to pass?
