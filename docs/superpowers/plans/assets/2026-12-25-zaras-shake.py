#!/usr/bin/env python3
"""Rough name-based tree-shake of the Atlas iOS sources, assuming PorcelanLook.on == true.

Answers: which old-look code is still reachable when the new look is the only look,
and which symbols of the old kits (Napkelte, Vilagos) staying code still uses.
Rough by design: name-based, indentation-based declaration blocks.
Usage: shake.py <ios dir> <out json>
"""
import json, os, re, sys
from collections import defaultdict

IOS = sys.argv[1]
OUT = sys.argv[2]

APP_DIRS = ["Boop", "BoopKit/Sources/BoopDesign", "BoopWidgets", "BoopLive"]
TEST_DIRS = ["BoopTests", "BoopKit/Tests"]
ROOT_DIRS = ("BoopWidgets/", "BoopLive/")  # everything in the extension targets stays

ALWAYS = {
    "body", "init", "deinit", "subscript", "makeUIView", "updateUIView", "makeUIViewController",
    "updateUIViewController", "makeCoordinator", "dismantleUIView", "hash", "encode", "id", "description",
    "debugDescription", "errorDescription", "rawValue", "CodingKeys", "main", "perform", "placeholder",
    "snapshot", "timeline", "getTimeline", "getSnapshot", "makeBody", "sizeThatFits", "placeSubviews",
    "path", "animatableData", "defaultValue", "reduce", "application", "scene", "userNotificationCenter",
    "title", "openAppWhenRun", "parameterSummary", "typeDisplayRepresentation", "displayRepresentation",
    "caseDisplayRepresentations", "allCases", "transferRepresentation", "resolve", "callAsFunction",
    "attributes", "contentState", "ContentState", "kind", "configuration", "effectValue", "next",
    "makeIterator", "startIndex", "endIndex", "index", "isEmpty", "count", "value", "wrappedValue",
    "projectedValue", "update", "_", "",
}

MODS = (r"(?:(?:public|internal|private|fileprivate|open|final|static|class|override|mutating|nonmutating|"
        r"nonisolated|lazy|weak|unowned|indirect|convenience|required|dynamic|isolated|"
        r"private\(set\)|fileprivate\(set\)|nonisolated\(unsafe\))\s+)*")
DECL = re.compile(r"^(?:@[\w.]+(?:\([^)]*\))?\s+)*" + MODS +
                  r"(struct|class|enum|protocol|actor|extension|func|var|let|init|deinit|subscript|typealias)\b\s*(.*)$")
TYPE_KINDS = {"struct", "class", "enum", "protocol", "actor", "extension"}
IDENT = re.compile(r"[A-Za-z_]\w*")


def scan(src):
    """Return (structure, code): structure has comments and all string content blanked;
    code has comments and literal string text blanked but interpolations kept."""
    n = len(src)
    st = list(src)
    co = list(src)
    i = 0

    def blank(a, b, both=True):
        for k in range(a, b):
            if src[k] != "\n":
                st[k] = " "
                if both:
                    co[k] = " "

    def string(i):
        # i at opening quote (after optional #s). returns index after the closing delimiter
        hashes = 0
        j = i
        while j > 0 and src[j - 1] == "#":
            hashes += 1
            j -= 1
        multi = src.startswith('"""', i)
        q = '"""' if multi else '"'
        k = i + len(q)
        close = q + "#" * hashes
        esc = "\\" + "#" * hashes
        while k < n:
            if src.startswith(close, k):
                return k + len(close)
            if src.startswith(esc + "(", k):
                blank(k, k + len(esc) + 1)
                k += len(esc) + 1
                depth = 1
                seg = k
                while k < n and depth > 0:
                    c = src[k]
                    if c == '"':
                        k2 = string(k)
                        k = k2
                        continue
                    if c == "(":
                        depth += 1
                    elif c == ")":
                        depth -= 1
                        if depth == 0:
                            break
                    k += 1
                blank(seg, k, both=False)  # structure blanked, code keeps the interpolation
                if k < n:
                    blank(k, k + 1)
                    k += 1
                continue
            if src.startswith(esc, k) and hashes == 0 and k + 1 < n:
                blank(k, k + 2)
                k += 2
                continue
            if not multi and src[k] == "\n":
                return k  # unterminated; bail out
            blank(k, k + 1)
            k += 1
        return n

    while i < n:
        c = src[i]
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            j = src.find("\n", i)
            j = n if j < 0 else j
            blank(i, j)
            i = j
        elif c == "/" and i + 1 < n and src[i + 1] == "*":
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            blank(i, j)
            i = j
        elif c == '"':
            i = string(i)
        else:
            i += 1
    return "".join(st), "".join(co)


