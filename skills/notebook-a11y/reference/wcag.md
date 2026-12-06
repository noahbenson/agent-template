# WCAG 2.2 AA for notebook narratives

This is a practical mapping of the WCAG 2.2 Level AA criteria most likely to
affect a scientific notebook narrative. It is not a substitute for the official
specification: <https://www.w3.org/TR/WCAG22/>.

## Criteria and notebook practice

| Criterion | Notebook practice |
|---|---|
| 1.1.1 Non-text Content | Every figure has meaningful alt text and a visible caption. Decorative images use `alt=""` with `role="presentation"` or a documented reason. Equations and diagrams have a text equivalent. |
| 1.3.1 Info and Relationships | Use real headings, lists, and table headers. Do not fake structure with font size, bold text, or line breaks. |
| 1.3.2 Meaningful Sequence | The numeric notebook order and heading order are the reading order; do not rely on visual placement alone. |
| 1.4.1 Use of Color | Never use color as the only way to distinguish categories, states, or results. Add labels, line styles, markers, or annotations. |
| 1.4.3 Contrast (Minimum) | Normal text has at least 4.5:1 contrast; large text at least 3:1. Check the theme actually used to read the notebook. |
| 1.4.11 Non-text Contrast | Lines, markers, focus indicators, and meaningful graphical objects have at least 3:1 contrast against adjacent colors. |
| 2.4.2 Page Titled | The exported HTML has a non-empty `<title>`; the notebook has one H1. |
| 2.4.4 Link Purpose (In Context) | Link text describes the destination or purpose; avoid “here” and bare URLs. |
| 2.4.6 Headings and Labels | Headings and table captions describe their content; heading levels are not skipped. |
| 2.4.7 Focus Visible | If interactive content remains in the export, keyboard focus is visible. |
| 2.5.8 Target Size (Minimum) | Interactive controls are large enough when interactive content is retained. |
| 3.1.1 Language of Page | The exported HTML has `lang="en"` (or the document’s language). |
| 3.1.2 Language of Parts | Mark foreign-language passages with `lang` when practical. |
| 3.2.3 Consistent Navigation | Repeated navigation links appear in a consistent order. |
| 3.3.2 Labels or Instructions | Any retained form controls have visible labels. |
| 4.1.2 Name, Role, Value | Retained custom widgets expose accessible names and roles; prefer static output. |
| 2.2.2 Pause, Stop, Hide | No autoplay, flashing, or auto-updating content that cannot be paused. |
| 2.3.1 Three Flashes or Below | No content flashes more than three times per second. |

## Headings

- Exactly one H1 per notebook: the document title.
- Use H2 for major sections, H3 for subsections, and so on.
- Do not skip levels: an H2 may be followed by H3, not H4.
- Do not use bold text or a code block as a visual heading.
- In a diary index, the verbatim original plan is an embedded document. Its
  internal headings are exempt from the index’s one-H1 rule; the index’s own
  title remains the only H1 outside that section.

## Alt text

Write the conclusion or comparison the reader should take away, not a
description of pixels.

Good:

- “Residuals cluster around zero, with three positive outliers above +2.”
- “Accuracy rises from 0.62 to 0.81 between the 10k and 100k training sizes.”
- “The two groups overlap heavily; the median difference is small.”

Avoid:

- “Plot of residuals.”
- “Figure 1.”
- “residuals.png.”
- “Image showing a chart.”

For multi-panel figures, describe each panel and the comparison. For a
decorative rule or logo, use `alt=""` and mark it decorative. Alt text does not
replace a visible caption or the prose interpretation.

## Color and palettes

- **Categorical:** Okabe-Ito:
  `#E69F00`, `#56B4E9`, `#009E73`, `#F0E442`, `#0072B2`, `#D55E00`,
  `#CC79A7`, `#000000`.
- **Sequential:** `viridis`, `cividis`, or `Blues`.
- **Diverging:** a neutral-centered palette such as `RdBu` or `coolwarm`.
- **Avoid:** `RdYlGn`, rainbow, `jet`, and red/green or red/yellow/green
  comparisons.
- **Always add a second channel:** marker shape, line style, direct labels, or
  annotation. Do not rely on the legend color alone.
- Use high contrast for axes, ticks, text, and lines. Avoid light gray text on
  white or thin pale lines.
- Check the figure in grayscale and with a colorblind simulation when color
  carries meaning.

## Tables and links

- Use a Markdown table with a header row; add a sentence explaining the table.
- Keep cell content short; put units in the header or caption.
- Use descriptive link text. A reader hearing only the link list should know
  where each link goes.
- Avoid links whose text is only a number or punctuation.

## Math and diagrams

- Define notation at first use.
- Provide a plain-language summary of the result or mechanism for complex
  equations.
- Prefer a text explanation plus a small equation over a dense derivation with
  no prose.
- Diagrams need a text equivalent or a detailed caption; do not put essential
  information only in a graphic.

## Manual review checklist

- [ ] One H1 and an unskipped heading outline.
- [ ] Every figure has meaningful alt text and a visible caption.
- [ ] Color is not the sole carrier of meaning.
- [ ] Text and graphical contrast are sufficient in the reading theme.
- [ ] The narrative works in grayscale and a colorblind simulation.
- [ ] Links are descriptive and resolve.
- [ ] Tables have headers and captions.
- [ ] Complex math has a plain-language alternative.
- [ ] No flashing, autoplay, or unpausable animation.
- [ ] The page works at 200% and 400% zoom and a narrow viewport.
- [ ] Keyboard focus is visible and reaches all retained interactive content.
- [ ] A screen reader can understand a sample of headings, links, tables,
      images, and math.
- [ ] Complex widgets/raw HTML/JS are documented as limitations or replaced
      with a static equivalent.
