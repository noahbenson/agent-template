# immlib.math and units reference

`immlib.math` is a common namespace over plain numbers, NumPy arrays, PyTorch
tensors, and `immlib.Quantity`.

```python
import immlib as il
import immlib.math as im
```

## Quantities

`il.Quantity` subclasses `pint.Quantity` with one important addition:
`units=None` means **no units at all**, distinct from pint's dimensionless.

```python
q = il.quant(3.0, "mm")       # quantity with units
u = il.quant(3.0)             # units=None
d = il.quant(3.0, "dimensionless")  # a real pint dimensionless quantity
q.m, q.magnitude              # the underlying magnitude
q.units, q.u                  # the units (may be None)
q.backend                     # "numpy" or "torch"
```

- `il.quant(x, unit=...)` creates an `immlib.Quantity`.
- `il.mag(q)` returns the magnitude; `il.promote(*args)` aligns backends.
- `@il.quantwrap` converts arguments to quantities and returns a bare magnitude
  when no argument was a quantity.
- Quantities are **unhashable**; use `q.tospec()` for a hashable spec.
- Quantities are mutable (pint-style). `q.persist()` freezes which magnitude
  and units the quantity refers to, not the contents of a mutable array.
- A plain `pint.UnitRegistry` cannot represent `units=None`; use
  `il.UnitRegistry` / `il.units`.

## Backend dispatch

- If any argument's magnitude is a PyTorch tensor, the operation uses torch
  and returns a torch-backed result.
- Otherwise it uses NumPy.
- Mixed inputs generally promote NumPy values to the tensor's backend/device.
- Results follow the backend of the inputs; `@il.tensor_args(keep_arrays=True)`
  converts results back to NumPy when no input was a tensor.
- `@il.numapi` registers separate `.array` and `.tensor` implementations.
- `@il.array_args`, `@il.tensor_args`, `@il.numeric_args` convert arguments.

## Unit rules

`immlib.math` computes units from each function's mathematical meaning.

| Operation | Unit behavior |
|---|---|
| `add`, `subtract` | inputs converted to a common unit; result keeps it |
| `multiply`, `divide` | units multiply/divide |
| `pow` | units raised to the exponent |
| `sqrt` | units ** 1/2 |
| `sum`, `mean`, `min`, `max`, `cumsum` | preserve units |
| `var` | units squared |
| `std` | same units as input |
| `prod` | units raised to the number of multiplied elements |
| `exp`, `log`, `log10`, `sin`, `cos`, `tan` | require `units=None`; otherwise `TypeError` |
| `arcsin`, `arccos`, `arctan` | require `units=None`; return unit-less |
| `arctan2` | aligns inputs; returns unit-less |
| `floor`, `ceil`, `round` | preserve units |
| `norm`, `diag`, `diagonal`, `tril`, `triu`, `trace` | preserve units |
| `matmul`, `dot`, `outer`, `inner`, `cross`, `tensordot` | product of units |
| `svd`, `pinv`, `matrix_rank`, `lstsq`, `einsum` | require unit-less; return plain arrays/tensors |
| `*_like` | keep the example's units; fills are converted |

Unit-less values act as bare/dimensionless values in arithmetic. A
dimensional quantity combined with a bare value in `maximum`, `where`, `pad`,
or `allclose` raises `pint.DimensionalityError`; `eq` instead returns all
false for incompatible units.

## Gradients

Rule: never choose an implementation that breaks PyTorch gradient tracking.
Every tensor magnitude is computed with differentiable torch operations
directly; no NumPy round-trips.

```python
p = torch.nn.Parameter(torch.tensor([1.0, 2.0]))
target = im.quant(torch.tensor([3.0, 4.0]), "mm")

for _ in range(200):
    q = im.quant(p, "mm")
    loss = im.sum((q - target) ** 2).m
    loss.backward()
```

- Optimize `q.m` or the underlying `torch.nn.Parameter`, never the
  `Quantity` itself (it is not a Parameter/Tensor subclass).
- Do not call `il.to_array(q)` or `np.asarray(q.m)` in a differentiable
  pipeline: `to_array` defaults to `detach=True`. If you need an error instead
  of a silent detach, use `to_array(..., detach=False)`.
- Set operations (`unique`, `union1d`, `intersect1d`, `setdiff1d`,
  `setxor1d`, `isin`) select values and detach tensors; keep them out of
  gradient paths.
- `q.persist()` does not stop in-place optimizer updates to `q.m`; it is about
  sharing, not training.

## NumPy / PyTorch semantics

`immlib.math` follows PyTorch's names and semantics by default and translates
NumPy behavior to match. NumPy's `axis`/`keepdims` are accepted as aliases for
`dim`/`keepdim`.

