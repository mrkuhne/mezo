import math, sys, os
OUT = sys.argv[1]
def rg(i, c, cx="35%", cy="30%", r="80%"):
    st = "".join(f'<stop offset="{o}" stop-color="{col}"/>' for o, col in zip([0, .35, .8, 1][:len(c)] if len(c)==4 else [0,.5,1], c))
    return f'<radialGradient id="P{i}" cx="{cx}" cy="{cy}" r="{r}">{st}</radialGradient>'
def lg(i, c, x1=0, y1=0, x2=0, y2=1):
    n = len(c); st = "".join(f'<stop offset="{k/(n-1):.2f}" stop-color="{col}"/>' for k, col in enumerate(c))
    return f'<linearGradient id="P{i}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{st}</linearGradient>'
COMMON = ('<radialGradient id="Pshadow"><stop offset="0" stop-color="#000" stop-opacity=".5"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient>'
          '<linearGradient id="Pgloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>')
def sh(rx=32, ry=6, cx=60, cy=108): return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="url(#Pshadow)"/>'
def dot(x, y, r=3): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity=".9"/>'
G = 'fill="url(#Pgloss)"'
LAV = ["#ece6ff", "#b39eff", "#6c53cc", "#4a3696"]
GOLD = ["#fffbe6", "#ffe08a", "#e9b440"]
icons = {}

icons["sleep"] = (rg("moon", GOLD, "30%", "30%") + rg("cloud", LAV, "35%", "25%"), sh(36),
 '<path d="M66 14 A28 28 0 1 0 90 58 A22 22 0 1 1 66 14 Z" fill="url(#Pmoon)" stroke="#ffe08a" stroke-width="1.5"/>'
 f'<path d="M48 22 C38 30 34 44 38 56 C40 60 43 60 43 55 C42 44 45 34 52 26 C54 23 51 20 48 22 Z" {G} opacity=".8"/>'
 '<path d="M30 98 H90 A15 15 0 0 0 93 68 A19 19 0 0 0 59 58 A17 17 0 0 0 31 70 A14 14 0 0 0 30 98 Z" fill="url(#Pcloud)" stroke="#d7ccff" stroke-opacity=".5" stroke-width="1.2"/>'
 f'<ellipse cx="50" cy="70" rx="14" ry="6" {G} opacity=".75"/>' + dot(36, 80))

icons["deep-sleep"] = (rg("moon", ["#d7ccff", "#8c78f5", "#4b3bc0", "#2a1f7a"], "30%", "30%") + lg("wave", ["#6c8cff", "#2d3fa8", "#1a2266"]), sh(40),
 '<path d="M64 12 A30 30 0 1 0 94 60 A24 24 0 1 1 64 12 Z" fill="url(#Pmoon)" stroke="#b39eff" stroke-width="1.5"/>'
 f'<path d="M46 20 C35 30 31 46 36 60 C38 64 41 63 41 58 C40 46 43 34 51 25 C53 22 49 18 46 20 Z" {G} opacity=".8"/>'
 '<path d="M10 80 Q25 70 40 80 T70 80 T100 80 Q106 76 110 76 V98 Q104 102 100 100 Q85 92 70 100 T40 100 T10 100 Z" fill="url(#Pwave)" stroke="#9fb0ff" stroke-opacity=".5" stroke-width="1.2"/>'
 '<path d="M14 82 Q27 74 40 82" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>' + dot(34, 54))

HEART = "M60 100 C20 74 10 52 18 36 C26 20 50 17 60 34 C70 17 94 20 102 36 C110 52 100 74 60 100 Z"
icons["hrv"] = (rg("body", ["#d6fbe4", "#45d496", "#14946a", "#0b5c41"], "32%", "28%"), sh(34),
 f'<path d="{HEART}" fill="url(#Pbody)" stroke="#8ce6a8" stroke-opacity=".6" stroke-width="1.5"/>'
 f'<path d="M26 40 C30 30 42 28 48 34 C40 34 32 40 30 50 C29 54 25 50 26 40 Z" {G} opacity=".85"/>'
 '<path d="M22 62 Q32 44 42 62 T62 62 T82 62 T100 60" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" stroke-linejoin="round" opacity=".95"/>' + dot(30, 56, 2.6))

