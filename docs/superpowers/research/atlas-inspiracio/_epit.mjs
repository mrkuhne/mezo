// Builds tabla.html (the owner's picture board) from _jeloltek.json.
// Run: node docs/superpowers/research/atlas-inspiracio/_epit.mjs
// Pictures are hotlinked from their owners (Dribbble CDN, App Store, Pinterest); nothing is copied into the repo.
import fs from 'node:fs';

const here = new URL('.', import.meta.url);
const data = JSON.parse(fs.readFileSync(new URL('_jeloltek.json', here), 'utf8'));
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

const SECTIONS = [
  {
    d: 'fc', n: '1', name: 'Fluid canvas', hu: 'folyó vászon',
    mi: 'Az adat nem dobozban ül, hanem közvetlenül a lapon: görbe, idővonal, útvonal, amit a szem megszakítás nélkül végig tud követni. A szakmában nincs rá egységes név (hívják „kártya nélküli” elrendezésnek is). A mozgás oldaláról az Apple „folyékony felület” elvei tartoznak ide: minden azonnal reagál, bármikor megszakítható, és rugószerűen áll meg.',
    atlas: 'Arra, ami időben folytonos: a Rutin hetei és görbéje, az Idővonal, a Test trendjei, az Edzés heti terhelése. Ez a mostani kompozíciós rendszered 5. eleme, és ez illik a legjobban a papír + szintvonal + vékony gyűrű világhoz.',
    at: ['Hajszálvékony elválasztóvonal doboz helyett.', 'Egy főszereplő görbe és mellette egy nagy szám; minden más halk.', 'A mérő a lap széléből nő ki (ív, vonalzó, ösvény), nem kártyában ül.', 'Szintvonal és grafit csak háttérnek: az adat mindig éles, a háttér mindig halvány.'],
    ne: ['Keret nélkül nem látszik, mi koppintható: minden sor kapjon lenyomott állapotot és elég nagy érintési területet.', 'Díszes háttér fölött a görbe és a szám nem veszhet el: a háttér erőssége legyen felülről korlátos.', 'A legnagyobb betűméretnél is tördelődjön szépen; a keret nélküli lap ilyenkor esik szét a legkönnyebben.'],
  },
  {
    d: 'ob', n: '2', name: 'Organic bento', hu: 'organikus rekeszek',
    mi: 'Különböző méretű csempék egy csoportban, mint egy bentó doboz rekeszei, de nem szigorú rácsban: a sarkok egyenetlenek, a csempék egymás felé hajolnak, kerek, pirula és lekerekített négyzet formák keverednek. A sima bentó 2022–24-ben volt nagy divat, és sokak szerint túl van a csúcsán; az „organikus” változatra nincs bevett szakszó, ezért kevés a megjelent példa, a tervezői koncepciók járnak elöl.',
    atlas: 'Összetartozó, de nem egyforma fontos kis adatokra: Szokások (reggeli és esti lánc), a Kaja makrói, a Test mérései. Ez a kompozíciós rendszered 4. eleme.',
    at: ['A fontosabb (ami most soron van) kapja a nagyobb csempét.', 'A rajz a csempe része, nem ráragasztott matrica.', 'Kör, pirula és lekerekített négyzet keverése; a szomszéd felé kisebb a lekerekítés.', 'Telefonon egy csoportban legfeljebb két-három csempe.'],
    ne: ['Telefonon a nagy bentó úgyis egy oszloppá esik szét: sok csempe itt csak zajt ad.', 'A felolvasó sorrendje kövesse azt, amit a szem lát; a látványos elrendezés ezt könnyen elrontja.', 'Nagy betűméretnél a csempék kerüljenek egymás alá, ne vágódjon le a szöveg.', 'Ha minden csempe, semmi sem kiemelt.'],
  },
  {
    d: 'im', n: '3', name: 'Immersive interface', hu: 'magával ragadó felület',
    mi: 'A képernyő nem dobozok listája, hanem egy hely: egy kép vagy jelenet tölti ki, a szöveg és a számok rajta vagy előtte lebegnek, görgetéskor a rétegek finoman elmozdulnak egymáshoz képest. A fogalom laza, sokszor csak „nagy nyitóképet” értenek alatta; telefonon az Apple Időjárás a mérce.',
    atlas: 'A kiemelt pillanatokra, amikor az app mond valamit: a Ma nyitóüzenete, az alvás és az este, az edzés utáni összegzés, a heti áttekintés. Nem az egész appra.',
    at: ['Az akvarell táj a tartalom mögött fut, és a széle belesimul a papírba.', 'Egy élő forma nagyban (levél, szív, hold) mint az oldal főszereplője.', 'A rajz maga lehet a mérő: megtelik, kinyílik, felkel.', 'Jelenet fent, rácsúszó lap lent: a kép és az adatok nem keverednek.'],
    ne: ['Szöveg a kép fölött csak nyugodt, világos folton állhat, különben olvashatatlan.', 'Ha a telefonon be van kapcsolva a mozgás csökkentése, a rétegek álljanak.', 'A nagy képek nem lassíthatják a görgetést: kevés réteg, előre méretezett képek.', 'Egy képernyőn egy jelenet; az alsó sáv mindig maradjon látható.'],
  },
];