Differences to remember:

- `std`/`var` default to `correction=1` (sample), unlike NumPy's `ddof=0`.
- `equal` is a whole-array boolean (`torch.equal`); `eq` is elementwise.
- `transpose(a, d0, d1)` swaps two dimensions; `permute(a, *dims)` is the
  full permutation.
- `min`/`max` with `dim` return `(values, indices)`; `amin`/`amax` return
  values only.
- `median` picks the lower middle value for even counts and returns
  `(values, indices)` with `dim`.
- `sort` returns `(values, indices)`; `argsort` returns indices.
- `squeeze(a, dim)` leaves a non-size-1 dimension alone instead of raising.
- `nonzero` returns an `(n, ndim)` index array by default; `as_tuple=True`
  gives NumPy's per-axis tuple.
- `chunk(a, n)` means a maximum number of pieces; `split(a, size)` means a
  piece size.
- `pad` uses torch conventions: flat `(before, after)` pairs from the last
  dimension; modes are `constant`, `reflect`, `replicate`, `circular` (not
  NumPy's `edge`/`wrap`).
- `dot` is 1-D inner product; use `matmul` for matrix products/broadcasting.
- `allclose`/`isclose` convert `b` into `a`'s units and raise on incompatible
  dimensional vs unit-less comparisons.
- There is no `zeros(shape)`/`ones(shape)`/`eye`/`arange`/`linspace`; use
  `zeros_like`/`ones_like`/`full_like`/`empty_like` or the backend directly.
- `empty_like` contents are undefined; random allocators are seeded separately
  per backend.

## Sparse

Sparse magnitudes stay sparse for sparsity-preserving operations. Reductions
densify their result. Operations whose result would be dense raise `TypeError`
(for example `exp`, `log`, `cos`, `where`); convert with `il.to_dense` first.

## Function families

- Element creation: `zeros_like`, `ones_like`, `full_like`, `empty_like`,
  `rand_like`, `randn_like`, `randint_like`.
- Elementwise: `abs`, `add`, `subtract`, `multiply`, `divide`, `pow`,
  `negative`, `positive`.
- Comparisons: `eq`, `equal`, `not_equal`, `less`, `less_equal`, `greater`,
  `greater_equal`, `maximum`, `minimum`, `where`.
- Elementary: `sqrt`, `exp`, `log`, `log10`, `sin`, `cos`, `tan`, `arcsin`,
  `arccos`, `arctan`, `arctan2`, `floor`, `ceil`, `round`.
- Reductions: `sum`, `prod`, `mean`, `min`, `max`, `amin`, `amax`, `any`,
  `all`, `std`, `var`, `cumsum`, `cumprod`, `ptp`, `average`.
- Shape: `reshape`, `transpose`, `swapaxes`, `permute`, `squeeze`,
  `unsqueeze`, `ravel`, `flatten`, `stack`, `cat`, `concatenate`, `movedim`,
  `atleast_1d/2d/3d`, `broadcast_to`, `expand`, `diff`, `flipud`, `fliplr`.
- Ordering: `sort`, `argsort`, `median`, `quantile`, `percentile`, `argmin`,
  `argmax`, `searchsorted`.
- Sets: `unique`, `union1d`, `intersect1d`, `setdiff1d`, `setxor1d`, `isin`.
- Indexing: `gather`, `index_select`, `take`, `masked_select`, `flip`, `roll`,
  `repeat_interleave`, `tile`.
- Bounds/splitting: `nonzero`, `isnan`, `isinf`, `isfinite`, `clamp`/`clip`,
  `pad`, `split`, `chunk`, `count_nonzero`, `allclose`, `isclose`.
- Linear algebra: `matmul`, `dot`, `svd`, `pinv`, `matrix_rank`, `einsum`,
  `lstsq`, `norm`, `diag`, `diagonal`, `tril`, `triu`, `trace`, `outer`,
  `inner`, `cross`, `tensordot`.

## Pitfalls checklist

- Do not treat `units=None` as dimensionless.
- Do not hash a `Quantity`; use `tospec()`.
- Do not pass a dimensional quantity to `exp`/`log`/trig.
- Do not use `im.equal` as an elementwise mask.
- Do not use `im.transpose` for a full permutation.
- Do not use NumPy `std`/`var` defaults; set `correction=0` for population.
- Do not route gradients through `to_array`/NumPy.
- Do not optimize a `Quantity` instead of its magnitude/Parameter.
- Do not expect math results to be persistent; `.persist()` them.
- Do not use `torch.min`/`torch.max` on Quantities; use `im.min`/`im.max`.