icons["heart-rate"] = (rg("body", ["#ffd6d0", "#ff5a52", "#c4161f", "#7d0a12"], "32%", "28%"), sh(34),
 f'<path d="{HEART}" fill="url(#Pbody)" stroke="#ff9a92" stroke-opacity=".6" stroke-width="1.5"/>'
 f'<path d="M26 40 C30 30 42 28 48 34 C40 34 32 40 30 52 C29 56 25 52 26 40 Z" {G} opacity=".9"/>'
 '<ellipse cx="74" cy="80" rx="10" ry="4" fill="#ffb3ad" opacity=".4" transform="rotate(-30 74 80)"/>' + dot(34, 58))

icons["steps"] = (rg("foot", ["#d4ecff", "#4aa8f2", "#1d5fb8", "#123d7a"], "35%", "30%"), sh(44, 6, 60, 108),
 '<g transform="rotate(-14 42 76)"><ellipse cx="42" cy="66" rx="13" ry="20" fill="url(#Pfoot)"/><ellipse cx="42" cy="96" rx="10" ry="9" fill="url(#Pfoot)"/>'
 f'<ellipse cx="37" cy="58" rx="5" ry="9" {G} opacity=".8"/></g>'
 '<g transform="rotate(14 80 46)"><ellipse cx="80" cy="36" rx="13" ry="20" fill="url(#Pfoot)"/><ellipse cx="80" cy="66" rx="10" ry="9" fill="url(#Pfoot)"/>'
 f'<ellipse cx="75" cy="28" rx="5" ry="9" {G} opacity=".8"/></g>' + dot(38, 94, 2.4))

icons["load"] = (rg("body", ["#ffe0b8", "#fa8521", "#b8500d", "#6e2c05"], "34%", "30%"), sh(38),
 '<path d="M36 60 C30 42 32 22 48 20 H72 C88 22 90 42 84 60" fill="none" stroke="#8a3c08" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/>'
 '<path d="M36 60 C30 42 32 22 48 20 H72 C88 22 90 42 84 60" fill="none" stroke="#f59a45" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>'
 '<path d="M36 40 C36 28 40 23 48 22" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="3" stroke-linecap="round"/>'
 '<path d="M24 72 A36 34 0 1 1 96 72 C96 88 90 98 82 102 H38 C30 98 24 88 24 72 Z" fill="url(#Pbody)" stroke="#ffb066" stroke-opacity=".5" stroke-width="1.2"/>'
 f'<path d="M34 64 C36 54 44 46 54 45 C47 51 42 60 41 72 C40 78 33 75 34 64 Z" {G} opacity=".85"/>' + dot(38, 84))

icons["recovery"] = (lg("shell", ["#5d6570", "#2f343c", "#17191d"]) + lg("cell", ["#c8f7da", "#2fcb8a", "#0f7a52"]), sh(46, 6, 58, 106),
 '<rect x="12" y="34" width="86" height="56" rx="14" fill="url(#Pshell)" stroke="#9aa4b0" stroke-opacity=".7" stroke-width="2"/>'
 '<rect x="98" y="50" width="11" height="24" rx="4" fill="#4d545e"/>'
 '<rect x="20" y="42" width="21" height="40" rx="6" fill="url(#Pcell)"/><rect x="45" y="42" width="21" height="40" rx="6" fill="url(#Pcell)"/><rect x="70" y="42" width="21" height="40" rx="6" fill="url(#Pcell)"/>'
 f'<rect x="20" y="42" width="71" height="14" rx="6" {G} opacity=".55"/>'
 f'<path d="M18 46 C18 40 22 38 28 38 H50 C34 40 24 44 20 54 Z" {G} opacity=".5"/>' + dot(26, 72, 2.6))

