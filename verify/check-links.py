#!/usr/bin/env python3
"""Check relative Markdown links and images in the repository."""

import re
import sys
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", "node_modules", ".build", ".swiftpm", "DerivedData", ".audit"}
LINK_RE = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
HTML_RE = re.compile(r"<(?:img|a)\b[^>]*\b(?:src|href)=[\"']([^\"']+)[\"']", re.IGNORECASE)
FENCE_RE = re.compile(r"^```.*?^```", re.DOTALL | re.MULTILINE)
INLINE_CODE_RE = re.compile(r"`[^`\n]*`")


def markdown_files():
    for path in sorted(ROOT.rglob("*.md")):
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        yield path


def is_external(target):
    return target.startswith(("http://", "https://", "mailto:", "#", "data:", "tel:"))


def main():
    broken = []
    checked = 0
    for md in markdown_files():
        text = md.read_text(encoding="utf-8")
        text = FENCE_RE.sub("", text)
        text = INLINE_CODE_RE.sub("", text)
        targets = LINK_RE.findall(text) + HTML_RE.findall(text)
        for raw in targets:
            target = raw.strip().strip("<>")
            if not target or is_external(target):
                continue
            target = target.split("#", 1)[0].split("?", 1)[0]
            if not target:
                continue
            checked += 1
            resolved = (md.parent / urllib.parse.unquote(target)).resolve()
            try:
                resolved.relative_to(ROOT)
            except ValueError:
                broken.append((md.relative_to(ROOT), raw, "escapes repository"))
                continue
            if not resolved.exists():
                broken.append((md.relative_to(ROOT), raw, "missing"))
    if broken:
        for source, target, reason in broken:
            print(f"{source}: {target} -> {reason}")
        print(f"links failed: {len(broken)} broken of {checked} local targets")
        return 1
    print(f"links ok: {checked} local targets in {sum(1 for _ in markdown_files())} markdown files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
