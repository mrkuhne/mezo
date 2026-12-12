#!/usr/bin/env python3
"""Boop -> Atlas in user-visible Swift string literals (mezo-r36n9.419). Usage: atlas-nev.py [--apply] <paths…>
Only string-literal content is touched (never code, comments or interpolated expressions); the word must stand
alone (so identifiers such as BoopClock, pickedByBoop, getBoopBrief stay)."""
import re, sys, os, collections

APPLY = '--apply' in sys.argv
paths = [a for a in sys.argv[1:] if not a.startswith('--')]
SKIP = {'ChatMemoryText.swift', 'PreviewTransport.swift'}
LOW = 'a-záéíóöőúüű'
WORD = re.compile(r'(?<![A-Za-z0-9_ÁÉÍÓÖŐÚÜŰ' + LOW[3:] + r'])Boop(-?)([' + LOW + r']*)(?![A-Za-z0-9_])')
UPPER = re.compile(r'(?<![A-Za-z0-9_])BOOP(?![A-Za-z0-9_])')
ART = re.compile(r'(?<![A-Za-z' + LOW[3:] + r'])([Aa]) (?=Boop(?:-?[' + LOW + r']*)(?![A-Za-z0-9_]))')
ART_UP = re.compile(r'(?<![A-Za-z])A (?=BOOP(?![A-Za-z0-9_]))')
seen = collections.Counter()

def word(m):
    hy, suf = m.group(1), m.group(2)
    if suf == 'pal': new = 'Atlasszal'
    elif suf == 'ot' and not hy: new = 'Atlast'
    elif hy: new = 'Atlas-' + suf
    else: new = 'Atlas' + suf
    seen[m.group(0) + ' -> ' + new] += 1
    return new

def fix(s):
    s = ART.sub(lambda m: m.group(1) + 'z ', s)
    s = ART_UP.sub('AZ ', s)
    s = WORD.sub(word, s)
    def up(m): seen['BOOP -> ATLAS'] += 1; return 'ATLAS'
    return UPPER.sub(up, s)

def convert(src):
    out, i, n = [], 0, len(src)
    stack = []            # of ('str'|'multi'|'interp', depth)
    buf = []              # current string segment
    def flush():
        if buf:
            out.append(fix(''.join(buf))); buf.clear()
    while i < n:
        c = src[i]
        top = stack[-1][0] if stack else 'code'
        if top in ('code', 'interp'):
            if src.startswith('//', i):
                j = src.find('\n', i); j = n if j < 0 else j
                out.append(src[i:j]); i = j; continue
            if src.startswith('/*', i):
                j = src.find('*/', i); j = n if j < 0 else j + 2
                out.append(src[i:j]); i = j; continue
            if src.startswith('"""', i):
                stack.append(['multi', 0]); out.append('"""'); i += 3; continue
            if c == '"':
                stack.append(['str', 0]); out.append('"'); i += 1; continue
            if top == 'interp':
                if c == '(': stack[-1][1] += 1
                elif c == ')':
                    if stack[-1][1] == 0:
                        stack.pop(); out.append(')'); i += 1; continue
                    stack[-1][1] -= 1
            out.append(c); i += 1; continue
        # inside a string
        if c == '\\' and i + 1 < n:
            if src[i + 1] == '(':
                flush(); out.append('\\('); stack.append(['interp', 0]); i += 2; continue
            buf.append(src[i:i + 2]); i += 2; continue
        if top == 'multi' and src.startswith('"""', i):
            flush(); out.append('"""'); stack.pop(); i += 3; continue
        if top == 'str' and c == '"':
            flush(); out.append('"'); stack.pop(); i += 1; continue
        if top == 'str' and c == '\n':      # unterminated: give up on this literal
            flush(); stack.pop(); out.append(c); i += 1; continue
        buf.append(c); i += 1
    flush()
    return ''.join(out)

changed = 0
for root in paths:
    files = [root] if os.path.isfile(root) else [os.path.join(d, f) for d, _, fs in os.walk(root) for f in fs if f.endswith('.swift')]
    for f in sorted(files):
        if os.path.basename(f) in SKIP: continue
        src = open(f, encoding='utf-8').read()
        if 'Boop' not in src and 'BOOP' not in src: continue
        new = convert(src)
        if new != src:
            changed += 1
            if APPLY: open(f, 'w', encoding='utf-8').write(new)
print('files changed:', changed, '(applied)' if APPLY else '(dry run)')
for k, v in sorted(seen.items()): print(f'{v:4d}  {k}')