icons["weight"] = (lg("top", ["#ffffff", "#d3dae2", "#8f9aa8"]) + lg("base", ["#8f9aa8", "#555e6a"]) + lg("dial", ["#3a414c", "#14171c"]), sh(46, 6, 60, 107),
 '<rect x="14" y="40" width="92" height="62" rx="20" fill="url(#Pbase)"/>'
 '<rect x="14" y="30" width="92" height="66" rx="20" fill="url(#Ptop)" stroke="#fff" stroke-opacity=".7" stroke-width="1.5"/>'
 '<rect x="38" y="40" width="44" height="22" rx="10" fill="url(#Pdial)"/>'
 '<path d="M60 58 L68 46" stroke="#fa8521" stroke-width="4" stroke-linecap="round"/><circle cx="60" cy="58" r="3" fill="#fa8521"/>'
 '<rect x="30" y="72" width="22" height="16" rx="7" fill="#c3cbd4"/><rect x="68" y="72" width="22" height="16" rx="7" fill="#c3cbd4"/>'
 f'<path d="M22 50 C22 40 28 35 38 34 C30 40 27 46 26 56 Z" {G} opacity=".8"/>' + dot(24, 64, 2.6))

icons["body-fat"] = (rg("case", ["#fff3bf", "#fab833", "#c27e0a", "#7a4c04"], "34%", "30%") + lg("tape", ["#fffdf2", "#f2e3b0", "#c9b06a"]), sh(40, 6, 62, 108),
 '<path d="M74 80 L108 84 Q112 85 111 89 L110 96 Q109 99 105 99 L70 96 Z" fill="url(#Ptape)" stroke="#b89a4a" stroke-width="1"/>'
 '<path d="M84 84 L83 92 M92 85 L91 93 M100 86 L99 92" stroke="#5c4410" stroke-width="2.4" stroke-linecap="round"/>'
 '<circle cx="52" cy="60" r="38" fill="url(#Pcase)" stroke="#ffd36b" stroke-opacity=".6" stroke-width="1.5"/>'
 '<circle cx="52" cy="60" r="15" fill="#a86a08" opacity=".55"/><circle cx="52" cy="60" r="9" fill="#ffe08a"/>'
 f'<path d="M24 52 C26 38 38 26 52 24 C42 32 34 42 31 58 C30 64 23 62 24 52 Z" {G} opacity=".85"/>' + dot(30, 72))

icons["caffeine"] = (rg("bean", ["#f2c9a0", "#a0592a", "#5e2e12", "#36180a"], "32%", "28%"), sh(32),
 '<g transform="rotate(-28 60 60)"><ellipse cx="60" cy="60" rx="30" ry="42" fill="url(#Pbean)" stroke="#c98a5a" stroke-opacity=".5" stroke-width="1.2"/>'
 '<path d="M58 20 C70 38 50 60 62 80 C66 88 64 96 60 100" fill="none" stroke="#2a1206" stroke-width="6" stroke-linecap="round"/>'
 f'<path d="M38 44 C40 32 46 24 54 21 C48 32 45 44 45 58 C44 64 37 60 38 44 Z" {G} opacity=".8"/></g>' + dot(40, 70))

icons["supplements"] = (lg("a", ["#ffffff", "#e6e9ee", "#a9b2bd"]) + lg("b", ["#ffd0a8", "#ff7a3c", "#b83d0e"]), sh(40),
 '<g transform="rotate(-38 60 62)"><path d="M60 44 H40 A18 18 0 0 0 40 80 H60 Z" fill="url(#Pa)"/>'
 '<path d="M60 44 H80 A18 18 0 0 1 80 80 H60 Z" fill="url(#Pb)"/>'
 '<path d="M40 44 H80 A18 18 0 0 1 80 80 H40 A18 18 0 0 1 40 44 Z" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="1.2"/>'
 f'<rect x="30" y="48" width="58" height="10" rx="5" {G} opacity=".8"/></g>' + dot(40, 78, 2.6))

icons["checkin"] = (lg("board", ["#f7dcae", "#c98f4e", "#7e5226"]) + lg("clip", ["#ffffff", "#b9c2cc", "#6d7784"]), sh(36),
 '<rect x="24" y="20" width="72" height="86" rx="12" fill="url(#Pboard)"/>'
 '<rect x="33" y="32" width="54" height="66" rx="6" fill="#fbfbf8"/>'
 '<rect x="44" y="13" width="32" height="15" rx="6" fill="url(#Pclip)" stroke="#fff" stroke-opacity=".6"/>'
 '<path d="M44 66 L56 78 L78 50" fill="none" stroke="#21b880" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>'
 f'<path d="M28 40 C28 30 32 25 40 24 C34 32 32 40 32 54 Z" {G} opacity=".7"/>' + dot(28, 64, 2.6))

