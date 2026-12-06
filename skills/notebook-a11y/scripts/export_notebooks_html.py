#!/usr/bin/env python3
# AI ASSISTANCE NOTICE
# This file was written using an LLM and has not yet been carefully reviewed by a human.
"""Export apologia/diary notebooks to a mirrored, accessible-HTML directory.

The exporter is non-destructive: it works on an in-memory copy, strips inline
image outputs (which nbconvert emits without alt text), rewrites local notebook
links to HTML, and copies referenced local image assets under the narrative
root into the export tree. Assets in /cache, /store, /data, and /references are
external storage and are not copied. Run check_notebook_a11y.py afterwards (or
with --check) for the static audit.
"""

from __future__ import annotations

import argparse
import copy
import shutil
import sys
from pathlib import Path

import nbformat
from bs4 import BeautifulSoup
from nbconvert import HTMLExporter

IMAGE_MIMES = ("image/png", "image/jpeg", "image/svg+xml", "image/gif")
WORK_ROOTS = (Path("/work/apologia"), Path("/work/diary"))
EXTERNAL_ROOTS = (Path("/cache"), Path("/store"), Path("/data"), Path("/references"))


def is_external_storage(path: Path) -> bool:
    return any(path == root or root in path.parents for root in EXTERNAL_ROOTS)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export notebooks to html/ with accessible image markup."
    )
    parser.add_argument("--root", required=True, type=Path)
    parser.add_argument("--html-dir", type=Path, default=None)
    parser.add_argument(
        "--allow-unevaluated",
        action="store_true",
        help="allow code cells without execution counts",
    )
    parser.add_argument(
        "--allow-outside-work",
        action="store_true",
        help="allow roots outside /work/apologia and /work/diary (testing)",
    )
    parser.add_argument(
        "--max-asset-bytes",
        type=int,
        default=10 * 1024 * 1024,
        help="skip larger local assets with a warning (default: 10 MiB)",
    )
    return parser.parse_args(argv)


def notebooks(root: Path) -> list[Path]:
    return sorted(
        p
        for p in root.rglob("*.ipynb")
        if ".ipynb_checkpoints" not in p.parts and "html" not in p.parts
    )


def strip_image_outputs(nb: nbformat.NotebookNode) -> int:
    removed = 0
    for cell in nb.cells:
        if cell.get("cell_type") != "code":
            continue
        kept = []
        for output in cell.get("outputs", []):
            data = output.get("data", {}) if isinstance(output, dict) else {}
            if isinstance(data, dict) and any(mime in data for mime in IMAGE_MIMES):
                for mime in IMAGE_MIMES:
                    data.pop(mime, None)
                removed += 1
                if not data and output.get("output_type") == "display_data":
                    continue
            kept.append(output)
        cell["outputs"] = kept
    return removed


def as_str(value: object) -> str:
    return value if isinstance(value, str) else ""


def local_path(value: str, base: Path) -> Path | None:
    if not value or value.startswith(("data:", "http://", "https://", "mailto:", "#")):
        return None
    raw = value.split("#", 1)[0].split("?", 1)[0]
    if not raw:
        return None
    return (base / raw).resolve()


def rewrite_links(soup: BeautifulSoup) -> None:
    for link in soup.find_all("a", href=True):
        href = as_str(link.get("href"))
        if href.startswith(("http://", "https://", "mailto:", "data:", "#")):
            continue
        path, sep, suffix = href.partition("#")
        if path.endswith(".ipynb"):
            path = path[:-6] + ".html"
            link["href"] = path + (sep + suffix if sep else "")
    for th in soup.find_all("th"):
        if not th.get("scope"):
            th["scope"] = "col"


def copy_references(
    soup: BeautifulSoup,
    notebook_path: Path,
    root: Path,
    html_dir: Path,
    max_bytes: int,
    warnings: list[str],
) -> None:
    references: list[str] = []
    references.extend(
        as_str(img.get("src")) for img in soup.find_all("img", src=True)
    )
    references.extend(
        as_str(link.get("href")) for link in soup.find_all("a", href=True)
    )
    seen: set[Path] = set()
    for value in references:
        resolved = local_path(value, notebook_path.parent)
        if resolved is None or resolved in seen:
            continue
        seen.add(resolved)
        if is_external_storage(resolved):
            warnings.append(
                f"{notebook_path}: external storage asset not copied: {value}"
            )
            continue
        if resolved.suffix in {".ipynb", ".html"}:
            continue
        try:
            rel = resolved.relative_to(root)
        except ValueError:
            warnings.append(f"{notebook_path}: asset outside root: {value}")
            continue
        if not resolved.is_file():
            warnings.append(f"{notebook_path}: missing asset: {value}")
            continue
        if resolved.stat().st_size > max_bytes:
            warnings.append(f"{notebook_path}: large asset skipped: {value}")
            continue
        dest = html_dir / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(resolved, dest)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    root = args.root.expanduser().resolve()
    if not root.is_dir():
        print(f"ERROR: root not found: {root}", file=sys.stderr)
        return 2
    if not args.allow_outside_work and not any(
        root == allowed or allowed in root.parents for allowed in WORK_ROOTS
    ):
        print(
            "ERROR: root must be under /work/apologia or /work/diary "
            "(use --allow-outside-work only for testing).",
            file=sys.stderr,
        )
        return 2
    html_dir = (args.html_dir or (root / "html")).expanduser().resolve()
    html_dir.mkdir(parents=True, exist_ok=True)

    exporter = HTMLExporter()
    exporter.template_name = "lab"
    errors: list[str] = []
    warnings: list[str] = []
    exported = 0
    stripped = 0

    for path in notebooks(root):
        rel = path.relative_to(root)
        out_path = (html_dir / rel).with_suffix(".html")
        out_path.parent.mkdir(parents=True, exist_ok=True)
        try:
            nb = nbformat.read(path, as_version=4)
        except (OSError, UnicodeDecodeError, ValueError, TypeError) as exc:
            errors.append(f"{rel}: cannot read notebook: {exc}")
            continue
        if not args.allow_unevaluated:
            for index, cell in enumerate(nb.cells):
                if cell.get("cell_type") == "code" and cell.get("execution_count") is None:
                    errors.append(f"{rel} cell {index}: code cell is not executed")
        work = copy.deepcopy(nb)
        stripped += strip_image_outputs(work)
        resources = {"metadata": {"name": path.stem}}
        try:
            body, _ = exporter.from_notebook_node(work, resources=resources)
        except Exception as exc:  # noqa: BLE001 - exporter raises varied errors
            errors.append(f"{rel}: HTML export failed: {exc}")
            continue

        soup = BeautifulSoup(body, "html.parser")
        rewrite_links(soup)
        copy_references(
            soup,
            path,
            root,
            html_dir,
            args.max_asset_bytes,
            warnings,
        )
        for img in soup.find_all("img"):
            alt = img.get("alt")
            src = as_str(img.get("src"))
            if alt is None or not as_str(alt).strip():
                errors.append(
                    f"{rel}: exported image has no meaningful alt text "
                    f"(src={src})"
                )
        out_path.write_text(str(soup), encoding="utf-8")
        exported += 1

    for warning in warnings:
        print(f"WARNING {warning}")
    for error in errors:
        print(f"ERROR {error}")
    print(
        f"SUMMARY notebooks={exported} stripped_image_outputs={stripped} "
        f"errors={len(errors)} warnings={len(warnings)}"
    )
    print("FAIL" if errors else "OK")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