def match_brace(s, i):
    """s[i] == '{' in structure text; index of the matching '}' (or -1)."""
    d = 0
    for k in range(i, len(s)):
        if s[k] == "{":
            d += 1
        elif s[k] == "}":
            d -= 1
            if d == 0:
                return k
    return -1


def assume_on(src):
    """Rewrite the text as if PorcelanLook.on were the constant true (simple shapes only)."""
    changed = True
    while changed:
        changed = False
        st, _ = scan(src)
        for m in re.finditer(r"\bif\s+PorcelanLook\.on\s*\{", st):
            a = st.index("{", m.start())
            b = match_brace(st, a)
            if b < 0:
                continue
            rest = re.match(r"\s*else\s*", st[b + 1:])
            if not rest:
                continue
            e0 = b + 1 + rest.end()
            if st.startswith("if", e0):
                # else-if chain: drop everything up to the end of the chain
                k = e0
                while True:
                    ob = st.find("{", k)
                    cb = match_brace(st, ob)
                    nxt = re.match(r"\s*else\s*", st[cb + 1:])
                    if not nxt:
                        end = cb + 1
                        break
                    k = cb + 1 + nxt.end()
                    if st[k] == "{":
                        end = match_brace(st, k) + 1
                        break
                src = src[:b + 1] + src[end:]
            elif st[e0] == "{":
                e1 = match_brace(st, e0)
                src = src[:b + 1] + src[e1 + 1:]
            else:
                continue
            changed = True
            break
        if changed:
            continue
        for m in re.finditer(r"\bguard\s+PorcelanLook\.on\s+else\s*\{", st):
            a = st.index("{", m.start())
            b = match_brace(st, a)
            src = src[:m.start()] + src[b + 1:]
            changed = True
            break
        if changed:
            continue
        for m in re.finditer(r"\bif\s+!PorcelanLook\.on\s*\{", st):
            a = st.index("{", m.start())
            b = match_brace(st, a)
            rest = re.match(r"\s*else\s*\{", st[b + 1:])
            if rest:
                e0 = b + rest.end()
                e1 = match_brace(st, e0)
                src = src[:m.start()] + src[e0 + 1:e1] + src[e1 + 1:]
            else:
                src = src[:m.start()] + src[b + 1:]
            changed = True
            break
    return src


def ternary_on(src):
    """ ->  for single-line shapes."""
    out = []
    pos = 0
    key = "PorcelanLook.on ? "
    while True:
        i = src.find(key, pos)
        if i < 0:
            out.append(src[pos:])
            break
        k = i + len(key)
        d = 0
        colon = -1
        while k < len(src) and src[k] != "\n":
            c = src[k]
            if c in "([{":
                d += 1
            elif c in ")]}":
                if d == 0:
                    break
                d -= 1
            elif d == 0 and src.startswith(" : ", k):
                colon = k
                break
            k += 1
        if colon < 0:
            out.append(src[pos:i + len(key)])
            pos = i + len(key)
            continue
        e = colon + 3
        d = 0
        while e < len(src) and src[e] != "\n":
            c = src[e]
            if c in "([{":
                d += 1
            elif c in ")]}":
                if d == 0:
                    break
                d -= 1
            elif d == 0 and c == ",":
                break
            e += 1
        out.append(src[pos:i] + src[i + len(key):colon])
        pos = e
    return "".join(out)


class Node:
    __slots__ = ("file", "kind", "name", "start", "end", "children", "parent", "private", "stored", "tokens",
                 "lines", "live", "why", "root", "static", "inst", "full")

    def __init__(self, file, kind, name, start, parent):
        self.file, self.kind, self.name, self.start, self.parent = file, kind, name, start, parent
        self.end = start
        self.children = []
        self.private = False
        self.stored = False
        self.tokens = set()
        self.lines = 0
        self.live = False
        self.why = None
        self.root = False
        self.static = False
        self.inst = False
        self.full = set()