icons["journal"] = (lg("cover", ["#8ff0e6", "#26ab9e", "#0f5e57"], 0, 0, 1, 1), sh(36),
 '<rect x="86" y="22" width="12" height="80" rx="4" fill="#f1ede3"/>'
 '<path d="M90 28 V96 M94 28 V96" stroke="#c9c2b0" stroke-width="1.5"/>'
 '<rect x="22" y="16" width="70" height="90" rx="10" fill="url(#Pcover)" stroke="#9ff5ec" stroke-opacity=".5" stroke-width="1.2"/>'
 '<rect x="22" y="16" width="14" height="90" rx="6" fill="#0b4a44" opacity=".45"/>'
 '<rect x="46" y="34" width="34" height="14" rx="5" fill="#fff" opacity=".85"/>'
 '<path d="M68 100 V114 L74 108 L80 114 V100 Z" fill="#ff5a52"/>'
 f'<path d="M40 22 H70 C56 24 46 30 42 44 Z" {G} opacity=".7"/>' + dot(44, 60, 2.6))

def sun(name, sunc, band1, band2, extra):
    icons[name] = (rg("sun", sunc, "50%", "80%", "90%") + lg("band", band1, 0, 0, 1, 0), sh(44, 5, 60, 108),
     extra + '<path d="M24 76 A36 36 0 0 1 96 76 Z" fill="url(#Psun)"/>'
     f'<path d="M34 66 C38 54 48 46 58 44 C50 50 44 58 41 68 Z" {G} opacity=".8"/>'
     '<rect x="10" y="76" width="100" height="11" rx="5.5" fill="url(#Pband)"/>'
     f'<rect x="26" y="92" width="68" height="8" rx="4" fill="{band2}"/>' + dot(42, 72, 2.4))
sun("evening", ["#fff2c2", "#ff9a3c", "#d9462b", "#9c2a1e"], ["#9a84ff", "#6c53cc", "#9a84ff"], "#4a3696",
    '<polygon points="96,22 98.4,27.8 104.6,28.3 99.9,32.3 101.3,38.4 96,35.2 90.7,38.4 92.1,32.3 87.4,28.3 93.6,27.8" fill="#ffe08a"/>')
sun("morning", ["#fffbe6", "#ffd84a", "#fa9a21", "#c4600a"], ["#9fe0ff", "#4aa8f2", "#9fe0ff"], "#2d7fd0",
    '<path d="M60 18 V30 M28 34 L36 42 M92 34 L84 42 M14 60 H24 M96 60 H106" stroke="#ffd84a" stroke-width="6" stroke-linecap="round"/>')

icons["photo"] = (lg("body", ["#6b737e", "#30353d", "#15181c"]) + rg("ring", ["#ffffff", "#c3cbd4", "#7d8794", "#4b535e"], "35%", "30%") + rg("lens", ["#9cc4ff", "#2e57b8", "#0b1530", "#03050b"], "38%", "35%"), sh(46, 6, 60, 106),
 '<rect x="40" y="26" width="30" height="16" rx="5" fill="#3a4049"/>'
 '<rect x="12" y="36" width="96" height="64" rx="15" fill="url(#Pbody)" stroke="#a6afba" stroke-opacity=".6" stroke-width="1.5"/>'
 '<rect x="84" y="45" width="14" height="8" rx="3" fill="#fff6d6"/>'
 '<circle cx="58" cy="68" r="24" fill="url(#Pring)"/><circle cx="58" cy="68" r="15" fill="url(#Plens)"/>'
 '<circle cx="52" cy="62" r="4" fill="#fff" opacity=".85"/>'
 f'<path d="M18 52 C18 44 22 41 30 40 H44 C30 43 22 48 20 60 Z" {G} opacity=".6"/>')

