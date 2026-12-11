#!/usr/bin/env python3
"""Fail if any example text in the rendered report still contains a number other than a date or a clock time."""
import re
import sys

page = open(sys.argv[1]).read()
snippets = re.findall(r"<span class='q'>(.*?)</span>", page, re.S)
bad = [s for s in snippets if re.search(r"\d", re.sub(r"\d{4}-\d{2}-\d{2}|\d{1,2}:\d{2}", "", s))]
if bad:
    print(f"privacy check FAILED: {len(bad)} example text(s) still carry numbers", file=sys.stderr)
    sys.exit(1)
print(f"privacy check ok: {len(snippets)} example texts, no numbers")
