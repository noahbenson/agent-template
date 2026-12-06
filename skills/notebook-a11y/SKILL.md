---
name: notebook-a11y
description: Use when creating or auditing accessible Jupyter notebooks, WCAG 2.2 AA narratives, alt text, accessible plots, or HTML exports of code-apologia and diary notebooks.
---

# Notebook accessibility

This skill covers the accessibility of notebook narratives produced by
`code-apologia` and `diary`, and of their exported HTML. It is also useful for
any notebook the user asks to make accessible.

Accessibility is part of the document, not a cleanup pass. Keep the rendered
HTML simple so it can be checked statically, and reserve a manual-review list
for content that genuinely needs a browser, a screen reader, or visual
judgment.

## Non-negotiables

- Use simple Markdown and standard Jupyter features: headings, lists, links,
  fenced code, simple tables, and Markdown images.
- One H1 per notebook, used for the title. Do not skip heading levels. Use
  Markdown headings, not bold text.
- Every figure has meaningful alt text and a visible caption. Do not rely on
  an image output from a code cell; save the figure and include it with
  Markdown image syntax.
- Do not encode meaning with color alone. Use labels, line styles, markers,
  patterns, or direct annotation as well.
- Use high-contrast colors and colorblind-safe palettes. Avoid red-yellow-green
  and rainbow/jet scales. Prefer Okabe-Ito for categories and viridis/cividis
  for sequential data.
- Use descriptive link text; avoid “here”, “click here”, and bare URLs.
- Give tables a header row and a caption or explanatory sentence.
- Provide a plain-language alternative or summary for complex equations.
- Avoid flashing, autoplay, and unnecessary animation.
- Export every fully evaluated notebook to a sibling `html/` directory and run
  the static accessibility checks before reporting completion.
- Static checks are not a compliance certificate. Review the generated
  manual-review list and record the result in the apologia/diary index or
  summary.

## Workflow

1. **Write accessibly.** Apply the authoring rules below while writing the
   notebook, not after.
2. **Execute the notebooks.** The HTML export requires evaluated code cells
   unless the user explicitly accepts unevaluated notebooks.
3. **Export HTML.** From the skill directory:

   ```sh
   python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/export_notebooks_html.py" \
     --root /work/apologia/<project>
   ```

   Use `/work/diary/<timestamp>_<slug>` for a diary. The script writes
   `<root>/html/`, mirroring the notebook tree. It strips inline image outputs
   from the exported copies, rewrites local `.ipynb` links to `.html`, and
   copies referenced local assets.
4. **Run the static audit.**

   ```sh
   python3 "$CLAUDE_CONFIG_DIR/skills/notebook-a11y/scripts/check_notebook_a11y.py" \
     --root /work/apologia/<project> \
     --html /work/apologia/<project>/html \
     --strict
   ```

   Fix errors and warnings. Warnings are review prompts; `--strict` makes them
   fail the check.
5. **Review manually.** Work through `reference/wcag.md` and the generated
   manual-review list. Check contrast, colorblind distinguishability, keyboard
   order, zoom/reflow, alt-text quality, and any rendered widgets or complex
   math.
6. **Record the result.** Add an Accessibility section to `00-index.ipynb` or
   `90-summary.ipynb` with the HTML path, checker result, manual-review
   outcome, and any known limitations.
7. **Repeat after changes.** Re-export and re-check whenever a notebook, plot,
   link, or asset changes.

## Authoring rules

### Headings and structure

- Start each notebook with one `#` title.
- Use `##`, `###`, and so on in order; never jump from `##` to `####`.
- Do not use bold text or a code block as a visual heading.
- Keep the numeric notebook order meaningful; it is also the reading order.
- In a diary index, the verbatim original plan is an embedded document. Its
  internal headings are exempt from the index’s one-H1 rule, but the index’s
  own title must be the only H1 outside that section.

### Figures and plots

- Save static figures under `90-demos/figures/` in an apologia or
  `artifacts/plots/` in a diary.
- Embed the saved figure with Markdown:

  ```markdown
  ![Residuals cluster around zero with a few positive outliers](artifacts/plots/residuals.png)
  ```

- The alt text should state the message, comparison, units, and noteworthy
  values. Do not write “image of” or repeat the filename.