icons["text"] = (lg("body", ["#fff1b0", "#fab833", "#b47608"]) + lg("wood", ["#f7dfb8", "#d9a86a"]) + lg("fer", ["#ffffff", "#aab3be", "#66707c"]), sh(38, 6, 56, 108),
 '<g transform="rotate(-45 60 60)"><polygon points="10,60 32,49 32,71" fill="url(#Pwood)"/><polygon points="10,60 18,56 18,64" fill="#2b2b30"/>'
 '<rect x="32" y="49" width="58" height="22" fill="url(#Pbody)"/><rect x="90" y="48" width="9" height="24" fill="url(#Pfer)"/>'
 '<path d="M99 48 H104 A8 12 0 0 1 104 72 H99 Z" fill="#ff8fa3"/>'
 f'<rect x="32" y="51" width="58" height="7" {G} opacity=".8"/></g>' + dot(70, 40, 2.4))

icons["chat"] = (rg("body", ["#dfe6ff", "#7d97f5", "#3a4fc4", "#22308a"], "32%", "28%"), sh(38),
 '<path d="M40 18 H80 A26 26 0 0 1 106 44 V56 A26 26 0 0 1 80 82 H56 L30 102 L35 80 A26 26 0 0 1 14 56 V44 A26 26 0 0 1 40 18 Z" fill="url(#Pbody)" stroke="#b9c7ff" stroke-opacity=".6" stroke-width="1.5"/>'
 '<circle cx="40" cy="51" r="6.5" fill="#fff"/><circle cx="60" cy="51" r="6.5" fill="#fff"/><circle cx="80" cy="51" r="6.5" fill="#fff"/>'
 f'<path d="M24 40 C26 30 34 24 44 23 H60 C42 26 32 32 28 46 Z" {G} opacity=".8"/>' + dot(26, 64, 2.6))

bars = "".join(f'<rect x="{x}" y="36" width="{w}" height="44" rx="1" fill="#1d2027"/>' for x, w in [(24,5),(33,3),(40,7),(51,3),(58,5),(67,3),(74,7),(85,3),(92,5)])
icons["barcode"] = (lg("card", ["#ffffff", "#e3e7ec", "#a7b0bb"]), sh(46, 6, 60, 104),
 '<rect x="14" y="26" width="92" height="66" rx="13" fill="url(#Pcard)" stroke="#fff" stroke-width="1.5"/>' + bars +
 '<rect x="6" y="52" width="108" height="12" rx="6" fill="#ff4d4d" opacity=".3"/><rect x="6" y="55.5" width="108" height="5" rx="2.5" fill="#ff4d4d"/>'
 f'<path d="M20 38 C20 31 24 29 30 29 H50 C34 31 26 34 22 46 Z" {G} opacity=".7"/>')

icons["mic"] = (lg("head", ["#ffffff", "#c2cad3", "#6e7884"], 0, 0, 1, 0) + lg("metal", ["#c9d0d8", "#6b7581"]), sh(30),
 '<path d="M28 56 C28 86 92 86 92 56" fill="none" stroke="#7d8794" stroke-width="7" stroke-linecap="round"/>'
 '<rect x="56" y="80" width="8" height="16" fill="url(#Pmetal)"/><rect x="38" y="94" width="44" height="9" rx="4.5" fill="url(#Pmetal)"/>'
 '<rect x="40" y="12" width="40" height="60" rx="20" fill="url(#Phead)" stroke="#fff" stroke-opacity=".7" stroke-width="1.5"/>'
 '<path d="M44 34 H76 M43 44 H77 M44 54 H76" stroke="#7d8794" stroke-opacity=".55" stroke-width="2.5" stroke-linecap="round"/>'
 f'<path d="M46 26 C48 19 52 16 58 15 C53 22 51 30 51 40 Z" {G} opacity=".9"/>')

