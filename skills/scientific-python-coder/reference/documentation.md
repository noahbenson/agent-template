# Scientific documentation, comments, and citations

Documentation is part of the scientific interface. A reader should be able to
understand what a function does, what its inputs mean, what it returns, and why
the result is trustworthy without reconstructing the whole repository.

## Comments describe the current code

A comment should explain something a competent reader cannot infer immediately:

- the purpose of a non-obvious step;
- an invariant or precondition;
- a unit, shape, sign, or coordinate convention;
- a numerical-stability choice;
- a domain concept needed to understand the calculation;
- why an apparently odd implementation is correct.

Comments must not narrate development history. Treat phrases such as "changed
from", "used to", "previously", "fix for", "as discussed", "temporary", or "this
was added because" as warnings. Git history, commit messages, pull requests,
changelogs, diaries, and apologia are the appropriate places for history.

If an existing source comment contains history, remove it when it is safe to do
so, or report it to the user. If the project has a changelog, move the useful
historical information there rather than deleting it silently.

## Docstrings

Every non-trivial function and class needs a useful docstring, including private
helpers. Public APIs use NumPy style:

```python
def residual(values, model, sigma):
    """Return normalized residuals for observations and a model.

    Parameters
    ----------
    values : array_like, shape (n,)
        Observed values in the data's physical units.
    model : array_like, shape (n,)
        Model predictions in the same units as ``values``.
    sigma : array_like, shape (n,)
        Standard uncertainties in the same units as ``values``.

    Returns
    -------
    ndarray, shape (n,)
        Residuals ``(values - model) / sigma``. The result is dimensionless.

    Raises
    ------
    ValueError
        If shapes differ or any uncertainty is non-positive.

    Notes
    -----
    The normalization assumes independent Gaussian uncertainties. Correlated
    uncertainties require a covariance-weighted residual instead.

    See Also
    --------
    chi_squared : Squared norm of normalized residuals.
    """
```

Add a `References` section only when you have verified a source that supports
the specific method or parameter used.

Adapt the sections to the object. Omit empty sections rather than filling them
with boilerplate. Include `Yields` for generators, `Warns` for meaningful
warnings, `Attributes` for public class data, and `Examples` when a runnable
example clarifies the interface. Attributes and methods that expose important
behavior should be documented in the class docstring or in their own docstrings.

A private helper may use a shorter prose docstring, but it still needs to say
what it does, what its inputs/outputs mean, and any unit/shape/assumption that
is not obvious. "Helper function" is not a useful docstring.

Docstrings should be understandable with little surrounding context. Define
domain terms and concepts borrowed from other modules the first time they appear
in the file, and point to the module/function where they are defined. Do not
assume the reader has read the whole library.

## Type hints and data contracts

Add type hints to public APIs and to non-trivial internal boundaries. Type hints
do not replace runtime checks for units, shapes, dtypes, finite values, or
domain constraints. State those explicitly in the docstring and validate them
where the cost is reasonable.

When a return is lazy, say so. When a function returns a view rather than a
copy, say so. When it mutates an argument, say so. When it preserves gradients
or changes backend, say so.

## Citations and provenance

Citations support scientific claims. They are not decoration.

- Cite primary sources, peer-reviewed methods, standards, or versioned official
  documentation rather than random tutorials.
- Verify that the DOI, URL, paper, or documentation exists.
- Verify that the cited source actually supports the specific claim, parameter,
  equation, or algorithm it accompanies.
- Record the version of software documentation used when behavior is
  version-dependent.
- Do not invent a citation, DOI, equation number, or result.
- Flag any citation you cannot verify. Do not present it as verified while
  committing it.

Data provenance belongs near the data or in the analysis record: source,
collection conditions, transformations, units, missing-value conventions, and
known limitations.

## Pre-commit documentation audit

Before committing, inspect **every edited code file**, not just the diff. For
each file:

1. Read the comments and docstrings as a new maintainer would.
2. Remove or report development history and task narration.
3. Check that jargon and concepts from other files are defined at first use.
4. Check that each non-trivial function/class has a useful docstring.
5. Check signatures, units, shapes, dtypes, return behavior, and examples
   against the implementation.
6. Check that citations exist and support their claims; flag unverifiable ones.
7. Check that the comments explain the current code rather than restating it.
8. Fix the issues, or report blockers to the user before committing.

A history comment, a misleading docstring, or an unverifiable citation is a
blocker unless the user explicitly accepts it. Do not bury a documentation
problem in a commit and call it done.

## Review questions

- Could a reader understand this object without reading the rest of the file?
- Are units, shapes, dtypes, signs, and return behavior stated?
- Does the docstring explain purpose and assumptions, not implementation
  history?
- Is every borrowed concept defined or linked at first use?
- Are examples runnable, or clearly marked illustrative?
- Is every citation real, relevant, and appropriate to the claim?
