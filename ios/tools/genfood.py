#!/usr/bin/env python3
"""The drawn food of Étel (mezo-r36n9.229), drawn here by hand, on the glyph family's 64-unit grid — soft two-stop gradients, a white
highlight stroke, a ground shadow. Writes ios/Boop/Etel/EtelArt.xcassets: python3 ios/tools/genfood.py"""
import json, pathlib
OUT = pathlib.Path(__file__).resolve().parent.parent / "Boop/Etel/EtelArt.xcassets"
G = {  # name: (light, dark)
 "cream": ("#FFFDF6", "#E6D9BD"), "honey": ("#FFE29A", "#E5A52E"), "coral": ("#FFB59B", "#E2664A"), "green": ("#A9E6A0", "#3F9D62"),
 "leaf": ("#CFF0A0", "#6DB548"), "mint": ("#C9F5E6", "#4DB79A"), "rose": ("#FFC4D2", "#D9668A"), "peach": ("#FFD7AE", "#E58B4A"),
 "brown": ("#D99A5E", "#8F5327"), "berry": ("#8E9BEA", "#4350A8"), "red": ("#FF9A88", "#D0402F"), "sky": ("#BFE3F7", "#5FA5D6"), "white": ("#FFFFFF", "#E9EFEA"),
}
SH = '<ellipse cx="32" cy="56.5" rx="22" ry="3.2" fill="#0B1A17" opacity=".28"/>'
def hi(d, w=2.6, o=.75): return f'<path d="{d}" stroke="#fff" stroke-width="{w}" stroke-linecap="round" fill="none" opacity="{o}"/>'
def f(d, g, extra=""): return f'<path d="{d}" fill="url(#{g})" {extra}/>'
def c(x, y, r, g): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#{g})"/><circle cx="{x-r*.3:.1f}" cy="{y-r*.35:.1f}" r="{r*.26:.1f}" fill="#fff" opacity=".8"/>'
def e(x, y, rx, ry, g, extra=""): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="url(#{g})" {extra}/>'
def bowl(g): return f("M7 31h50c0 14.5-10.5 25-25 25S7 45.5 7 31z", g) + hi("M12.5 37c2 6.5 6.5 11.5 13 13.6")
ART = {
 "kasa": SH + e(32, 30, 25, 8, "cream") + e(32, 30, 21, 6, "honey", 'opacity=".75"') + c(23, 27, 4.2, "berry") + c(32, 24.5, 4.4, "red") + c(41, 28, 4.2, "berry") + f("M34 20c1-6 6-8 11-7-1 5-5 8-11 7z", "leaf") + bowl("coral"),
 "palacsinta": SH + e(32, 51, 25, 5, "white") + "".join(f('M12 %sc0-4 9-6.5 20-6.5S52 %s 52 %sv3c0 4-9 6.5-20 6.5S12 %s 12 %sz' % (y, y-4, y, y+7, y+3), "peach") + f'<path d="M12.5 {y+3}c2 3.4 10 5.6 19.5 5.6s17.500-2.200 19.500-5.600" stroke="#9A5A28" stroke-width="1.6" fill="none" opacity=".55"/>' for y in (43, 35, 27)) + f("M17 25c2-4 8-5.500 15-5.500S45 21 47 25c.6 2-.6 3-2 3-2 0-1 8-4 8s-1.500-6-4-6-1 12-4.500 12S29 31 26 31s-1 4-3.500 4-.5-6-3-7c-1.500-.6-2.800-1.400-2.500-3z", "honey") + '<rect x="27" y="16" width="10" height="7" rx="2" fill="url(#cream)"/>' + hi("M21 24c2-1.600 4-2.200 6-2.500", 2),
 "salata": SH + f("M10 31c-3-8 3-14 9-13 1-7 10-9 14-3 6-5 14-1 13 6 7-1 11 5 8 10z", "green") + f("M18 31c-2-7 4-11 9-9 3-5 10-4 11 1 5-1 9 3 7 8z", "leaf") + c(22, 27, 5, "red") + c(43, 26.5, 4.600, "red") + e(33, 26, 5.500, 4, "cream") + e(33, 26, 2.600, 1.900, "honey") + bowl("cream"),
 "csirke": SH + f("M40 37l9.500 9.500c2.500-1.200 5.500.4 5.500 3.200 0 2.100-1.500 3.400-3.200 3.500.1 1.800-1.500 3.300-3.500 3.200-2.900-.1-4.300-3-3-5.500L36 41.500z", "cream") + f("M13 13c9-7.500 24-4.500 30.500 5 5 7.500 3.500 17-2 22.500-5 4.500-13.500 4.500-21-1C10 32 4.500 20.500 13 13z", "brown") + f("M16 15c8-5.500 20-3 25 4.500 3.500 5.500 3 11.500 0 15.500C31 36 14 28 16 15z", "honey", 'opacity=".55"') + hi("M15.500 24c-1-4 .5-7 4-9") + '<circle cx="30" cy="19" r="1.500" fill="#8F5327" opacity=".6"/><circle cx="36" cy="27" r="1.500" fill="#8F5327" opacity=".6"/><circle cx="25" cy="28" r="1.500" fill="#8F5327" opacity=".6"/>',
 "hal": SH + f("M47 31l13-11c-2.500 7.500-2.500 15 0 23z", "coral") + f("M5 32c8-13 22-18.500 35-14 6 2.200 10 7 13 13-3 7-7.500 12-13.500 14.500C27 50 13 45 5 32z", "coral") + f("M24 18c4-7 11-9 17-7-1 4-2 6-3 7.500z", "peach") + f("M6 33c6 6 16 9 27 8.500 7-.4 12-2.500 18-7.500-3 6-7 10-12 12-12 4-25 0-33-13z", "cream", 'opacity=".75"') + '<circle cx="17" cy="28" r="3.200" fill="#fff"/><circle cx="17.300" cy="28.200" r="1.600" fill="#3A2420"/>' + hi("M26 24c3 4 3 10 0 14M34 23c3 5 3 10 0 14.500", 2, .55) + hi("M21 21c4-2.400 8-3.200 12-2.800", 2.400),
 "tojas": SH + f("M10 30c-3-9 5-13 11-12 3-8 14-9 19-2 8-2 15 4 14 12 5 6 2 15-6 16-4 8-15 10-21 4-8 4-17 0-17-7-3-3-3-8 0-11z", "white") + c(31, 32, 10.500, "honey") + hi("M16 29c0-4 2-6 5-6.500", 2.600, .95) + '<path d="M14 43c3 4 7 5 12 4" stroke="#C9B98D" stroke-width="2" fill="none" stroke-linecap="round" opacity=".6"/>',
 "teszta": SH + "".join(f'<path d="{d}" stroke="url(#honey)" stroke-width="3.600" fill="none" stroke-linecap="round"/>' for d in ("M13 31c0-11 9-16 19-16s19 5 19 16", "M19 31c0-8 6-11.500 13-11.500S45 23 45 31", "M25 31c0-5 3-7 7-7s7 2 7 7", "M16 24c8 5 24 5 32 0")) + c(25, 20, 4.400, "red") + f("M36 17c1-6 6-8 11-7-1 5-5 8-11 7z", "leaf") + bowl("rose"),
 "kenyer": SH + f("M12 25c-6-2-5-14 5-15h30c10 1 11 13 5 15v25c0 3-2 5-5 5H17c-3 0-5-2-5-5z", "brown") + f("M16.500 24c-5-2-4-9.500 2-10h27c6 .5 7 8 2 10v24c0 1.800-1 3-3 3h-25c-2 0-3-1.200-3-3z", "cream") + f("M20 30c4-8 18-11 24-4 4 6-1 17-12 18-9 .6-15-7-12-14z", "leaf") + e(33, 34, 6.500, 5.800, "white") + c(33, 34, 3.600, "honey") + hi("M20 20c1-1.500 3-2 5-2", 2.200),
 "tejtermek": SH + f("M15 20h34l-4 32c-.4 2.800-2 4-4.500 4h-17c-2.500 0-4.100-1.200-4.500-4z", "white") + f("M16.500 32h31l-1.800 14h-27.400z", "mint") + e(32, 20, 19, 6, "cream") + f("M20 20c3-7 8-4 11-9 2 5 11 3 13 9-6 3-18 3-24 0z", "white") + c(26, 16.500, 3.600, "berry") + c(37, 17.500, 3.600, "red") + hi("M20 27l1.500 13", 2.600, .9),
 "gyumolcs": SH + f("M32 21c7-5.500 22-3 22 13 0 11-7 22-14 22-3 0-5-1.500-8-1.500S27 56 24 56c-7 0-14-11-14-22 0-16 15-18.500 22-13z", "red") + '<path d="M32 21c-.5-5 0-8 2.500-11" stroke="#8F5327" stroke-width="3" fill="none" stroke-linecap="round"/>' + f("M35 15c2-7 9-9 15-7-2 6.500-8 9-15 7z", "leaf") + hi("M16 33c0-5 2.500-8 6.500-9", 3),
 "leves": SH + e(32, 30, 25, 8, "cream") + e(32, 30, 21.500, 6.200, "honey") + e(32, 30, 21.500, 6.200, "peach", 'opacity=".5"') + c(24, 29, 3.300, "coral") + c(40, 30, 3.300, "coral") + f("M28 29c1-4 5-5.500 9-5-1 4-5 6-9 5z", "leaf") + bowl("mint") + hi("M24 19c-3-3 3-5 0-9M32 17c-3-3 3-5 0-9M40 19c-3-3 3-5 0-9", 2.400, .7),
 "magvak": SH + "".join(f'<g transform="rotate({r} {x} {y})">' + f(f"M{x} {y-13}c8 5 9.500 15 5 21.500-2.500 3.600-7.500 3.600-10 0C{x-9.5} {y+2} {x-8} {y-8} {x} {y-13}z", "brown") + hi(f"M{x} {y-7}c-2 4-2.500 8-1.500 12", 1.800, .55) + "</g>" for r, x, y in ((-28, 21, 38), (24, 43, 38), (4, 32, 27))) + f("M27 47c2-5 10-5 12 0 1 5-3 8-6 8s-7-3-6-8z", "honey"),
 "ital": SH + '<path d="M44 29h5c9 0 9 15 0 16h-6" stroke="url(#cream)" stroke-width="4.200" fill="none" stroke-linecap="round"/>' + f("M11 23h34v21c0 7-5 12-12 12H23c-7 0-12-5-12-12z", "mint") + e(28, 23, 17, 5, "cream") + e(28, 23, 13.500, 3.400, "brown") + hi("M16 32v10", 2.800, .85) + hi("M22 14c-3-3 3-4 0-8M32 14c-3-3 3-4 0-8", 2.400, .7),
 "tanyer": SH + e(32, 36, 26, 18, "white") + e(32, 35, 18.500, 12, "cream") + f("M18 35c1-8 9-10 14-6 1 6-3 11-9 11-3 0-5-2-5-5z", "green") + e(38, 33, 8, 6, "coral") + e(34, 41, 8, 3.800, "honey") + hi("M10 34c1.500-6 6-10 12-12", 2.400, .95),
}
DOT = '<circle cx="%s" cy="%s" r="%s" fill="#8F5327" opacity=".45"/>'
ART.update({  # the pantry's own food groups
 "zoldseg": SH + f("M43 19c5 3 6 9 2 14L21 55c-5 3-11-3-8-8l17-25c3-5 8-6 13-3z", "coral") + f("M41 21c-5-6-4-13 1-17 5 5 6 11 3 17z", "green") + f("M43 23c1-8 7-13 16-12-1 8-7 13-15 14z", "leaf") + hi("M34 27l5 5M27 36l4 4M22 43l3 3", 2.200, .6),
 "sajt": SH + f("M7 35L43 12c8 3 13 10 14 20v3z", "cream") + f("M7 35h50v16c0 3-2 5-5 5H12c-3 0-5-2-5-5z", "honey") + DOT % (19, 45, 4.500) + DOT % (34, 49, 3.200) + DOT % (45, 42, 4) + hi("M18 31l24-15", 2.400, .9),
 "huvelyes": SH + f("M6 38C18 16 43 8 59 17 57 40 32 58 11 51c-5-2-7-8-5-13z", "green") + f("M11 40C22 23 41 15 54 20 49 36 31 50 14 47c-4-1-5-4-3-7z", "leaf") + c(22, 40, 5.500, "green") + c(33, 34, 6, "green") + c(44, 26.500, 5, "green"),
 "gabona": SH + '<path d="M32 57V16" stroke="url(#brown)" stroke-width="3" stroke-linecap="round"/>' + "".join(f'<g transform="rotate({r} {x} {y})">' + e(x, y, 4.600, 8.500, "honey") + hi(f"M{x-1.5} {y-4}v5", 1.600, .7) + "</g>" for r, x, y in ((0, 32, 13), (-38, 23, 22), (38, 41, 22), (-38, 22, 33), (38, 42, 33), (-38, 22, 44), (38, 42, 44))),
 "olaj": SH + f("M26 12h12v9c0 5 9 8 9 17v14c0 3-2 5-5 5H22c-3 0-5-2-5-5V38c0-9 9-12 9-17z", "leaf") + f("M25 6h14v8H25z", "brown") + f("M17 38h30v12H17z", "cream") + e(32, 44, 4, 4.800, "green") + hi("M23 34c1-4 4-6 6-9", 2.400, .85),
 "fuszer": SH + f("M16 22h32l-2 30c0 3-2 5-5 5H23c-3 0-5-2-5-5z", "red") + f("M18 22c-2-9 4-16 14-16s16 7 14 16z", "white") + DOT % (27, 13, 1.700) + DOT % (33, 11, 1.700) + DOT % (38, 14, 1.700) + f("M17 31h30l-1 14H18z", "cream") + f("M27 41c0-5 5-9 11-8 0 6-5 9-11 8z", "coral") + hi("M21 25v4", 2.200, .8),
 "csoki": SH + '<g transform="rotate(12 32 32)">' + f("M16 8h32c2 0 3 1 3 3v26H13V11c0-2 1-3 3-3z", "brown") + hi("M16 22h32M32 10v25", 1.800, .4) + f("M11 33l5-3 5 3 5-3 6 3 6-3 5 3 5-3 5 3v20c0 2-1 3-3 3H14c-2 0-3-1-3-3z", "rose") + f("M11 41h42v7H11z", "white") + "</g>",
})
def svg(body):
    used = [g for g in G if f"url(#{g})" in body]
    defs = "".join(f'<linearGradient id="{g}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{G[g][0]}"/><stop offset="1" stop-color="{G[g][1]}"/></linearGradient>' for g in used)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><defs>{defs}</defs>{body}</svg>\n'
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
for name, body in ART.items():
    d = OUT / f"food-{name}.imageset"; d.mkdir(exist_ok=True)
    (d / f"food-{name}.svg").write_text(svg(body))
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"food-{name}.svg", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}, "properties": {"preserves-vector-representation": True}}, indent=2) + "\n")
print(len(ART), "drawings")