icons["cycling"] = (rg("tire", ["#5a616c", "#2b3038", "#16191e"]), sh(48, 6, 60, 106),
 '<circle cx="30" cy="76" r="20" fill="none" stroke="url(#Ptire)" stroke-width="8"/><circle cx="90" cy="76" r="20" fill="none" stroke="url(#Ptire)" stroke-width="8"/>'
 '<circle cx="30" cy="76" r="4" fill="#9aa4b0"/><circle cx="90" cy="76" r="4" fill="#9aa4b0"/>'
 '<path d="M30 76 L48 46 L80 46 L90 76 M48 46 L60 76 L80 46 M60 76 H30" fill="none" stroke="#1f8f84" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"/>'
 '<path d="M30 76 L48 46 L80 46 L90 76 M48 46 L60 76 L80 46 M60 76 H30" fill="none" stroke="#5fe0d2" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"/>'
 '<path d="M45 38 L49 46 M40 37 H54 M78 34 L80 46 M72 34 H86" stroke="#2b3038" stroke-width="6" stroke-linecap="round"/>'
 '<path d="M16 66 A16 16 0 0 1 28 58" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="2.5" stroke-linecap="round"/>' + dot(56, 42, 2.4))

icons["swim"] = (rg("lens", ["#d4f1ff", "#4ab4f2", "#165fb0", "#0c3570"], "35%", "30%") + lg("wave", ["#9fe0ff", "#3a9ae8", "#1d5fb8"]), sh(46, 5, 60, 108),
 '<path d="M20 50 L10 56 M100 50 L110 56" stroke="#1f8f84" stroke-width="7" stroke-linecap="round"/>'
 '<ellipse cx="40" cy="50" rx="21" ry="16" fill="url(#Plens)" stroke="#1f8f84" stroke-width="5"/><ellipse cx="80" cy="50" rx="21" ry="16" fill="url(#Plens)" stroke="#1f8f84" stroke-width="5"/>'
 '<path d="M58 49 Q60 43 62 49" fill="none" stroke="#1f8f84" stroke-width="5" stroke-linecap="round"/>'
 f'<ellipse cx="34" cy="44" rx="9" ry="5" {G} opacity=".85"/><ellipse cx="74" cy="44" rx="9" ry="5" {G} opacity=".85"/>'
 '<path d="M10 84 Q25 74 40 84 T70 84 T100 84 Q106 81 110 80 V94 Q104 96 100 96 Q85 88 70 96 T40 96 T10 96 Z" fill="url(#Pwave)"/>'
 '<path d="M14 85 Q27 77 40 85" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>')

icons["yoga"] = (lg("roll", ["#e0d6ff", "#9a7cf5", "#5a40c0"]) + rg("end", ["#efe9ff", "#b8a4ff", "#7a5ee0"], "40%", "40%"), sh(48, 6, 60, 104),
 '<path d="M44 86 H108 L114 98 H50 Z" fill="#7a5ee0" opacity=".9"/><path d="M44 86 H108 L110 90 H46 Z" fill="#c9b8ff" opacity=".6"/>'
 '<path d="M24 42 H90 V86 H24 A12 22 0 0 1 24 42 Z" fill="url(#Proll)"/>'
 '<ellipse cx="90" cy="64" rx="12" ry="22" fill="url(#Pend)" stroke="#5a40c0" stroke-width="1.5"/>'
 '<ellipse cx="90" cy="64" rx="7" ry="13" fill="none" stroke="#5a40c0" stroke-width="2.5"/><ellipse cx="90" cy="64" rx="3" ry="5.5" fill="none" stroke="#5a40c0" stroke-width="2.5"/>'
 f'<rect x="22" y="46" width="66" height="10" rx="5" {G} opacity=".8"/>' + dot(30, 74, 2.6))

icons["ball"] = (rg("ball", ["#ffd2a6", "#fa8521", "#b8500d", "#6e2c05"], "34%", "30%"), sh(36),
 '<circle cx="60" cy="60" r="40" fill="url(#Pball)" stroke="#ffb066" stroke-opacity=".5" stroke-width="1.2"/>'
 '<path d="M60 20 V100 M20 60 H100 M34 30 C50 46 50 74 34 90 M86 30 C70 46 70 74 86 90" fill="none" stroke="#5a2306" stroke-width="3.5" stroke-linecap="round"/>'
 f'<path d="M30 48 C34 34 46 25 58 23 C48 30 40 40 37 54 C36 60 29 58 30 48 Z" {G} opacity=".85"/>' + dot(36, 70))

