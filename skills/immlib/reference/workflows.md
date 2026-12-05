# immlib workflows reference

`immlib.workflow` builds lazy DAGs from pure functions. The three levels are:

1. `calc` — one calculation, decorated function or `calc` object.
2. `plan` — a persistent mapping of names to calcs, wired by input/output names.
3. `plandict` — a lazy, persistent instance of a plan with inputs bound.
4. `planobject` — an immutable class whose attributes are plan outputs.

## `@calc`

### Forms

```python
@il.calc                      # one output named after the function
def area(width, height): ...

@il.calc("mean", "var")       # named outputs
def stats(data): ...

@il.calc(None)                # no outputs; eager side effect
def save_report(report): ...

@il.calc("image", lazy=False, lrucache=32, pathcache=True)
def load_image(path): ...
```

Signature:

```python
il.calc(*outputs, name=None, lazy=True, lrucache=0, pathcache=None, indent=None)
```

- Inputs are inferred from the function signature.
- `*args` and `**kwargs` are rejected.
- Output names must be valid Python identifiers.
- NumPy-style docstrings are parsed into `input_docs` and `output_docs`
  (`Parameters`/`Returns` or `Inputs`/`Outputs`).
- `lazy=False` calcs are *requirements*: they run when a `plandict` or
  `planobject` is constructed, and again on input updates.
- `@calc(None)` forces no outputs and eager execution.
- `lrucache=n` wraps the function with `functools.lru_cache`; `inf` means
  unbounded.
- `pathcache=True` adds a keyword-only `cache_path=None` input if absent and
  caches results on disk with `joblib`; `pathcache=<dir>` fixes the directory.

The decorator returns the function itself with a `.calc` attribute.
`is_calcfn(fn)` is true for decorated functions; `is_calc(fn)` is only true for
a `calc` object.

Calcs are immutable after construction and pickle by reference to their
module-level function. Locally defined calcs and copies made by
`rename_keys`/`with_lrucache`/`with_pathcache` cannot be pickled.

## `plan`

```python
stats_plan = il.plan(check=check_data, stats=calc_stats)
stats = stats_plan(data=[1.0, 2.0, 3.0])
```

Plan construction:

- Every parameter name is matched to the calc that produces it.
- Values no calc produces become plan **inputs**.
- Two calcs producing the same value raise `ValueError` (the message suggests
  subclass overrides when relevant).
- A calc whose output is also one of its inputs is a **filter**. Filters run
  before ordinary consumers and transform the value; several filters can
  chain.
- The topological order is deterministic; filters are prioritized.
- Cycles raise `ValueError` ("unreachable calcs ... circular dependency").
- All plans implicitly have a `cache_path` input (default `None`).

Useful attributes: `inputs`, `outputs`, `defaults`, `requirements`, `calcs`,
`input_docs`, `output_docs`, and a generated `__doc__`.

`plan.filtercall(...)` ignores extra keys not in the plan.

## `plandict`

A `plandict` is an `ldict` of all input and output values.

```python
pd = stats_plan(data=[1.0, 2.0, 3.0])
pd["mean"]                    # computes lazily
pd2 = pd.set("data", [4.0])   # new plandict; only inputs may be set
```

- Each value is a `lazy`; it computes at most once for the life of the
  plandict, and thread-safely.
- Only inputs may be updated. `delete`, `pop`, `popitem`, and `clear` raise
  `TypeError`.
- `pd.get(key)` also wraps lazy failures in `PlanError`.
- `pd.transient()` returns a `tplandict`; assignments to inputs mutate it and
  invalidate downstream values. Convert back with `.persistent()`.
- Equality/hash are based on the plan and inputs, not computed outputs.

## Errors

`il.PlanError` subclasses `pcollections.LazyError`:

- `.key` — the requested key; `.calc` — the failing calc.
- `.__cause__` — the original exception.
- A failed calc is **not** retried; every later request raises a new
  `PlanError` with the same cause.
- Eager (`lazy=False`) failures surface at plandict/planobject construction.

```python
try:
    pd["ratio"]
except il.PlanError as e:
    print(e.key, e.calc, repr(e.__cause__))
```

Do not convert a whole plandict to a dict when you only need one value:
`dict(pd)` forces every value and may raise.

## `planobject`

A `planobject` turns calc methods into lazy attributes.

```python
class TriangleData(il.planobject):
    def __init__(self, a, b, c):
        self.a, self.b, self.c = a, b, c

    @il.calc("a", lazy=False)
    def filter_a(a):
        return (np.asarray(a),)

    @il.calc("base", "height")
    def calc_base_height(a, b, c):
        ...
        return (baselen, height)

    @il.calc("area")
    def calc_area(base, height):
        return (base * height * 0.5,)

tri = TriangleData((0, 0), (1, 0), (0, 1))
tri.area          # lazy attribute
tri.copy(a=(1, 1))  # immutable update
```

Rules:

- `__init__` may assign only plan **inputs**. Assigning an output raises
  `ValueError`.
- Every input must be consumed by a calc, and every input must be set or have
  a default; otherwise initialization fails.
- Calc methods take **no `self`**; the parameters are the dependencies.
- Outputs are read as attributes; the object is immutable after `__init__`.
- Use `.copy(**input_updates)` for a new object, or `.transient()` +
  assignments + `.persistent()`.
- To override an inherited calc, define a method with the **same name**. A
  different name adds a producer and can raise a duplicate-producer error.
  A non-calc method only hides the inherited name; the base calc still runs.
- Do not override `__new__`, `__setattr__`, `__getattr__`, or `__dir__`.
- Equality/hash use the type and inputs only.
- Filters are the idiomatic way to validate/normalize inputs; a filter's
  output name equals its input name.

## Caching and persistence

Three layers:

1. **Lazy memoization** in the plandict: each value computes once.
2. **In-memory LRU** via `@calc(..., lrucache=n)`.
3. **On-disk cache** via `@calc(..., pathcache=True)` and a `cache_path`
   input (usually passed when constructing the plan/object).

`pathcache=True` adds `cache_path` if the function does not already have it.
If `cache_path=None`, no disk caching occurs.

Pickling:

- Default: a `plandict` pickle stores the plan and inputs; outputs are
  recomputed on load.
- `with il.save_ready(): pickle.dumps(pd)` stores computed values too.
- `il.save(path, pd, "pickle", save_ready=True)` does the same through the I/O
  layer.
- Lazy inputs are computed when pickled.

## Pitfalls checklist

- Pure functions only. Caching assumes purity.
- No `self` in calc methods; no `*args`/`**kwargs`.
- Do not mutate a `plandict` or `planobject`; use `set`/`copy`.
- Do not assume a failed calc will retry.
- Do not materialize a plandict to inspect one value.
- Do not define calcs locally if the result will be pickled.
- Do not forget `cache_path` for `pathcache=True`.
- Do not expect a non-calc method to override an inherited calc.
- Do not assign outputs in `planobject.__init__`.
