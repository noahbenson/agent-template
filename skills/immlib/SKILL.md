---
name: immlib
description: Use when writing or reviewing scientific Python with immlib or pcollections — lazy immutable workflows, plan/planobject data interfaces, immlib.math across NumPy/PyTorch/pint units, caching, and gradient-safe optimization.
---

# immlib and pcollections

Use this skill before writing scientific code that uses `immlib` or
`pcollections`. The two libraries are layers, not alternatives:

- **`pcollections`** is the immutable/lazy data substrate: persistent
  `pdict`/`plist`/`pset`, lazy `ldict`/`llist`, and the memoized `lazy` thunk.
- **`immlib`** is the scientific layer on top: `@calc` units assembled into
  `plan` DAGs, `plandict` instances, `planobject` classes whose attributes are
  lazily computed, `Quantity`/units, and the `immlib.math` namespace.

This skill targets **immlib 1.x** (development branch `dev/v1`, currently
`1.0.0rc2`) and **pcollections 1.x** (`1.0.0rc1`). PyPI still serves the old
pimms-based `immlib 0.1.x` / `pcollections 0.4.x`, which have a different API;
check `immlib.__version__` if anything here seems missing.

There is **no `PCollection`, `PMap`, `PList`, or `PArray` type** in these
libraries. If you find yourself writing those names, stop and use the actual
types above.

## pcollections in 60 seconds

```python
from pcollections import pdict, plist, pset, ldict, llist, lazy

d = pdict(a=1, b=2)
d2 = d.set("c", 3)          # d is unchanged
p = plist([1, 2, 3])
p2 = p.append(4)            # p is unchanged
s = pset({1, 2}).add(3)     # pset is unchanged

ld = ldict(x=lazy(sum, range(10)))   # value not computed yet
ld["x"]                              # computed now, once; 45
```

Rules that matter:

- Persistent "mutators" return a **new** object. Assign the result:
  `d = d.set(k, v)`, `p = p.append(x)`, `s = s.add(x)`.
- `pop` returns `(value, new_collection)`, not just the value.
- `drop(k)` is forgiving if absent; `delete(k)` raises.
- `pdict.setall(keys, vals)` takes two parallel iterables; `update` behaves
  like `dict.update`.
- Persistent values are **shallowly** immutable: a NumPy array or list stored
  inside is still mutable. Freeze hot arrays with `immlib.freezearray`.
- Transients (`tdict`, `tlist`, `tset`) are mutable, single-owner builders;
  call `.persistent()` when done. Do not share a transient across threads.
- `repr` of a lazy collection does not compute its values; reading (`[]`,
  `get`, iteration, `values()`, `items()`, `dict(...)`) does.
- A failed `lazy` caches the failure and is not retried. Create a new `lazy`
  to retry.
- `holdlazy(coll)` gives a plain collection of uncomputed `lazy` objects.

## immlib workflows

A `calc` is a pure function plus metadata; a `plan` wires calcs by matching
output names to input names; a `plandict` is a lazy instance of a plan.

```python
import immlib as il
import immlib.math as im

@il.calc("clean", lazy=False)          # eager validation/filter step
def check_data(data):
    data = il.to_array(data)
    if not il.is_array(data, shape=(-1,)):
        raise TypeError("data must be a 1-D numeric vector")
    return (data,)

@il.calc("mean", "var")                # two outputs
def calc_stats(clean):
    return (im.mean(clean), im.var(clean, correction=1))

stats_plan = il.plan(check=check_data, stats=calc_stats)
stats = stats_plan(data=[1.0, 2.0, 3.0])
stats["mean"]                          # computed now, cached
stats["var"]
```

Key rules:

- `@calc` signatures are inspected: every parameter is an input; every named
  output must be a valid identifier. No `*args` or `**kwargs`.
- Use NumPy-style docstrings; `immlib` parses `Parameters`/`Returns` (or
  `Inputs`/`Outputs`) into plan documentation.
- A calc whose output is also an input is a **filter**; it runs before its
  consumers and transforms that value. Use filters for normalization and
  validation.
- Plan inputs are the values no calc produces. `plan(...)(x=..., y=...)`
  requires exactly the plan inputs (defaults fill the rest).
- `plandict` is lazy and persistent. `pd["out"]` computes on demand. Only
  inputs may be updated: `pd = pd.set("x", new_x)`. `delete`/`pop`/`clear`
  are forbidden.
- Do not call `dict(pd)` or `list(pd.values())` when laziness matters; that
  materializes every value and may raise.
- Failures surface as `il.PlanError` (a `pcollections.LazyError`); inspect
  `e.__cause__`, `e.key`, `e.calc`. A failed calc is not retried.

## Lazy scientific data objects

Use `planobject` for an interface whose attributes are computed on demand.
`__init__` sets **inputs only**; calc methods take no `self`; outputs become
lazy attributes.

```python
import immlib as il

class ImageData(il.planobject):
    def __init__(self, path, mask=None):
        self.path = path          # input
        self.mask = mask          # input

    @il.calc("path", lazy=False)              # filter: normalize the input
    def normalize_path(path):
        return (str(il.path(path)),)

    @il.calc("image")                         # lazy output
    def load_image(path):
        return (il.load(il.path(path)),)

    @il.calc("values")                        # lazy output
    def apply_mask(image, mask):
        return (image if mask is None else image[..., mask],)

img = ImageData("s3://bucket/data.nii.gz")
img.values                                    # loads now, once
img2 = img.copy(mask=mask)                    # immutable update
```

Rules:

- Only plan inputs may be assigned in `__init__`; assigning an output raises.
  Every input must be consumed by some calc, and every input must be set or
  have a default.
- Calc methods do **not** take `self`; the signature is the dependency list.
- After construction the object is immutable. Use `.copy(**updates)`, or
  `.transient()` + set inputs + `.persistent()`.
- Override an inherited calc by defining a method with the **same name**. A
  new name creates a second producer and fails plan construction.
- Do not override `__new__`, `__setattr__`, `__getattr__`, or `__dir__`.
- For lazily loaded data, make the path/URL/config an input and put loading
  in a calc (`il.path`, `il.load`, `il.pathdict`). Add `pathcache=True` to a
  calc and pass `cache_path=` when constructing the plan/object to cache
  results on disk.

## immlib.math and units

`import immlib.math as im`. The namespace works on plain NumPy arrays, PyTorch
tensors, and `immlib.Quantity` values:

- Backend is chosen per call: if any argument's magnitude is a tensor, the
  result is PyTorch; otherwise NumPy.
- Every function returns a `Quantity` except booleans, indices/counts, and
  linear-algebra factorizations (`svd`, `pinv`, `matrix_rank`, `lstsq`,
  `einsum`), which require unit-less input and return plain arrays/tensors.
- Units follow mathematical meaning: `sqrt` halves units, `var` squares them,
  `std` preserves them, `exp`/`log`/trig require `units=None`.
- `units=None` means "no units at all", distinct from pint's dimensionless.
- Gradient rule: tensor operations use differentiable torch ops directly.
  Keep `requires_grad` tensors in torch; never route them through
  `il.to_array` or `np.asarray` mid-graph (`to_array` detaches by default).

Backend- and unit-tolerant helper:

```python
import immlib.math as im

def hypot(a, b):
    qa = im.quant(a, "mm")
    qb = im.quant(b, "mm")
    return im.sqrt(qa**2 + qb**2).as_input_type(a, b)

hypot(3.0, 4.0)                              # bare number
hypot(np.array([3.0]), np.array([4.0]))      # ndarray
hypot(torch.tensor([3.0]), torch.tensor([4.0]))  # tensor
hypot(im.quant(3.0, "cm"), 4.0)              # Quantity
```

Gradient-safe optimization:

```python
import torch

p = torch.nn.Parameter(torch.tensor([1.0, 2.0]))
opt = torch.optim.Adam([p], lr=0.1)
target = im.quant(torch.tensor([3.0, 4.0]), "mm")

for _ in range(200):
    q = im.quant(p, "mm")
    loss = im.sum((q - target) ** 2).m       # .m: the tensor magnitude
    opt.zero_grad()
    loss.backward()
    opt.step()
```

Optimize `q.m` or the underlying `torch.nn.Parameter`, never the `Quantity`.

Common gotchas:

- `im.std`/`im.var` default to `correction=1` (sample), not NumPy's `ddof=0`.
- `im.equal` is a whole-array bool; `im.eq` is elementwise.
- `im.transpose(a, d0, d1)` swaps two dimensions; use `im.permute(a, *dims)`
  for a full permutation.
- `im.min`/`im.max` with `dim` return `(values, indices)`; use `im.amin`/
  `im.amax` for values only.
- There is no `im.zeros(shape)`/`im.ones(shape)`; use `*_like` variants or the
  backend directly.
- Quantities are unhashable (use `q.tospec()` for keys/defaults) and are
  mutable; `math` results are transient. Call `.persist()` before sharing.
- Set operations (`unique`, `isin`, etc.) detach tensors; keep them out of
  gradient paths.
- Sparse inputs stay sparse only for sparsity-preserving operations;
  reductions densify and some elementwise functions raise.

## Caching, persistence, errors

- `@calc(..., lrucache=n)`: in-memory LRU cache; `inf` means unbounded.
- `@calc(..., pathcache=True)`: disk cache via `joblib`; the plan gets a
  `cache_path` input (default `None`), so pass `cache_path=<dir>` when
  instantiating. `pathcache=<dir>` fixes the directory.
- Default pickling saves a `plandict`'s plan and inputs only; outputs are
  recomputed on load. Use `with il.save_ready():` or
  `il.save(..., save_ready=True)` to include computed values.
- Calcs pickle by reference to their module-level function; locally defined
  calcs and copies made by `rename_keys`/`with_lrucache`/`with_pathcache`
  cannot be pickled.
- A `PlanError` wraps the original exception. A failed calc is never retried.

## Checklist before returning code

- [ ] No invented `PCollection`/`PArray` names; use `pdict`/`plist`/`pset`/
      `ldict`/`llist`/`lazy`.
- [ ] Every persistent update is assigned to a new name.
- [ ] `planobject.__init__` sets inputs only; calc methods have no `self`.
- [ ] Lazy values are not materialized accidentally (`dict(pd)`, conversion).
- [ ] Units are explicit where they matter; `units=None` is not used as
      "dimensionless".
- [ ] Tensor gradients are not detached by `to_array`/NumPy round-trips.
- [ ] Results that need to be shared are `.persist()`ed, not mutable.

## References

- [pcollections.md](reference/pcollections.md) — persistent/lazy collections,
  exact semantics, and pitfalls.
- [workflows.md](reference/workflows.md) — `calc`, `plan`, `plandict`,
  `planobject`, caching, errors, and serialization.
- [math-units.md](reference/math-units.md) — backend dispatch, unit rules per
  operation, gradient rules, and NumPy/PyTorch differences.
- [recipes.md](reference/recipes.md) — complete lazy data, workflow, units,
  caching, and optimization examples.