icons["hike"] = (lg("rock", ["#d3dde8", "#7488a0", "#38475c"]), sh(52, 6, 60, 106),
 '<polygon points="8,100 50,24 76,62 88,46 112,100" fill="url(#Prock)"/>'
 '<polygon points="50,24 62,100 112,100 88,46 76,62" fill="#000" opacity=".18"/>'
 '<polygon points="50,24 37,48 45,45 52,53 59,44 64,46" fill="#fff"/><polygon points="88,46 81,58 87,55 92,60 96,56" fill="#fff"/>'
 f'<polygon points="50,24 22,76 30,70 46,40" {G} opacity=".55"/>' + dot(44, 40, 2.4))

icons["target"] = (rg("red", ["#ffd0c8", "#ff5a4e", "#c4241c", "#7d1410"], "35%", "30%") + rg("white", ["#ffffff", "#eef1f4", "#b9c2cc"], "35%", "30%"), sh(36),
 '<circle cx="60" cy="60" r="42" fill="url(#Pred)"/><circle cx="60" cy="60" r="31" fill="url(#Pwhite)"/>'
 '<circle cx="60" cy="60" r="20" fill="url(#Pred)"/><circle cx="60" cy="60" r="9" fill="url(#Pwhite)"/>'
 f'<path d="M26 48 C30 34 42 24 56 22 C46 30 38 40 34 54 C32 60 25 58 26 48 Z" {G} opacity=".75"/>' + dot(32, 72))

teeth = []
for i in range(48):
    a = math.radians(i * 7.5 - 90)
    k = i % 6
    r = 44 if k in (0, 1, 2) else 34
    teeth.append(f"{60 + r * math.cos(a):.1f},{60 + r * math.sin(a):.1f}")
icons["gear"] = (rg("body", ["#ffffff", "#c6ced7", "#7a8592", "#4b5460"], "35%", "30%") + rg("hole", ["#14171c", "#3a414c"], "50%", "40%", "60%"), sh(38),
 f'<polygon points="{" ".join(teeth)}" fill="url(#Pbody)" stroke="#fff" stroke-opacity=".6" stroke-width="1.5" stroke-linejoin="round"/>'
 '<circle cx="60" cy="60" r="15" fill="url(#Phole)"/>'
 f'<path d="M30 50 C34 38 44 30 56 28 C46 34 40 42 37 54 C36 60 29 58 30 50 Z" {G} opacity=".8"/>' + dot(34, 70))

icons["bell"] = (rg("body", ["#fff3bf", "#fab833", "#b47608", "#6e4604"], "34%", "28%"), sh(38),
 '<circle cx="60" cy="16" r="7" fill="#e9a21c"/>'
 '<circle cx="60" cy="94" r="10" fill="#c27e0a"/>'
 '<path d="M60 18 C40 18 30 34 30 54 V72 L18 88 H102 L90 72 V54 C90 34 80 18 60 18 Z" fill="url(#Pbody)" stroke="#ffd36b" stroke-opacity=".6" stroke-width="1.5" stroke-linejoin="round"/>'
 f'<path d="M38 58 C38 40 44 28 56 24 C48 34 45 46 45 62 C45 68 38 68 38 58 Z" {G} opacity=".85"/>' + dot(40, 76))

icons["trend"] = (lg("bar", ["#c8f7da", "#2fcb8a", "#0f7a52"]) , sh(46, 6, 60, 106),
 '<rect x="16" y="70" width="22" height="32" rx="6" fill="url(#Pbar)"/><rect x="46" y="54" width="22" height="48" rx="6" fill="url(#Pbar)"/><rect x="76" y="36" width="22" height="66" rx="6" fill="url(#Pbar)"/>'
 f'<rect x="18" y="72" width="8" height="26" rx="4" {G} opacity=".6"/><rect x="48" y="56" width="8" height="42" rx="4" {G} opacity=".6"/><rect x="78" y="38" width="8" height="60" rx="4" {G} opacity=".6"/>'
 '<path d="M14 58 L40 40 L56 48 L94 18" fill="none" stroke="#ffc74d" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>'
 '<polygon points="102,12 98,30 84,18" fill="#ffc74d" stroke="#ffc74d" stroke-width="3" stroke-linejoin="round"/>')