const FIT = { jo: ['Illik hozzánk', 'fit-jo'], elv: ['Csak az elv', 'fit-elv'] };

function card({ href, img, title, by, hu, fit, kind, cls }) {
  const [fitLabel, fitCls] = FIT[fit] || FIT.elv;
  return `<article class="card ${cls || ''}">
  <a class="pic" href="${esc(href)}" target="_blank" rel="noopener noreferrer"><img loading="lazy" referrerpolicy="no-referrer" src="${esc(img)}" alt="${esc(title)}" onerror="this.closest('.pic').classList.add('broken')"><span class="fallback">A kép most nem töltődik be. Koppints a forráshoz.</span></a>
  <div class="body"><p class="chips"><span class="chip ${fitCls}">${fitLabel}</span><span class="chip kind">${esc(kind)}</span></p>
  <h4><a href="${esc(href)}" target="_blank" rel="noopener noreferrer">${esc(title)}</a></h4><p class="by">${esc(by)}</p><p class="note">${esc(hu)}</p></div>
</article>`;
}

const order = (a, b) => (a.fit === b.fit ? 0 : a.fit === 'jo' ? -1 : 1);
const dribbble = (d) => data.dribbble.filter((x) => x.d === d).sort(order).map((x) => card({
  href: 'https://dribbble.com/shots/' + x.shot, img: 'https://cdn.dribbble.com/userupload/' + x.img + '?resize=1000x',
  title: x.title, by: x.by + ' · Dribbble', hu: x.hu, fit: x.fit, kind: 'Tervezői koncepció',
})).join('\n');
const apps = (d) => (data.apps || []).filter((x) => x.d === d).sort(order).map((x) => card({
  href: x.url, img: x.img, title: x.name, by: x.seller + ' · App Store', hu: x.hu, fit: x.fit, kind: 'Megjelent app', cls: 'app',
})).join('\n');
const pinList = (data.pins || []).filter((x) => x.hu);
const pinsOf = (d) => pinList.filter((x) => x.d === d).sort(order).map((x) => card({
  href: 'https://www.pinterest.com/pin/' + x.pin + '/', img: 'https://i.pinimg.com/736x/' + x.img,
  title: x.title, by: (x.by ? 'Feltöltötte: ' + x.by + ' · ' : '') + 'Pinterest' + (x.src ? ' · eredeti: ' + new URL(x.src).hostname.replace('www.', '') : ''), hu: x.hu, fit: x.fit || 'elv', kind: 'Pinterest-pin',
})).join('\n');
const pins = pinList.length;

const count = (d) => data.dribbble.filter((x) => x.d === d).length + (data.apps || []).filter((x) => x.d === d).length;
const total = data.dribbble.length + (data.apps || []).length + (data.pins || []).filter((x) => x.hu).length;

const section = (s) => `<section id="${s.d}">
<p class="eyebrow">${s.n}. irány · ${count(s.d)} példa</p>
<h2>${s.name} <span class="hu">· ${s.hu}</span></h2>
<div class="two"><div><h3>Mi ez?</h3><p>${s.mi}</p></div><div><h3>Az Atlasban mire való?</h3><p>${s.atlas}</p></div></div>
<div class="two rules"><div class="take"><h3>Ezt vegyük át</h3><ul>${s.at.map((x) => `<li>${x}</li>`).join('')}</ul></div><div class="care"><h3>Erre figyeljünk</h3><ul>${s.ne.map((x) => `<li>${x}</li>`).join('')}</ul></div></div>
<h3 class="group">Megjelent, valódi appok</h3>
<div class="grid">${apps(s.d)}</div>
<h3 class="group">Tervezői koncepciók</h3>
<div class="grid">${dribbble(s.d)}</div>
</section>`;