STATIC_USE = re.compile(r"\.(?!self\b|init\b|Type\b)[a-z_]")


def collect(line, toks, full):
    for m in IDENT.finditer(line):
        t = m.group(0)
        toks.add(t)
        if not STATIC_USE.match(line, m.end()):
            full.add(t)


def indent_of(line):
    return len(line) - len(line.lstrip(" "))


def parse(file, st_lines, co_lines):
    top = Node(file, "file", os.path.basename(file), 0, None)
    top.end = len(st_lines)

    def level(parent, lo, hi, k):
        own = []
        i = lo
        pending = None
        while i < hi:
            line = st_lines[i]
            s = line.strip()
            if not s:
                i += 1
                continue
            ind = indent_of(line)
            m = DECL.match(s) if ind == k else None
            if ind == k and s.startswith("@") and not m:
                if pending is None:
                    pending = i
                i += 1
                continue
            if not m:
                if pending is not None:
                    own.extend(range(pending, i))
                    pending = None
                own.append(i)
                i += 1
                continue
            kind, rest = m.group(1), m.group(2)
            nm = IDENT.match(rest.lstrip("`"))
            name = nm.group(0) if nm else ""
            node = Node(file, kind, name, pending if pending is not None else i, parent)
            pending = None
            head = s[:m.start(1)]
            node.private = bool(re.search(r"\b(private|fileprivate)\s", head))
            node.static = bool(re.search(r"\b(static|class)\s", head))
            if "@main" in head or (node.start < i and any("@main" in st_lines[q] for q in range(node.start, i))):
                node.root = True
            j = i + 1
            last = i
            while j < hi:
                l2 = st_lines[j]
                s2 = l2.strip()
                if not s2:
                    j += 1
                    continue
                i2 = indent_of(l2)
                if i2 > k or (i2 == k and s2[0] in "})]"):
                    last = j
                    j += 1
                    continue
                break
            node.end = last + 1
            if kind in ("var", "let"):
                first = s
                node.stored = (kind == "let") or (" = " in first) or first.startswith("@") or (node.end - i == 1 and "{" not in first) \
                    or ("{" not in first and node.end - i > 1 and "=" in first)
            parent.children.append(node)
            if kind in TYPE_KINDS and node.end - i > 1:
                node_own = [i]
                inner = level(node, i + 1, node.end, k + 4)
                node_own.extend(inner)
                node_lines = node_own + list(range(node.start, i))
            else:
                node_lines = list(range(node.start, node.end))
            node.lines = node.end - node.start
            toks = set()
            full = set()
            for q in node_lines:
                collect(co_lines[q], toks, full)
            if kind in TYPE_KINDS:
                toks.discard(name)
                full.discard(name)
            node.tokens = toks
            node.full = full
            i = node.end
        if pending is not None:
            own.extend(range(pending, hi))
        return own

    own = level(top, 0, len(st_lines), 0)
    toks = set()
    full = set()
    for q in own:
        collect(co_lines[q], toks, full)
    top.tokens = toks
    top.full = full
    return top


def swift_files(dirs):
    for d in dirs:
        for root, _, files in os.walk(os.path.join(IOS, d)):
            for f in files:
                if f.endswith(".swift"):
                    yield os.path.relpath(os.path.join(root, f), IOS)


files = {}
total_lines = {}
for f in sorted(swift_files(APP_DIRS)):
    src = open(os.path.join(IOS, f), encoding="utf-8").read()
    total_lines[f] = src.count("\n") + 1
    if "PorcelanLook.on" in src or "PChatDoor.open" in src or "var porcelain = false" in src:
        src = src.replace("stored && PorcelanLook.on", "PorcelanLook.on").replace("newLook && PorcelanLook.on", "PorcelanLook.on")
        if re.search(r"var porcelain(: Bool \{| = )", src):
            src = re.sub(r"\bif porcelain \{", "if PorcelanLook.on {", src)
            src = re.sub(r"\bif !porcelain \{", "if !PorcelanLook.on {", src)
            src = re.sub(r"\bporcelain \?", "PorcelanLook.on ?", src)
        src = ternary_on(src)
        src = assume_on(src)
    st, co = scan(src)
    files[f] = parse(f, st.split("\n"), co.split("\n"))