icons["bed"] = (lg("frame", ["#e0b98a", "#a8723f", "#5e3c1c"]) + lg("blanket", ["#d7ccff", "#8c6cf2", "#4a3696"]) + lg("pillow", ["#ffffff", "#e3e7ec", "#a7b0bb"]), sh(50, 6, 60, 106),
 '<rect x="10" y="30" width="14" height="72" rx="6" fill="url(#Pframe)"/><rect x="100" y="62" width="10" height="40" rx="5" fill="url(#Pframe)"/>'
 '<rect x="20" y="66" width="86" height="22" rx="8" fill="#f1ede3"/>'
 '<rect x="26" y="50" width="30" height="18" rx="9" fill="url(#Ppillow)"/>'
 '<path d="M50 62 H98 A10 10 0 0 1 108 72 V86 A6 6 0 0 1 102 92 H50 Z" fill="url(#Pblanket)"/>'
 f'<rect x="54" y="64" width="44" height="7" rx="3.5" {G} opacity=".7"/>'
 f'<path d="M13 40 C13 34 16 32 20 32 V60 Z" {G} opacity=".6"/>' + dot(32, 55, 2.4))

icons["ecg"] = (lg("case", ["#6b737e", "#30353d", "#15181c"]) + lg("screen", ["#14302a", "#081612"]), sh(46, 6, 60, 106),
 '<rect x="12" y="24" width="96" height="74" rx="18" fill="url(#Pcase)" stroke="#a6afba" stroke-opacity=".6" stroke-width="1.5"/>'
 '<rect x="22" y="34" width="76" height="54" rx="10" fill="url(#Pscreen)"/>'
 '<path d="M26 64 H42 L48 52 L56 78 L64 44 L70 64 H94" fill="none" stroke="#ff4d5e" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>'
 '<path d="M26 64 H42 L48 52 L56 78 L64 44 L70 64 H94" fill="none" stroke="#ffb3ba" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>'
 f'<path d="M18 40 C18 32 22 29 30 28 H52 C34 31 24 36 21 48 Z" {G} opacity=".55"/>')

icons["question"] = (rg("ball", ["#e6edf7", "#8fa4c4", "#4f6587", "#2d3c55"], "34%", "30%"), sh(36),
 '<circle cx="60" cy="60" r="40" fill="url(#Pball)" stroke="#c9d6e8" stroke-opacity=".5" stroke-width="1.2"/>'
 '<path d="M47 48 C47 33 73 33 73 48 C73 58 60 58 60 70" fill="none" stroke="#fff" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/>'
 '<circle cx="60" cy="86" r="6.5" fill="#fff"/>'
 f'<path d="M30 48 C34 34 46 25 58 23 C48 30 40 40 37 54 C36 60 29 58 30 48 Z" {G} opacity=".6"/>')

icons["sleep-time"] = (rg("face", ["#ffffff", "#eef1f4", "#c3cbd4", "#8f9aa8"], "35%", "30%") + rg("moon", GOLD, "30%", "30%"), sh(38),
 '<circle cx="56" cy="64" r="38" fill="#6c53cc"/><circle cx="56" cy="64" r="32" fill="url(#Pface)"/>'
 '<path d="M56 64 V42 M56 64 L70 72" stroke="#3a2b9e" stroke-width="5.5" stroke-linecap="round"/><circle cx="56" cy="64" r="4" fill="#3a2b9e"/>'
 f'<path d="M30 54 C34 42 42 36 50 34 C44 42 40 50 38 62 Z" {G} opacity=".7"/>'
 '<path d="M96 12 A18 18 0 1 0 110 40 A14 14 0 1 1 96 12 Z" fill="url(#Pmoon)" stroke="#ffe08a" stroke-width="1.5"/>')

for name, (defs, shadow, body) in icons.items():
    p = f"ikon-{name}-"
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="120" height="120">\n  <defs>{COMMON}{defs}</defs>\n  '
           + shadow + "\n  " + body + "\n</svg>\n")
    svg = svg.replace('id="P', f'id="{p}').replace('url(#P', f'url(#{p}')
    open(os.path.join(OUT, f"ikon-{name}.svg"), "w").write(svg)
print(len(icons))
