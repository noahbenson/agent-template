#!/usr/bin/env python3
# AI ASSISTANCE NOTICE
# This file was written using an LLM and has not yet been carefully reviewed by a human.
"""Check notebook sources or exported HTML for common WCAG 2.2 AA issues.

The checker is read-only. It cannot prove semantic alt-text quality, computed
contrast, keyboard behavior, or screen-reader output; those remain manual
review items.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from html import unescape
from pathlib import Path

from bs4 import BeautifulSoup

HEADING_RE = re.compile(r"^(#{1,6})[ \t]+(.+?)[ \t]*$")
IMAGE_MD_RE = re.compile(r"!\[([^\]]*)\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
LINK_MD_RE = re.compile(r"(?<!!)\[([^\]]*)\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
RAW_IMG_RE = re.compile(r"<img\b[^>]*>", re.IGNORECASE)
RAW_ALT_RE = re.compile(r"\balt\s*=\s*(['\"])(.*?)\1", re.IGNORECASE)
FENCE_RE = re.compile(r"^[ \t]*(`{3,}|~{3,})")
GENERIC_ALT = {
    "",
    "image",
    "image of",
    "plot",
    "figure",
    "chart",
    "graph",
    "screenshot",
    "picture",
}
GENERIC_LINK_TEXT = {"", "here", "click here", "link", "this", "this link"}
COLOR_ONLY_RE = re.compile(
    r"\b(red|green|yellow|blue|orange|purple)\b[^.\n]{0,50}"
    r"\b(line|bar|region|area|point|marker|indicates|shows|marks|represents)\b",
    re.IGNORECASE,
)
MATH_RE = re.compile(r"\$\$|\\\(|\\\[|\\begin\{")
RAW_COMPLEX_RE = re.compile(
    r"<(script|iframe|video|audio|object|canvas|svg)\b", re.IGNORECASE
)
IMAGE_MIMES = ("image/png", "image/jpeg", "image/svg+xml", "image/gif")
EXTERNAL_ROOTS = (Path("/cache"), Path("/store"), Path("/data"), Path("/references"))


def is_external_storage(value: str) -> bool:
    raw = unescape(value.split("#", 1)[0].split("?", 1)[0])
    if not raw.startswith("/"):
        return False
    path = Path(raw)
    return any(path == root or root in path.parents for root in EXTERNAL_ROOTS)


@dataclass
class Report:
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    manual: list[str] = field(default_factory=list)

    def error(self, message: str) -> None:
        self.errors.append(message)

    def warn(self, message: str) -> None:
        self.warnings.append(message)

    def review(self, message: str) -> None:
        self.manual.append(message)


def notebook_files(root: Path) -> list[Path]:
    return sorted(
        p
        for p in root.rglob("*.ipynb")
        if ".ipynb_checkpoints" not in p.parts and "html" not in p.parts
    )


def html_files(root: Path) -> list[Path]:
    return sorted(p for p in root.rglob("*.html") if p.is_file())


def as_str(value: object) -> str:
    return value if isinstance(value, str) else ""


def cell_text(cell: dict) -> str:
    source = cell.get("source", "")
    if isinstance(source, str):
        return source
    if isinstance(source, list):
        return "".join(str(part) for part in source)
    return str(source)


def markdown_lines(text: str) -> list[str]:
    lines: list[str] = []
    fence: str | None = None
    for line in text.splitlines():
        match = FENCE_RE.match(line)
        if match:
            marker = match.group(1)
            if fence is None:
                fence = marker
            elif marker[0] == fence[0] and len(marker) >= len(fence):
                fence = None
            continue
        if fence is None:
            lines.append(line)
    return lines


def has_nearby_image(cells: list[dict], index: int) -> bool:
    for cell in cells[index + 1 : index + 3]:
        if cell.get("cell_type") != "markdown":
            continue
        text = cell_text(cell)
        for alt, _src in IMAGE_MD_RE.findall(text):
            if alt.strip().lower() not in GENERIC_ALT:
                return True
        for tag in RAW_IMG_RE.findall(text):
            match = RAW_ALT_RE.search(tag)
            if match and match.group(2).strip().lower() not in GENERIC_ALT:
                return True
    return False


def check_table_header(lines: list[str], path: str, report: Report) -> None:
    for i in range(len(lines) - 1):
        line = lines[i]
        if line.count("|") < 2:
            continue
        following = lines[i + 1].strip()
        if not re.match(r"^\|?\s*:?-{3,}", following):
            continue
        if not re.search(r"\|\s*\S", following):
            continue
        break
    else:
        return
    # A table was found; require a header-like first row.
    for i in range(len(lines) - 1):
        if lines[i].count("|") >= 2 and re.match(
            r"^\|?\s*:?-{3,}", lines[i + 1].strip()
        ):
            header = lines[i].strip().strip("|")
            if not header.replace("-", "").strip():
                report.warn(f"{path}: table has no readable header row")
            break


def check_notebook(path: Path, root: Path, report: Report, allow_unevaluated: bool) -> None:
    rel = path.relative_to(root).as_posix()
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        report.error(f"{rel}: invalid notebook JSON: {exc}")
        return
    cells = data.get("cells")
    if not isinstance(cells, list):
        report.error(f"{rel}: notebook has no cell list")
        return

    headings: list[tuple[int, str]] = []
    embedded_plan = False
    for index, cell in enumerate(cells):
        if not isinstance(cell, dict):
            continue
        ctype = cell.get("cell_type")
        text = cell_text(cell)
        if ctype == "code":
            if not allow_unevaluated and cell.get("execution_count") is None:
                report.error(f"{rel} cell {index}: code cell is not executed")
            has_image = False
            for output in cell.get("outputs", []):
                if not isinstance(output, dict):
                    continue
                output_data = output.get("data", {})
                if isinstance(output_data, dict) and any(
                    mime in output_data for mime in IMAGE_MIMES
                ):
                    has_image = True
            if has_image and not has_nearby_image(cells, index):
                report.error(
                    f"{rel} cell {index}: image output has no nearby Markdown "
                    "image with meaningful alt text"
                )
            continue
        if ctype != "markdown":
            continue

        lines = markdown_lines(text)
        for line_number, line in enumerate(lines, 1):
            match = HEADING_RE.match(line)
            if (
                path.name == "00-index.ipynb"
                and re.match(r"^##\s+Original plan\s*$", line.strip())
            ):
                if match:
                    headings.append((len(match.group(1)), match.group(2).strip()))
                embedded_plan = True
                continue
            if match and not embedded_plan:
                level = len(match.group(1))
                headings.append((level, match.group(2).strip()))
            if IMAGE_MD_RE.search(line) or RAW_IMG_RE.search(line):
                for alt, src in IMAGE_MD_RE.findall(line):
                    if alt.strip().lower() in GENERIC_ALT:
                        report.error(
                            f"{rel} cell {index} line {line_number}: "
                            f"image {src} needs meaningful alt text"
                        )
                    if is_external_storage(src):
                        report.error(
                            f"{rel} cell {index} line {line_number}: "
                            f"image {src} is outside /work and is not copied "
                            "into the exported HTML"
                        )
                for tag in RAW_IMG_RE.findall(line):
                    match_alt = RAW_ALT_RE.search(tag)
                    alt = match_alt.group(2) if match_alt else ""
                    if alt.strip().lower() in GENERIC_ALT:
                        report.error(
                            f"{rel} cell {index} line {line_number}: "
                            "raw <img> needs meaningful alt text"
                        )
                if RAW_COMPLEX_RE.search(line):
                    report.review(
                        f"{rel} cell {index}: raw complex HTML/JS needs manual review"
                    )
            for text_value, target in LINK_MD_RE.findall(line):
                if text_value.strip().lower() in GENERIC_LINK_TEXT:
                    report.warn(
                        f"{rel} cell {index} line {line_number}: "
                        f"link to {target} has non-descriptive text"
                    )
                if is_external_storage(target):
                    report.warn(
                        f"{rel} cell {index} line {line_number}: link to {target} "
                        "is container-only and is not portable in the exported HTML"
                    )
                    continue
                if target.endswith(".ipynb") and not (path.parent / target).exists():
                    report.error(
                        f"{rel} cell {index} line {line_number}: broken local link {target}"
                    )
            if COLOR_ONLY_RE.search(line):
                report.review(
                    f"{rel} cell {index} line {line_number}: possible color-only encoding"
                )
            if MATH_RE.search(line):
                report.review(
                    f"{rel} cell {index} line {line_number}: complex math needs a "
                    "plain-language alternative or manual review"
                )
        check_table_header(lines, f"{rel} cell {index}", report)

    h1 = [heading for heading in headings if heading[0] == 1]
    if len(h1) != 1:
        report.error(f"{rel}: expected exactly one H1, found {len(h1)}")
    if headings and headings[0][0] != 1:
        report.error(f"{rel}: first heading is not H1")
    previous = 0
    for level, title in headings:
        if previous and level > previous + 1:
            report.error(
                f"{rel}: heading '{title}' skips from H{previous} to H{level}"
            )
        previous = level


def check_html(path: Path, root: Path, report: Report) -> None:
    rel = path.relative_to(root).as_posix()
    try:
        soup = BeautifulSoup(path.read_text(encoding="utf-8"), "html.parser")
    except (OSError, UnicodeDecodeError) as exc:
        report.error(f"{rel}: cannot read HTML: {exc}")
        return
    html_tag = soup.find("html")
    if html_tag is None or not as_str(html_tag.get("lang")).strip():
        report.error(f"{rel}: <html> is missing a non-empty lang attribute")
    title = soup.find("title")
    if not title or not title.get_text(strip=True):
        report.error(f"{rel}: <title> is missing or empty")

    headings = list(soup.find_all(re.compile(r"^h[1-6]$")))
    original_plan = next(
        (
            heading
            for heading in headings
            if heading.get_text(" ", strip=True)
            .replace("¶", "")
            .strip()
            .lower()
            == "original plan"
        ),
        None,
    )
    if original_plan is not None:
        headings = headings[: headings.index(original_plan) + 1]
    h1s = [h for h in headings if h.name == "h1"]
    if len(h1s) != 1:
        report.error(f"{rel}: expected exactly one H1, found {len(h1s)}")
    previous = 0
    for heading in headings:
        level = int(heading.name[1])
        if previous and level > previous + 1:
            report.error(f"{rel}: heading skips from H{previous} to H{level}")
        previous = level

    ids: dict[str, int] = {}
    for tag in soup.find_all(id=True):
        tag_id = as_str(tag.get("id"))
        if tag_id:
            ids[tag_id] = ids.get(tag_id, 0) + 1
    for tag_id, count in ids.items():
        if count > 1:
            report.error(f"{rel}: duplicate id '{tag_id}' ({count} occurrences)")

    for img in soup.find_all("img"):
        alt = img.get("alt")
        src = as_str(img.get("src"))
        if alt is None:
            report.error(f"{rel}: <img> has no alt attribute (src={src})")
        elif not as_str(alt).strip():
            role = as_str(img.get("role"))
            if role not in {"presentation", "none"}:
                report.error(
                    f"{rel}: <img> has empty alt but is not marked decorative "
                    f"(src={src})"
                )
        if is_external_storage(src):
            report.error(
                f"{rel}: image source is outside /work and was not copied: {src}"
            )
        if src.lower().endswith(".ipynb"):
            report.error(f"{rel}: image source points to a notebook: {src}")

    for link in soup.find_all("a"):
        href = as_str(link.get("href"))
        if not href:
            continue
        text = link.get_text(" ", strip=True)
        if not text and not (link.get("aria-label") or link.get("title")):
            report.error(f"{rel}: link has no accessible name (href={href})")
        if text.strip().lower() in GENERIC_LINK_TEXT:
            report.warn(f"{rel}: non-descriptive link text '{text}' (href={href})")
        if href.startswith(("#", "http://", "https://", "mailto:", "data:")):
            continue
        target = href.split("#", 1)[0].split("?", 1)[0]
        if not target:
            continue
        if is_external_storage(target):
            report.warn(
                f"{rel}: link to container-only path {href} is not portable "
                "in the exported HTML"
            )
            continue
        if target.endswith(".ipynb"):
            report.error(f"{rel}: link still points to .ipynb: {href}")
            continue
        resolved = (path.parent / unescape(target)).resolve()
        if not resolved.exists():
            report.error(f"{rel}: broken local link {href}")

    for table in soup.find_all("table"):
        if not table.find("th"):
            report.error(f"{rel}: table has no header cells (<th>)")

    for tag in soup.find_all(["iframe", "video", "audio", "object", "svg"]):
        report.review(f"{rel}: <{tag.name}> needs manual review")

    for tag in soup.find_all(style=True):
        style = as_str(tag.get("style"))
        if "color" in style.lower():
            report.review(f"{rel}: inline color styling needs manual contrast review")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Check notebooks or exported HTML for common WCAG issues."
    )
    parser.add_argument("--root", type=Path, help="notebook root to scan")
    parser.add_argument("--html", type=Path, help="exported HTML directory to scan")
    parser.add_argument("--json", action="store_true", help="emit JSON")
    parser.add_argument("--quiet", action="store_true", help="print only failures")
    parser.add_argument(
        "--strict", action="store_true", help="treat warnings as failures"
    )
    parser.add_argument(
        "--allow-unevaluated",
        action="store_true",
        help="do not require code-cell execution counts",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if not args.root and not args.html:
        print("ERROR: provide --root and/or --html", file=sys.stderr)
        return 2
    report = Report()

    if args.root:
        root = args.root.expanduser().resolve()
        if not root.is_dir():
            print(f"ERROR: root not found: {root}", file=sys.stderr)
            return 2
        for path in notebook_files(root):
            check_notebook(path, root, report, args.allow_unevaluated)

    if args.html:
        html_root = args.html.expanduser().resolve()
        if not html_root.is_dir():
            print(f"ERROR: HTML directory not found: {html_root}", file=sys.stderr)
            return 2
        for path in html_files(html_root):
            check_html(path, html_root, report)

    if args.json:
        print(
            json.dumps(
                {
                    "errors": report.errors,
                    "warnings": report.warnings,
                    "manual_review": report.manual,
                },
                indent=2,
                sort_keys=True,
            )
        )
    else:
        if not args.quiet:
            for message in report.manual:
                print(f"MANUAL {message}")
            for message in report.warnings:
                print(f"WARNING {message}")
        for message in report.errors:
            print(f"ERROR {message}")
        print(
            f"SUMMARY errors={len(report.errors)} "
            f"warnings={len(report.warnings)} manual={len(report.manual)}"
        )
        print("FAIL" if report.errors or (args.strict and report.warnings) else "OK")

    return 1 if report.errors or (args.strict and report.warnings) else 0


if __name__ == "__main__":
    raise SystemExit(main())