# ---- index
all_nodes = []


def walk(n):
    for c in n.children:
        all_nodes.append(c)
        walk(c)


for f, top in files.items():
    walk(top)

VALUE_KINDS = {"struct", "class", "actor"}
decl_types = defaultdict(list)  # top-level type name -> nodes
for f, top in files.items():
    for c in top.children:
        if c.kind in ("struct", "class", "enum", "protocol", "actor", "typealias"):
            decl_types[c.name].append(c)

by_name = defaultdict(list)
for nd in all_nodes:
    by_name[nd.name].append(nd)

live_tokens = {}            # token -> first live node using it
live_tokens_file = defaultdict(dict)
full_tokens = set()         # tokens used other than as `T.lowercaseMember`
queue = []
BLOCK = tuple(x for x in os.environ.get("SHAKE_BLOCK", "").split(",") if x)


def make_live(nd, why):
    if nd.live or (BLOCK and nd.file.startswith(BLOCK)):
        return
    nd.live = True
    nd.why = why
    queue.append(nd)


def is_inst(t):
    """instance members of this container may be live"""
    if t is None or t.kind == "file":
        return True
    if t.kind == "extension":
        own = decl_types.get(t.name)
        if not own:
            return True
        return any(is_inst(x) for x in own if x.live)
    if t.kind in VALUE_KINDS:
        return t.inst
    return t.live


def member_ok(c):
    p = c.parent
    if p is None or p.kind == "file":
        return True
    if not p.live:
        return False
    if c.static or c.kind in ("struct", "class", "enum", "protocol", "actor", "typealias", "extension"):
        return True
    return is_inst(p)


def wake_members(nd):
    for c in nd.children:
        if c.live or not member_ok(c):
            continue
        if c.kind in ("init", "deinit", "subscript", "extension") or c.name in ALWAYS or c.stored or nd.kind == "protocol":
            make_live(c, nd)
        else:
            u = live_tokens_file[c.file].get(c.name) if c.private else live_tokens.get(c.name)
            if u is not None and u is not c:
                make_live(c, u)


def instantiate(t):
    if t.inst:
        return
    t.inst = True
    if t.live:
        wake_members(t)
        for f2, top in files.items():
            for c in top.children:
                if c.kind == "extension" and c.name == t.name and c.live:
                    wake_members(c)


def consider(nd, user):
    if nd.live or nd.kind == "extension":
        return
    if nd.private and user.file != nd.file:
        return
    if not member_ok(nd):
        return
    make_live(nd, user)


def drain():
    while queue:
        nd = queue.pop()
        fl = live_tokens_file[nd.file]
        for t in nd.tokens:
            if t not in live_tokens:
                live_tokens[t] = nd
            if t not in fl:
                fl[t] = nd
            full = t in nd.full
            if full:
                full_tokens.add(t)
            for cand in by_name.get(t, ()):
                if cand is nd:
                    continue
                if not cand.live:
                    consider(cand, nd)
                if full and cand.kind in VALUE_KINDS and (cand.live or True):
                    if cand.live:
                        instantiate(cand)
        if nd.kind in VALUE_KINDS and not nd.inst and nd.name in full_tokens:
            nd.inst = True
        if nd.kind in TYPE_KINDS:
            if nd.kind != "extension" and (nd.parent is None or nd.parent.kind == "file"):
                for f2, top in files.items():
                    for c in top.children:
                        if c.kind == "extension" and c.name == nd.name and not c.live:
                            make_live(c, nd)
            wake_members(nd)


for nd in all_nodes:
    if nd.root or nd.file.startswith(ROOT_DIRS):
        nd.inst = True
        make_live(nd, "root")
drain()
for f, top in files.items():
    for c in top.children:
        if c.kind == "extension" and c.name not in decl_types and not c.live:
            make_live(c, "external-extension")
drain()