- Add a visible caption below the image and explain the interpretation in the
  surrounding prose. Alt text is not a replacement for a caption.
- Use static PNG/SVG for narrative figures. Do not rely on interactive widgets
  or code-cell image outputs for the exported document.
- If a figure is decorative, use `alt=""` and explain why; narrative figures
  are almost never decorative.

### Color and contrast

- Use Okabe-Ito for categorical colors, viridis/cividis for sequential data,
  and a neutral-centered diverging palette such as `RdBu` or `coolwarm` when a
  diverging scale is appropriate.
- Avoid `RdYlGn`, rainbow, and `jet` palettes, and avoid red/green or
  red/yellow/green contrasts.
- Supplement color with marker shape, line style, direct labels, or patterns.
- Keep text and graphical objects high contrast: 4.5:1 for normal text, 3:1
  for large text and non-text graphical objects.
- Check the figure in grayscale or a colorblind simulation when color carries
  meaning.

### Tables, links, and math

- Use Markdown tables with a header row; add a sentence explaining the table
  and its units.
- Use descriptive link text. Link to the destination’s title, not “here”.
- Provide a plain-language summary for complex equations, and keep notation
  definitions near first use.
- Do not put essential information only in an image, color, or hover state.

### Interactive and complex content

Interactive widgets, raw HTML/JavaScript, embedded video/audio, SVG with
internal text, and complex math may not be fully accessible after export. Use
them only when necessary, provide a static equivalent, and list them for manual
review. The static checker reports these as manual items.

## HTML export

The export lives at the root of the apologia or diary:

```text
/work/apologia/<project>/html/
/work/diary/<timestamp>_<slug>/html/
```

- Mirror the notebook tree: `02-utils/02.01-file-io.ipynb` becomes
  `html/02-utils/02.01-file-io.html`.
- Local `.ipynb` links become `.html` links.
- Referenced local image and data/log assets under the narrative root are
  copied under the same relative paths so links continue to resolve. Assets in
  `/cache`, `/store`, `/data`, and `/references` are not copied; keep narrative
  figures under `/work` and record external evidence paths as inline code, not
  Markdown links.
- Inline image outputs are stripped from the exported copy; use saved figures
  with Markdown alt text instead. Source notebooks are not modified.
- `html/` is generated, not source. Do not scan it as notebooks or include it
  in the apologia’s source coverage.
- See `reference/html-export.md` for the full layout and script behavior.

## Manual review

Complete this after the static checks:

- [ ] Every figure has descriptive alt text and a visible caption; alt text
      states the finding, not the pixels.
- [ ] Text, links, table borders, and plot elements have sufficient contrast
      in the rendered theme, including the high-contrast theme if enabled
      (`AGENT_JUPYTER_HIGHCONTRAST=1`).
- [ ] Color is never the only carrier of meaning; the figure works in grayscale
      and with common colorblind simulations.
- [ ] Headings form a single H1 and a logical, unskipped outline.
- [ ] Tables have headers and are understandable without visual layout.
- [ ] Links are descriptive and local targets resolve.
- [ ] The page works at 200% and 400% zoom and at a narrow viewport without
      losing content.
- [ ] Keyboard focus is visible and reaches all interactive content.
- [ ] Screen-reader output for a sample of headings, links, tables, images, and
      math is understandable.
- [ ] Complex math, widgets, raw HTML/JS, or interactive outputs are either
      removed, given a static equivalent, or explicitly documented as a
      limitation.
- [ ] The accessibility result is recorded in the index or summary.

A static checker cannot certify computed contrast, focus order, screen-reader
behavior, link liveness, or whether a palette is scientifically meaningful.
Those require the review above.

## References

- [wcag.md](reference/wcag.md) — WCAG 2.2 AA criteria mapped to notebook
  practice, palettes, alt-text guidance, and the manual checklist.
- [html-export.md](reference/html-export.md) — mirrored `html/` layout, asset
  copying, link rewriting, and export/audit commands.
- [check_notebook_a11y.py](scripts/check_notebook_a11y.py) — static notebook and
  HTML checks.
- [export_notebooks_html.py](scripts/export_notebooks_html.py) — notebook to
  accessible-HTML exporter.