const link = (href, text) => `<a href="${href}" target="_blank" rel="noopener noreferrer">${text}</a>`;

const html = `<!doctype html>
<html lang="hu"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Atlas — külső minták három irányhoz</title>
<style>
:root{--paper:#F3F4F1;--card:#FBFBF9;--ink:#171D21;--muted:#586369;--line:#D7DCD6;--petrol:#154B50;--green:#287B58;--blue:#24668B}
*{box-sizing:border-box}html{scroll-behavior:smooth}
body{margin:0;background:var(--paper);color:var(--ink);font:16px/1.55 -apple-system,BlinkMacSystemFont,"SF Pro Text","Helvetica Neue",Arial,sans-serif;-webkit-font-smoothing:antialiased}
a{color:var(--petrol)}
.wrap{max-width:1180px;margin:0 auto;padding:0 20px}
header{padding:56px 0 20px}
.eyebrow{font-size:12px;letter-spacing:.14em;text-transform:uppercase;color:var(--green);font-weight:700;margin:0 0 6px}
h1{font-size:clamp(30px,5vw,46px);line-height:1.08;margin:0 0 14px;letter-spacing:-.02em}
h2{font-size:clamp(26px,4vw,36px);line-height:1.1;margin:0 0 18px;letter-spacing:-.02em}
h2 .hu{color:var(--muted);font-weight:500;font-size:.6em;letter-spacing:0}
h3{font-size:15px;margin:0 0 6px}
h3.group{font-size:13px;letter-spacing:.1em;text-transform:uppercase;color:var(--muted);margin:34px 0 14px;padding-top:14px;border-top:1px solid var(--line)}
.lead{font-size:18px;max-width:780px;margin:0 0 18px}
nav{position:sticky;top:0;z-index:5;background:rgba(243,244,241,.94);backdrop-filter:blur(8px);border-bottom:1px solid var(--line)}
nav .wrap{display:flex;gap:8px;padding-top:10px;padding-bottom:10px;overflow-x:auto}
nav a{flex:0 0 auto;text-decoration:none;font-weight:600;font-size:14px;padding:8px 16px;border-radius:999px;border:1px solid var(--line);background:var(--card);color:var(--ink)}
nav a:hover{background:var(--petrol);color:#fff;border-color:var(--petrol)}
.legend{display:flex;flex-wrap:wrap;gap:10px 22px;font-size:14px;color:var(--muted);margin:0 0 8px}
.legend b{color:var(--ink)}
section{padding:54px 0 12px;border-top:1px solid var(--line);margin-top:34px}
.two{display:grid;grid-template-columns:1fr 1fr;gap:16px 34px;margin-bottom:18px}
.two p{margin:0}
.rules>div{background:var(--card);border:1px solid var(--line);border-radius:22px 22px 22px 8px;padding:16px 18px}
.rules .care{border-radius:22px 22px 8px 22px}
.rules ul{margin:0;padding-left:18px}.rules li{margin:4px 0}
.take h3{color:var(--green)}.care h3{color:var(--blue)}
.grid{columns:3 300px;column-gap:18px}
.card{break-inside:avoid;background:var(--card);border:1px solid var(--line);border-radius:22px;overflow:hidden;margin:0 0 18px}
.pic{display:block;background:#E6EAE5;position:relative;min-height:120px}
.pic img{display:block;width:100%;height:auto}
.card.app .pic{padding:18px 0 0;text-align:center}
.card.app .pic img{width:auto;max-width:78%;height:auto;max-height:470px;margin:0 auto;border-radius:18px 18px 0 0;box-shadow:0 8px 28px rgba(23,29,33,.14)}
.fallback{display:none;padding:44px 18px;text-align:center;color:var(--muted);font-size:14px}
.pic.broken img{display:none}.pic.broken .fallback{display:block}
.body{padding:14px 16px 16px}
.chips{margin:0 0 8px;display:flex;flex-wrap:wrap;gap:6px}
.chip{font-size:11px;font-weight:700;letter-spacing:.04em;padding:3px 10px;border-radius:999px;border:1px solid var(--line);color:var(--muted)}
.chip.fit-jo{background:var(--green);border-color:var(--green);color:#fff}
.chip.fit-elv{border-color:var(--blue);color:var(--blue)}
h4{margin:0;font-size:16px;line-height:1.25}h4 a{color:var(--ink);text-decoration:none}h4 a:hover{text-decoration:underline}
.by{margin:2px 0 8px;font-size:13px;color:var(--muted)}
.note{margin:0;font-size:14.5px}
table{border-collapse:collapse;width:100%;background:var(--card);border:1px solid var(--line);border-radius:18px;overflow:hidden;font-size:15px}
th,td{text-align:left;vertical-align:top;padding:12px 14px;border-bottom:1px solid var(--line)}
th{font-size:12px;letter-spacing:.08em;text-transform:uppercase;color:var(--muted)}
tr:last-child td{border-bottom:0}
.more{columns:2 320px;column-gap:34px;padding-left:18px}.more li{margin:0 0 8px;break-inside:avoid}
footer{color:var(--muted);font-size:13.5px;padding:30px 0 70px}
@media(max-width:720px){.two{grid-template-columns:1fr}header{padding-top:34px}}
</style></head>
<body>
<header><div class="wrap">
<p class="eyebrow">Atlas · arculatkutatás · 2026. december 13.</p>
<h1>Külső minták három irányhoz</h1>
<p class="lead">${total} válogatott példa arra, hogyan néz ki jól megcsinálva a <b>fluid canvas</b>, az <b>organic bento</b> és az <b>immersive interface</b>, megszűrve arra, ami az Atlas világához illik: világos papír alap, grafit és akvarell rajzok, kék–zöld–petrol, vékony gyűrűk, pirula gombok.</p>
<p class="legend"><span><b>Illik hozzánk</b> = hangulatban és színben is közel van.</span><span><b>Csak az elv</b> = az elrendezés ötlete jó, a színe vagy a hangja nem a miénk.</span><span>Minden kép a forrására visz.</span></p>
</div></header>
<nav><div class="wrap"><a href="#fc">1 · Fluid canvas</a><a href="#ob">2 · Organic bento</a><a href="#im">3 · Immersive interface</a>${pins ? '<a href="#pin">Pinterest · ' + pins + '</a>' : ''}<a href="#ajanlas">Ajánlás</a><a href="#tovabb">Hol nézz még körül</a></div></nav>
<main class="wrap">
${SECTIONS.map(section).join('\n')}
${pins ? `<section id="pin"><p class="eyebrow">Pinterest · ${pins} példa</p><h2>Pinterest-válogatás</h2>
<p>A saját belépéseddel 12 keresést futtattam a három irányra: 1075 találat jött, ebből 405-öt néztem át, és ezeket választottam ki. Elsőként ezt az ötöt nézd meg: <b>Botany Learning App</b>, <b>Mindleau</b>, <b>Hi, creative</b>, <b>Breathe In</b> és a <b>Bevel</b> két képernyője.</p>
<p>Fontos tudni: a Pinteresten a legtöbb kép újraközlés, a feltöltő ritkán az eredeti tervező. Ahol megtaláltam az eredeti forrást, a kártyán jelöltem; a többinél a kép a Pinterest-oldalára visz. Három kép még a belépés előtti körből való.</p>
${SECTIONS.map((s) => `<h3 class="group">${s.name} · ${pinList.filter((x) => x.d === s.d).length} kép</h3>\n<div class="grid">${pinsOf(s.d)}</div>`).join('\n')}</section>` : ''}
<section id="ajanlas"><p class="eyebrow">Összegzés</p><h2>Az ajánlásom</h2>
<p class="lead">A három irány nem egymás vetélytársa: mindegyiknek más a dolga. A kutatás megerősíti azt a felosztást, amit a kompozíciós rendszeredben már kijelöltél.</p>
<table><tr><th>Irány</th><th>Hol használjuk</th><th>Mennyit belőle</th><th>A három legjobb minta</th></tr>
<tr><td><b>Fluid canvas</b></td><td>Rutin, Idővonal, Test trendjei, Edzés heti terhelése</td><td>Ez legyen az alap: ez illik legjobban a papírhoz és a vékony vonalakhoz.</td><td>Waymark · Sleep Apnea App · Gentler Streak</td></tr>
<tr><td><b>Organic bento</b></td><td>Szokások, Kaja makrói, Test mérései</td><td>Keveset: csak ahol két-három összetartozó kis adat van.</td><td>Relaxation Mobile App · Balance · Cycle Tracking</td></tr>
<tr><td><b>Immersive interface</b></td><td>Ma nyitóüzenete, alvás és este, edzés utáni összegzés, heti áttekintés</td><td>Ritkán: képernyőnként legfeljebb egy jelenet, a kiemelt pillanatokra.</td><td>Flexitee · Aroe · Waterllama</td></tr></table>
</section>
<section id="tovabb"><p class="eyebrow">Folytatás</p><h2>Hol nézz még körül</h2>
<ul class="more">
<li>${link('https://www.pinterest.com/search/pins/?q=organic%20bento%20ui%20mobile%20app', 'Pinterest: organic bento ui mobile app')}</li>
<li>${link('https://www.pinterest.com/search/pins/?q=wellness%20app%20ui%20botanical%20illustration', 'Pinterest: wellness app ui botanical illustration')}</li>
<li>${link('https://www.pinterest.com/search/pins/?q=immersive%20mobile%20app%20interface%20illustration', 'Pinterest: immersive mobile app interface')}</li>
<li>${link('https://www.pinterest.com/search/pins/?q=health%20app%20data%20visualization%20minimal%20line', 'Pinterest: health app data visualization minimal')}</li>
<li>${link('https://dribbble.com/search/health-timeline-mobile', 'Dribbble: health timeline mobile')} (itt volt a legtöbb jó fluid canvas találat)</li>
<li>${link('https://dribbble.com/search/bento-wellness-mobile', 'Dribbble: bento wellness mobile')}</li>
<li>${link('https://dribbble.com/search/topographic-map-app', 'Dribbble: topographic map app')}</li>
<li>${link('https://dribbble.com/RonDesignLab', 'RonDesignLab a Dribbble-ön')}: tőlük van a legtöbb keret nélküli egészségadat-minta</li>
<li>${link('https://developer.apple.com/design/awards/', 'Apple Design Awards')}: az évente díjazott appok, a megjelent minőség mércéje</li>
<li>${link('https://developer.apple.com/videos/play/wwdc2018/803/', 'Apple: Designing Fluid Interfaces')}: a „folyékony” mozgás alapelőadása (2018, máig ez a hivatkozási alap)</li>
<li>${link('https://muz.li/blog/bento-ui-grids/', 'Muzli: Bento UI grids')}: mi az a bentó elrendezés, sok példával</li>
<li>${link('https://design.google/library/expressive-material-design-google-research', 'Google: Material 3 Expressive')}: a formákkal játszó, „organikus” irány hivatalos háttere</li>
<li>${link('https://mobbin.com', 'Mobbin')} és ${link('https://60fps.design', '60fps.design')}: megjelent appok képernyői és mozgásai (a Mobbin nagy része belépéshez kötött)</li>
</ul></section>
</main>
<footer><div class="wrap">
<p>A képeket nem másoltuk le: mindegyik a szerzője oldaláról töltődik be, és a forrására mutat. A „megjelent app” képek az App Store nyilvános képernyőképei. A koncepciók tervezői tanulmányok, nem megjelent termékek; arra jók, hogy egy ötletet lássunk, nem arra, hogy egy az egyben átvegyük.</p>
<p>Források: Dribbble (13 keresés, kb. 390 találat átnézve), App Store (38 app megnézve), Pinterest (12 keresés a tulajdonos saját belépésével, 1075 találat, ebből 405 átnézve), szakmai cikkek. A Behance keresője belépés nélkül nem a keresett témát adja vissza, ezért onnan nincs külön válogatás.</p>
</div></footer>
</body></html>
`;

fs.writeFileSync(new URL('tabla.html', here), html);
console.log('tabla.html:', total, 'examples', '(fc', count('fc'), 'ob', count('ob'), 'im', count('im') + ')');
