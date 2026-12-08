import glob
names=sorted(glob.glob("ikon-*.svg"))
def inline(p,W):
    return open(p).read().replace('<svg ',f'<svg style="width:{W}px;height:{W}px;flex:none" ',1)
tiles="".join(f'<div class="tile">{inline(n,120)}<span>{n[5:-4]}</span></div>' for n in names)
rows="".join(f'<div class="row">{inline(n,34)}<span>{n[5:-4]}</span></div>' for n in names)
ex=[("Edzes/kaja-edzes-bolt","edzes-bolt","aktív energia"),("Edzes/kaja-edzes-timer","edzes-timer","idő"),("Edzes/kaja-edzes-run","edzes-run","futás"),("Edzes/kaja-edzes-dumbbell","edzes-dumbbell","erősítés"),("Kaja/kaja-alcohol","alcohol","alkohol"),("Kaja/kaja-search-recipe","search-recipe","recept"),("Kaja/kaja-search-pantry","search-pantry","kamra"),("Kaja/kaja-meal-drink","meal-drink","ital"),("Kaja/kaja-water","water","víz")]
base="../../../../../../ios/Boop/Assets.xcassets/"
exr="".join(f'<div class="row">{inline(base+d+".imageset/"+f+".svg",34)}<span>{h} — már megvan</span></div>' for d,f,h in ex)
css='''body{margin:0;background:#202125;color:#f2f2f4;font-family:-apple-system,BlinkMacSystemFont,sans-serif}main{max-width:1000px;margin:0 auto;padding:32px 20px 60px}
h1{font-size:26px;margin:0 0 6px}p{color:#8b8b93;margin:0 0 24px}h2{font-size:19px;margin:36px 0 12px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:14px}
.tile{display:flex;flex-direction:column;align-items:center;gap:6px;padding:16px 8px;border-radius:22px;font-size:13px;color:#c9c9cf;text-align:center;background:linear-gradient(180deg,rgba(255,255,255,.11),rgba(255,255,255,.04));border:1.2px solid rgba(255,255,255,.18);box-shadow:0 0 14px rgba(217,217,217,.16),0 6px 10px rgba(0,0,0,.45)}
.rows{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:8px}
.row{display:flex;align-items:center;gap:12px;padding:10px 14px;border-radius:18px;font-weight:600;background:linear-gradient(180deg,rgba(255,255,255,.11),rgba(255,255,255,.04));border:1.2px solid rgba(255,255,255,.18)}'''
html=f'''<!DOCTYPE html><html lang="hu"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Boop – 3D ikonok a többi oldalra</title><style>{css}</style></head><body><main><h1>3D ikonok a többi oldalra</h1><p>{len(names)} új ikon (Ma, alvás, terhelés, regeneráció, test, napló, rögzítés, sport). Fent nagyban, lent 34 pontban, ahogy a sorokban állnak.</p>
<div class="grid">{tiles}</div><h2>34 pontban</h2><div class="rows">{rows}</div><h2>Ezeket nem rajzoltuk újra — a meglévőt használjuk</h2><div class="rows">{exr}</div></main></body></html>'''
open("nem-kaja-galeria.html","w").write(html); print("ok", len(html))