def qual(nd):
    parts = []
    while nd is not None and nd.kind != "file":
        parts.append(("ext " if nd.kind == "extension" else "") + nd.name)
        nd = nd.parent
    return ".".join(reversed(parts))


def live_lines(nd):
    """lines of live code under a node (a dead child of a live type is not counted)."""
    if not nd.live and nd.kind != "file":
        return 0
    if nd.kind in TYPE_KINDS or nd.kind == "file":
        child_total = sum(c.lines for c in nd.children)
        own = (nd.lines if nd.kind != "file" else 0) - (child_total if nd.kind != "file" else 0)
        return max(own, 0) + sum(live_lines(c) for c in nd.children)
    return nd.lines


report = {"files": {}, "symbols": []}
for f, top in files.items():
    decl_lines = sum(c.lines for c in top.children)
    live = sum(live_lines(c) for c in top.children)
    tops = []
    for c in top.children:
        why = c.why
        tops.append({
            "name": qual(c), "kind": c.kind, "lines": c.lines, "live": c.live, "inst": is_inst(c) if c.live else False,
            "live_lines": live_lines(c),
            "why": (why if isinstance(why, str) else (why.file + " :: " + qual(why)) if why else None),
            "dead_members": [m.name for m in c.children if not m.live] if c.live else [],
        })
    report["files"][f] = {"total": total_lines[f], "decl_lines": decl_lines, "live_lines": live, "tops": tops}

# ---- tests
tests = {}
dead_types = {n for n, nodes in decl_types.items() if not any(x.live for x in nodes)}
live_types = {n for n, nodes in decl_types.items() if any(x.live for x in nodes)}
for f in sorted(swift_files(TEST_DIRS)):
    src = open(os.path.join(IOS, f), encoding="utf-8").read()
    st, co = scan(src)
    toks = set(IDENT.findall(co))
    tests[f] = {"lines": src.count("\n") + 1, "dead": sorted(toks & dead_types),
                "live": len(toks & live_types), "funcs": len(re.findall(r"\bfunc test\w*|@Test\b", st))}
report["tests"] = tests

# ---- old-kit symbol usage: who uses each top-level symbol of Napkelte / Vilagos
def cat(nd):
    f = nd.file
    if f.startswith("Boop/Porcelan/"):
        return "p_app"
    if f.startswith("BoopKit/Sources/BoopDesign/Porcelan/"):
        return "p_kit"
    if f.startswith(ROOT_DIRS):
        return "ext"
    if f.startswith("BoopKit/Sources/BoopDesign/"):
        return "kit" if nd.live else "kit_dead"
    return "old_live" if nd.live else "old_dead"


KITS = ("BoopKit/Sources/BoopDesign/Napkelte/", "BoopKit/Sources/BoopDesign/Vilagos/", "BoopKit/Sources/BoopDesign/Components.swift",
        "BoopKit/Sources/BoopDesign/Glyph.swift", "BoopKit/Sources/BoopDesign/Lagy.swift")
kit_syms = {}
for f, top in files.items():
    if not f.startswith(KITS):
        continue
    for c in top.children:
        if c.kind == "extension":
            for m in c.children:
                if m.name and m.name not in ALWAYS and not m.private:
                    kit_syms.setdefault(m.name, {"file": f, "decl": "ext " + c.name + "." + m.name, "lines": m.lines, "live": m.live})
        elif c.name and not c.private:
            kit_syms.setdefault(c.name, {"file": f, "decl": c.kind + " " + c.name, "lines": c.lines, "live": c.live})
usage = {k: defaultdict(set) for k in kit_syms}
for nd in all_nodes:
    c = cat(nd)
    for t in nd.tokens:
        if t in usage and kit_syms[t]["file"] != nd.file:
            usage[t][c].add(nd.file)
for f, top in files.items():
    c = "p_app" if f.startswith("Boop/Porcelan/") else None
report["kit"] = {k: dict(v, users={c: sorted(fs) for c, fs in usage[k].items()}) for k, v in kit_syms.items()}
json.dump(report, open(OUT, "w"), ensure_ascii=False, indent=1)
print("files", len(files), "nodes", len(all_nodes), "live", sum(1 for n in all_nodes if n.live))
