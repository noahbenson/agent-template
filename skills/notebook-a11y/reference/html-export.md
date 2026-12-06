# Accessible HTML export

## Layout

Every fully evaluated apologia or diary gets a generated sibling `html/`
directory:

```text
/work/apologia/<project>/
  html/
/work/diary/<timestamp>_<slug>/
  html/
```

The notebook tree is mirrored:

```text
00-index.ipynb                    -> html/00-index.html
02-utils/02.01-file-io.ipynb      -> html/02-utils/02.01-file-io.html
90-demos/90.01-example.ipynb      -> html/90-demos/90.01-example.html
```

`html/` is generated, not source. Do not scan it as notebooks or include it in
the apologia source coverage. Do not put it inside a project repository.

## Export command

```sh
python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/export_notebooks_html.py" \
  --root /work/apologia/<project>
```

For a diary, use `/work/diary/<timestamp>_<slug>`. The script:

- discovers `.ipynb` files under the root, excluding `html/` and
  `.ipynb_checkpoints`;
- requires executed code cells unless `--allow-unevaluated` is given;
- strips `image/png`, `image/jpeg`, `image/svg+xml`, and `image/gif` outputs
  from an in-memory copy (nbconvert emits those without alt text);
- writes a mirrored `.html` tree;
- rewrites local `.ipynb` links to `.html`;
- copies referenced local images, logs, data, and other assets under the same
  relative paths so links and Markdown images resolve; assets under
  `/cache`, `/store`, `/data`, and `/references` are not copied and should be
  recorded as inline code rather than Markdown links;
- adds `scope="col"` to table headers that lack it;
- fails if an exported image has no meaningful alt text.

The source notebooks are never modified.

## Figure convention

Save the figure and embed it with Markdown:

```python
fig.savefig(PLOTS / "residuals.png", dpi=150, bbox_inches="tight")
plt.close(fig)
```

```markdown
![Residuals cluster around zero with three positive outliers](artifacts/plots/residuals.png)

**Figure 1.** Residuals from the baseline model. The dashed line marks zero.
```

The alt text carries the message; the caption gives the visible description and
interpretation. The export strips inline code-cell image outputs, so the
Markdown image is the accessible version in the HTML.

For an apologia, save demo figures under `90-demos/figures/`; for a diary, use
`artifacts/plots/`. Keep paths relative to the notebook so both the notebook and
the mirrored HTML resolve them. Narrative figures must live under
`/work/apologia/<project>/` or `/work/diary/<timestamp>_<slug>/`; a
`/cache`, `/store`, `/data`, or `/references` image is not copied into the
exported HTML.

## Audit command

```sh
python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/check_notebook_a11y.py" \
  --root /work/apologia/<project> \
  --html /work/apologia/<project>/html \
  --strict
```

Notebook checks include:

- valid notebook JSON and evaluated code cells;
- one H1, an unskipped heading outline, and real heading markup;
- Markdown image alt text (empty or generic alt fails);
- tables with a header row;
- descriptive link text and resolvable local notebook links;
- image outputs without a nearby Markdown image with alt;
- warnings for color-only phrasing, complex math, raw HTML/JS, and interactive
  output.

HTML checks include:

- `<html lang>`, non-empty `<title>`, one H1, and heading order;
- meaningful alt text on every content image;
- accessible names for links and existing local targets;
- table headers and duplicate IDs;
- errors for images under `/cache`, `/store`, `/data`, or `/references`, which
  are not copied into the export, and warnings for links to those paths;
- manual-review items for iframes, media, inline SVG, and inline color styles.

The checker is static. It cannot certify computed contrast, focus order,
screen-reader behavior, link liveness, or whether alt text is scientifically
meaningful. Complete the manual checklist in `wcag.md` and record the result in
`00-index.ipynb` or `90-summary.ipynb`.

## Recommended HTML checklist

- [ ] `html/` mirrors every evaluated notebook.
- [ ] Local `.ipynb` links point to `.html`.
- [ ] Every figure is a saved Markdown image with meaningful alt text and a
      visible caption.
- [ ] Inline image outputs do not appear in the exported HTML.
- [ ] One H1 and no skipped heading levels.
- [ ] Tables have headers and captions.
- [ ] Links are descriptive and local targets resolve.
- [ ] No essential meaning is carried only by color.
- [ ] Contrast and colorblind behavior have been reviewed.
- [ ] Complex widgets, media, raw HTML/JS, or math are listed as manual-review
      items and documented as limitations or replaced.
- [ ] The audit result and any limitations are recorded in the index/summary.

## Limitations

- Full conformance requires a browser and human judgment; the static checker is
  a gate, not a certificate.
- Jupyter’s HTML exporter may load MathJax or other CDN assets. This is not an
  accessibility failure, but it means the page is not fully self-contained.
- Interactive notebook content may not survive as accessible static HTML; prefer
  saved figures and static text.
- Very large copied assets are skipped with a warning. Keep figures small and
  linked data within the apologia/diary root.
