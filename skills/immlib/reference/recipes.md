# immlib recipes

Complete, idiomatic patterns. Adapt names and data types to the project; keep
calc functions pure and module-level if results will be pickled.

## 1. A lazily loaded scientific data object

```python
import immlib as il
import immlib.math as im


class VolumeData(il.planobject):
    """A lazily loaded volume with an optional mask and summary statistics."""

    def __init__(self, path, mask=None, cache_path=None):
        # Only plan inputs may be assigned here.
        self.path = path
        self.mask = mask
        self.cache_path = cache_path

    @il.calc("path", lazy=False)
    def normalize_path(path):
        # Filter: validate/normalize the input before consumers see it.
        p = il.path(path)
        if not il.is_path(p):
            raise TypeError(f"not a supported path: {path!r}")
        return (str(p),)

    @il.calc("volume", pathcache=True)
    def load_volume(path, cache_path=None):
        # pathcache=True uses cache_path when it is not None.
        return (il.load(il.path(path)),)

    @il.calc("values")
    def apply_mask(volume, mask):
        return (volume if mask is None else volume[..., mask],)

    @il.calc("mean", "std")
    def summarize(values):
        return (im.mean(values), im.std(values, correction=1))
```

Usage:

```python
vol = VolumeData("s3://bucket/sub-01.nii.gz", cache_path="/cache")
vol.values          # loads now, once
vol.mean            # computed from values
vol2 = vol.copy(mask=mask_array)   # immutable update
```

Key points:

- `path`, `mask`, and `cache_path` are inputs; every one is consumed.
- `normalize_path` is a filter (output name == input name) and is eager, so a
  bad path fails at construction.
- `load_volume` is lazy: the file is not read until `volume`/`values` is
  requested.
- `apply_mask` and `summarize` are lazy outputs.

## 2. A workflow with validation and moments

```python
import immlib as il
import immlib.math as im


@il.calc("clean", lazy=False)
def validate(data):
    data = il.to_array(data)
    if not il.is_array(data, shape=(-1,)):
        raise TypeError("data must be a 1-D numeric vector")
    return (data,)


@il.calc("mean", "var", "std")
def moments(clean):
    mean = im.mean(clean)
    var = im.var(clean, correction=1)
    return (mean, var, im.sqrt(var))


stats_plan = il.plan(validate=validate, moments=moments)
stats = stats_plan(data=[1.0, 2.0, 3.0])

stats["mean"]
stats["std"]

# Persistent update: only inputs may be set; a new plandict is returned.
stats2 = stats.set("data", [2.0, 4.0, 6.0])
```

Do not do `dict(stats)` unless you really want every output. Handle lazy
failures explicitly:

```python
try:
    stats["std"]
except il.PlanError as exc:
    print(exc.key, exc.calc, repr(exc.__cause__))
```

## 3. A units- and backend-tolerant function

```python
import numpy as np
import torch
import immlib.math as im


def rms(a, b, unit="mm"):
    """Root-mean-square of two arrays with consistent units."""
    qa = im.quant(a, unit)
    qb = im.quant(b, unit)
    return im.sqrt(im.mean(qa**2 + qb**2)).as_input_type(a, b)


rms(1.0, 2.0)                                  # bare float
rms(np.array([1.0, 2.0]), np.array([2.0, 3.0]))  # ndarray
rms(torch.tensor([1.0, 2.0]), torch.tensor([2.0, 3.0]))  # tensor
rms(im.quant(1.0, "cm"), 2.0)                  # Quantity
```

`as_input_type(a, b)` returns a bare value when neither input was a quantity,
so helpers compose with plain NumPy/PyTorch code.

Alternative with `quantwrap`:

```python
@il.quantwrap
def midpoint(a, b):
    return (a + b) / 2

midpoint(im.quant(1.0, "mm"), im.quant(3.0, "mm"))  # Quantity
midpoint(1.0, 3.0)                                   # bare float
```

## 4. Gradient-safe optimization

```python
import torch
import immlib.math as im

parameter = torch.nn.Parameter(torch.zeros(2))
opt = torch.optim.Adam([parameter], lr=0.1)
target = im.quant(torch.tensor([3.0, 4.0]), "mm")

for _ in range(200):
    prediction = im.quant(parameter, "mm")
    loss = im.sum((prediction - target) ** 2).m  # .m is a tensor
    opt.zero_grad()
    loss.backward()
    opt.step()

print(parameter.detach())
```

Do not do any of these in the loop:

```python
loss = im.to_array(loss)          # detaches by default
loss = np.asarray(loss.m)         # leaves torch
opt = torch.optim.Adam([loss])    # loss is not the parameter
```

If you need to check a value without breaking the graph, use
`tensor.detach()` on a copy and keep the live tensor for backward.

## 5. Caching

```python
@il.calc("result", lrucache=64)
def cheap_enough(x):
    ...


@il.calc("result2", pathcache=True)
def expensive(x, cache_path=None):
    ...


plan = il.plan(step=expensive)
pd = plan(x=..., cache_path="/cache")
```

`pathcache=True` adds `cache_path` as a plan input if the function does not
already declare it. Passing `cache_path=None` disables disk caching. Use
`/cache` (optionally `/cache/<project>`) for this scratch cache; it is transient
and may be cleared.

## 6. Saving and restoring computed values

```python
import pickle
import immlib as il

stats = stats_plan(data=[1.0, 2.0, 3.0])
stats["mean"]

with il.save_ready():
    saved = pickle.dumps(stats)

restored = pickle.loads(saved)
restored["mean"]      # restored, not recomputed
```

Calcs must be module-level for this to work. A plain `pickle.dumps(stats)`
stores only the plan and inputs, so outputs are recomputed.

## 7. Testing workflows and data objects

```python
def test_mean():
    pd = stats_plan(data=[1.0, 2.0, 3.0])
    assert abs(pd["mean"].m - 2.0) < 1e-12


def test_bad_input():
    pd = stats_plan(data=["not", "numbers"])
    # validate is eager, so the failure surfaces at construction:
    # immlib.plan(...)(...) raises PlanError here.
```

Test the claim, not just the code path: compare against a closed-form result,
check units, check gradient flow, and check that lazy values are not computed
until requested.

## Checklist

- Inputs are paths/configs; expensive loading and computation are calcs.
- Filters validate/normalize inputs eagerly.
- No `self` in calc methods; no mutation of planobjects/plandicts.
- Expensive calcs use `lrucache` or `pathcache` deliberately.
- Tensor work stays in torch and is optimized through `.m`/Parameters.
- Results are `.persist()`ed only when they need to be shared immutably.
