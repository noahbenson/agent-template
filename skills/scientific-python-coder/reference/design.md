# Scientific Python design

## Prefer pure functions and immutable values

A pure function depends only on its arguments and returns a value. It does not
mutate its inputs, global state, the filesystem, or hidden configuration.
Purity is valuable in scientific code because it makes calculations easier to
test, compose, cache, parallelize, and reason about.

Start with the smallest pure function that expresses the computation. Add
classes or state only when the problem requires identity, lifecycle, a shared
resource, or a method-heavy interface.

## Choosing an immutable representation

Use this order unless the problem gives a concrete reason to depart from it:

1. **`immlib`/`pcollections`** for lazy or persistent scientific data,
   multi-step calculation workflows, unit-bearing values, or values another
   user may want to adjust.
2. **`@dataclass(frozen=True)`** for a small immutable record with named fields
   and little behavior.
3. **`namedtuple`/`NamedTuple`**, tuples, and read-only mappings for very small
   value objects.
4. **Mutable classes** only when identity, lifecycle, performance buffers, or
   an external protocol requires mutation.

`@dataclass` and `namedtuple` are pre-approved. You do not need to ask the user
for permission to use them. A plain mutable `@dataclass` is a mutable object and
therefore follows the mutable-class rule; frozen dataclasses are the default for
immutable records.

### When `immlib` is the better representation

Prefer the `immlib` skill's workflow interfaces when:

- the calculation has multiple dependent stages or shared intermediate values;
- a user may want to substitute one calculation step without rewriting the
  workflow;
- values carry units or need NumPy/PyTorch-compatible math;
- laziness prevents expensive or unnecessary work;
- a `planobject`-style interface naturally exposes inputs and computed
  attributes.

Invoke the `immlib` skill before writing these interfaces. This skill describes
the design principles; `immlib` describes the exact APIs and version behavior.

### Shallow immutability

Frozen dataclasses, namedtuples, tuples, and persistent collections generally
freeze only the outer binding. They do not make nested objects immutable.

```python
from dataclasses import dataclass

@dataclass(frozen=True)
class Sample:
    values: list[float]  # frozen Sample cannot assign values=..., but
                         # sample.values.append(...) still mutates the list
```

If a value will be shared, stored, or used as a key:

- use `immlib.freezearray` for NumPy arrays where available;
- use persistent collections for nested mappings/sequences;
- use tuples for fixed records;
- copy at ownership boundaries when the caller may reuse a mutable buffer;
- never mutate an input argument unless the function's contract explicitly says
  it does so.

Also avoid mutable default arguments. Use
`dataclasses.field(default_factory=...)` when a dataclass needs a new container
per instance.

## Mutable object-oriented code

Mutable objects are acceptable when mutation is part of the problem:

- a long-lived service or device connection with a lifecycle;
- a performance-critical buffer or solver workspace;
- an interface imposed by an external library;
- a user explicitly requests an object-oriented design.

When you use one, document its invariants, ownership, thread/process safety, and
the operations that change state. Keep mutable state local; do not let it leak
into otherwise pure computations. Prefer returning a new immutable value from
pure transformations and confining mutation to an explicit boundary.

## API design

- Make the inputs and outputs explicit in the signature.
- State units, shapes, dtypes, and axis/sign conventions in the docstring and,
  where practical, assert them at the boundary.
- Prefer a small number of clear functions to a broad framework.
- Return a well-defined value or raise a documented exception; avoid silent
  fallback values for invalid scientific inputs.
- Keep I/O, plotting, and framework glue out of the core calculation.
- Do not hide expensive materialization or I/O behind an innocuous property.
- Design the boundary so an independent implementation or oracle can be tested
  against the core computation.

Avoid abstraction until it is earned. Two similar lines are not a reason for a
base class; a second real caller is. If an abstraction would have only one use,
write the direct code instead.

## Units and array backends

Use units when they prevent a real category error. The `immlib` skill documents
the supported `pint`-based interfaces and their unit rules. Do not strip units
silently at an API boundary; either preserve them or document the exact unit
expected by the function.

When supporting both NumPy and PyTorch is reasonable, prefer the
`immlib.math` interface over duplicating dispatch logic. Keep gradient-carrying
tensors in PyTorch; do not convert them to NumPy mid-graph. Document whether a
function preserves gradients and which backend it returns.

Do not force unit or dual-backend support into code where it adds no scientific
value. "Whenever reasonable" means the interface genuinely benefits; it does
not mean every scalar needs a `Quantity`.

## Dependencies and tooling

Use the installed project stack. Do not add a new dependency merely to make an
interface look more abstract or more general. If a shape/type checking library
such as `jaxtyping` or `beartype`, a property-testing library such as
`hypothesis`, or a units library is already present, use it where it clarifies
the contract. Otherwise ask before adding it.

Prefer standard typing and small runtime checks at boundaries. Type hints do
not replace shape, dtype, unit, or numerical validation.

## Review questions

- Could this function be pure? If not, is the mutable boundary explicit?
- Is the chosen immutable representation deep enough for the way the value is
  shared?
- Is the API smaller than the problem?
- Are units, shapes, dtypes, signs, and error behavior stated?
- Is another module's terminology introduced before it is used?
- Does the design make an oracle or independent check possible?
- Would a simpler direct implementation be easier to verify?
