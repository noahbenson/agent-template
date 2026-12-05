# pcollections reference

`pcollections` is a dependency-free library of persistent (immutable)
collections with structural sharing, plus lazy collections and a memoized
`lazy` thunk. It is the data substrate under `immlib`.

## Type matrix

| Builtin | Persistent | Transient | Lazy persistent | Lazy transient |
|---|---|---|---|---|
| `list` | `plist` | `tlist` | `llist` | `tllist` |
| `set` | `pset` | `tset` | — | — |
| `dict` | `pdict` | `tdict` | `ldict` | `tldict` |

Public exports: `pdict`, `tdict`, `plist`, `tlist`, `pset`, `tset`, `lazy`,
`unlazy`, `holdlazy`, `llist`, `ldict`, `tllist`, `tldict`, `LazyError`,
`lazy_error_unwrap`.

## Persistent collections

Persistent values never mutate. Every "mutator" returns a new collection; the
original is unchanged.

```python
from pcollections import pdict, plist, pset

d = pdict(a=1, b=2)
d2 = d.set("c", 3)         # d is unchanged
d3 = d2.update({"d": 4})
d4 = d3.drop("a")           # no error if absent
# d4.delete("missing")      # KeyError

p = plist([1, 2, 3])
p2 = p.append(4)
p3 = p2.insert(0, 0)
p4 = p3.sort(reverse=True)

s = pset({1, 2}).add(3)
s2 = s.discard(1)
```

Important return conventions:

- `pdict.pop(k)` -> `(value, new_pdict)`
- `plist.pop()` -> `(value, new_plist)`
- `pset.pop()` -> `(element, new_pset)`
- `pdict.popitem()` -> `((key, value), new_pdict)`
- `pdict.setdefault(k, default)` -> the **mapping**, not the value
- `pdict.setall(keys, vals)` takes two parallel iterables; `update` takes a
  mapping or iterable of pairs
- `drop(k)` returns `self` if absent (unless `error=True`); `delete(k)` raises

Constructors may return the argument itself:

```python
plist(p) is p      # True if p is already a plist
pdict(d) is d      # True if d is already a pdict
```

Empty values are class attributes (`plist.empty`, `pdict.empty`,
`pset.empty`); transient empties are factory methods (`tlist.empty()`).

Slicing a `plist` returns a `plist`. `plist == list` is true, but
`plist == tuple` is false.

## `lazy` values

`lazy(fn, *args, **kwargs)` is a memoized thunk, not an iterator:

```python
from pcollections import lazy, unlazy, lazy_error_unwrap

x = lazy(sum, range(10))
x.is_ready()      # False
x()               # 45, computed once
x.is_ready()      # True
unlazy(x)         # 45
```

A `lazy` is thread-safe: it computes at most once even under concurrent
calls. After success it releases the function and arguments. If the function
raises, the exception is remembered; every later call raises a new
`LazyError` whose `__cause__` is the original exception. It is **not**
retried.

`repr`/`str` do not compute. Pickling a `lazy` computes it.

`LazyError` exposes `cause`, `root_cause`, `func`, `func_args`, `func_kwargs`,
`origin`, and `origin_stack`. `lazy_error_unwrap` is both a function and a
context manager that raises the underlying exception instead.

## Lazy collections

`ldict` and `llist` are persistent collections that hold `lazy` values and
realize them on read.

```python
from pcollections import ldict, lazy

ld = ldict(small=1, big=lazy(sum, range(10**6)))
ld["small"]        # 1, big is not computed
ld["big"]          # computed now, once
```

One rule: every read computes the lazy value. Reads include indexing, `get`,
iteration, `values()`, `items()`, `pop`, equality, hashing, and conversion to
another collection. `repr` and `str` do not compute.

Escape hatches:

- `holdlazy(coll)` returns a plain collection holding uncomputed `lazy`
  objects.
- `ld.getlazy(key)` / `ll.getlazy(index)` return the raw `lazy`.
- `is_lazy` tests whether the stored object is `lazy`; `is_ready` tests
  whether it has been computed.
- `held_pdict`/`held_plist` (and transient variants) expose held views.

Converting a lazy collection to a plain one (`pdict(ld)`) computes all values;
`holdlazy(ld)` does not.

## Hashing, equality, and identity

- `pset` hashes like `frozenset`; `plist` hashes as `hash(tuple(self)) + 1`;
  `pdict` hashes as `hash(frozenset(items)) + 2`.
- Transients are unhashable.
- Lookups match by identity or equality. NaN objects are found by identity but
  not by a different NaN.
- `pdict` keys must be hashable; NumPy arrays and `immlib.Quantity` are not
  hashable (use `quantity.tospec()` for a hashable representation).

## Shallow immutability

The container never mutates, but values stored inside it can still be mutable:

```python
arr = np.zeros(3)
p = pdict(x=arr)
p["x"][0] = 1.0        # arr changes; p still "points" at arr
```

Use `immlib.freezearray` / `immlib.frozenarray` for read-only arrays, and
`Quantity.persist()` for quantities.

## Transients

Transients are mutable, single-owner builders with the same interfaces as
builtins:

```python
t = plist.empty().transient()
t.append(1)
t.append(2)
p = t.persistent()
```

Convert with `transient()`/`persistent()`; both are cheap. Do not share a
transient across threads, and do not modify one while iterating it. Misuse
raises `RuntimeError` rather than corrupting data.

## Performance notes

- Most operations are O(log n) with structural sharing.
- `plist.insert`/`delete` in the middle are O(n); so is `tlist` slice
  assignment.
- For many sequential updates, build with a transient, then call
  `.persistent()`.
- Building from a large iterable routes through a transient.
- The C extension is optional. Check `pcollections.using_c_extension`; the
  pure-Python fallback is much slower and emits a `RuntimeWarning` on silent
  fallback.

## Pitfalls checklist

- Assign every persistent update: `p = p.append(x)`, not `p.append(x)`.
- Remember `pop` returns `(value, new_collection)`.
- Do not use `setdefault` expecting the value; it returns the mapping.
- Do not use `tuple`/`list` interchangeably in equality checks.
- Do not assume a lazy collection is eager; `dict(ld)` forces everything.
- Do not assume a failed `lazy` will retry.
- Do not forget that stored arrays/lists remain mutable.
- Do not use a transient from multiple threads.
- Do not rely on `__init__.pyi` for runtime `isinstance` checks; use
  `pcollections.abc` ABCs.
