#!/usr/bin/env python3
"""Fail if any example text in the rendered report still contains a number other than a date or a clock time."""
import html
import re
import sys


def check(page):
    """Return (all example texts, those still carrying a number). Entities are decoded first: ' renders as &#x27;."""
    snippets = [html.unescape(s) for s in re.findall(r"<span class='q'>(.*?)</span>", page, re.S)]
    bad = [s for s in snippets if re.search(r"\d", re.sub(r"\d{4}-\d{2}-\d{2}|\d{1,2}:\d{2}", "", s))]
    return snippets, bad


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as f:
        snippets, bad = check(f.read())
    if bad:
        print(f"privacy check FAILED: {len(bad)} example text(s) still carry numbers", file=sys.stderr)
        sys.exit(1)
    print(f"privacy check ok: {len(snippets)} example texts, no numbers")
