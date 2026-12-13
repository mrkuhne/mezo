"""AI-cost audit model, mezo-r36n9.454. Units: cents (USD) per unit; freq = units per month per user U1..U5."""
import json

M = 'mért'
B = 'becsült'
D30 = 30

def per_day(xs):
    return [x * D30 for x in xs]

def per_week(xs):
    return [x * 30 / 7 for x in xs]

mult_bg = [0.7, 0.85, 1.0, 1.15, 1.3]   # background context grows with data volume (owner = 1.0)

# Each feature: key, name, group, tier (share of cost on terra 0..1), src, unit cents, freq[5], unit label,
# visible, owner (last use), value, verdict, save (share of the feature cost saved by the verdict), covered (.453 step)
F = []
def f(**kw):
    F.append(kw)

# ---------------- Használat (user-triggered) ----------------
f(key='chat', name='Chat — tervezés és válasz', group='Használat', terra=1.0, src=M, unit=8.7,
  unit_label='kérdés', freq=per_day([2, 5, 15, 25, 40]),
  extra=[0, 0, .05, .10, .20],  # share of questions in "mélyebb gondolkodás" mode, +5.5 c each (becsült)
  visible='igen (Boop chat)', owner='igen — 34 kérdés/30 nap, utoljára 12-13',
  value='Válaszol, és közben naplóz, edzést és receptet készít: az app legértékesebb AI-része.',
  verdict='olcsóbbra', save=0.55, covered='.453 2. és 3. lépés (gyorsítótár, gyors út)',
  why='A tervező a drága modellen kérdésenként átlag 1,6 kört fut, minden kör az egész előzményt viszi.')
f(key='chat_post', name='Chat — utómunka (forrásjelölés, Szakértők-jelölés, javasolt kérdések, tényfelismerés)', group='Használat',
  terra=0.0, src=M, unit=0.42, unit_label='kérdés', freq=per_day([2, 5, 15, 25, 40]),
  visible='részben (a válasz alatti „Erre építettem”, javaslatchipek; a tények a Tudásban)', owner='igen, 12-09 óta',
  value='Megmutatja, mire épült a válasz, és tanul a beszélgetésből.',
  verdict='olcsóbbra', save=0.5, covered='nem (alacsonyabb gondolkodási szint kell)',
  why='Olcsó modell, de „magas” gondolkodási szinten: a kimenet nagy része gondolkodás.')
f(key='chat_media', name='Chat — fotó vagy fájl a kérdéshez', group='Használat', terra=0.7, src=B, unit=0.45,
  unit_label='csatolás', freq=per_week([0, 1, 3, 7, 14]),
  visible='igen', owner='1 alkalom (12-10)', value='Ételfotóról, leletről, képernyőképről is lehet kérdezni.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='meal_draft', name='Étel felismerése (fotó vagy szöveg)', group='Használat', terra=0.0, src=M, unit=0.60,
  unit_label='étkezés', freq=per_day([1, 2, 4, 5, 6]),
  visible='igen (Étel → + )', owner='igen — 62 felismerés/30 nap, 12-12',
  value='Egy fotóból vagy mondatból kész étkezés tápértékkel: ez a napló alapja.',
  verdict='megtartjuk', save=0, covered='—', why='Már most a legolcsóbb beállításon fut (gondolkodás nélkül).')
f(key='meal_coach', name='Étel-tanács minden mentés után', group='Használat', terra=0.0, src=M, unit=0.91,
  unit_label='étkezés', freq=per_day([1, 2, 4, 5, 6]),
  visible='igen (az étkezés alatti értékelés)', owner='igen — 84 tanács 43 étkezésre, 12-12',
  value='Egy mondatban megmondja, hogyan illik az étkezés a naphoz.',
  verdict='olcsóbbra', save=0.6, covered='nem',
  why='Minden szerkesztés újragenerálja (étkezésenként átlag 1,95 hívás), és „magas” gondolkodási szinten fut.')
f(key='recipe_import', name='Recept beolvasása (szöveg vagy fotó; a weblap legtöbbször ingyen)', group='Használat', terra=0.0, src=B,
  unit=0.30, unit_label='recept', freq=[1, 4, 10, 15, 25],
  visible='igen (Receptek → beolvasás)', owner='nincs AI-hívás: 44 recept 30 nap alatt, mind AI nélkül jött be',
  value='Bármilyen receptből kész, kamrához kötött receptet csinál.', verdict='megtartjuk', save=0, covered='—', why='')
f(key='recipe_breakdown', name='Recept-elemzés szövege', group='Használat', terra=0.0, src=M, unit=0.40,
  unit_label='recept', freq=[1, 4, 10, 15, 25],
  visible='igen (receptoldal)', owner='igen — 26 elemzés, 12-01', value='Elmagyarázza, mit ad a recept a céljaidhoz.',
  verdict='olcsóbbra', save=0.4, covered='nem', why='Szerkesztésnél és kamra-változásnál újraíródik, magas gondolkodással.')
f(key='recipe_workshop', name='Receptműhely (receptet írni Boop-pal)', group='Használat', terra=0.0, src=B, unit=0.5,
  unit_label='üzenet', freq=[0, 2, 5, 10, 20],
  visible='igen (Receptműhely)', owner='nem használt 11-17 óta', value='Közösen kitalált recept a kamrából.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='recipe_cooked', name='„Ezt főztem” rögzítés', group='Használat', terra=0.0, src=M, unit=0.12,
  unit_label='főzés', freq=[1, 4, 8, 12, 20],
  visible='igen', owner='igen — 3 alkalom, 12-01', value='A megfőzött adag egy mondatból bekerül.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='pantry', name='Kamra: címkefotó, webes termék, gyors hozzáadás', group='Használat', terra=0.0, src=B, unit=0.30,
  unit_label='tétel', freq=[2, 4, 8, 15, 30],
  visible='igen (Kamra → hozzáadás)', owner='ritkán — utolsó címkefotó szeptemberben', value='Új alapanyag gépelés nélkül.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='journal', name='Napló, hála: jelek és gyors észrevétel', group='Használat', terra=0.0, src=B, unit=0.10,
  unit_label='bejegyzés', freq=per_week([1, 3, 7, 10, 14]),
  visible='részben (Észrevételek)', owner='ritkán — 7 jel 30 nap alatt', value='A naplóból mintákat vesz észre.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='voice', name='Hangjegyzet leírása', group='Használat', terra=0.0, src=M, unit=0.10,
  unit_label='hangjegyzet', freq=per_week([0, 1, 3, 7, 14]),
  visible='igen (Ritmus hangnapló)', owner='nem — utoljára 09-30', value='Beszélt napló szöveggé alakítva.',
  verdict='megtartjuk', save=0, covered='—', why='Másik szolgáltatón fut; hogy ma működik-e, nem ellenőriztük.')
f(key='train', name='Edzésblokk készítése, blokk-értékelés, heti technika-finomítás', group='Használat', terra=1.0, src=M,
  unit=1.0, unit_label='(összevont)', freq=None,
  fixed=[0.5 * 4.7 + 0.5 * 3.7 + 0 * 1.0, 1 * 4.7 + 1 * 3.7 + 4 * 1.0, 1 * 4.7 + 1 * 3.7 + 4 * 1.0,
         2 * 4.7 + 2 * 3.7 + 4 * 1.0, 3 * 4.7 + 3 * 3.7 + 4 * 1.0],
  visible='igen (új blokk varázsló, blokk-jelentés)', owner='igen — 3 technika-finomítás, 12-07',
  value='Személyre szabott edzésterv és visszajelzés a blokk végén.', verdict='megtartjuk', save=0, covered='—', why='')
f(key='habit', name='„Boop javasol” szokás-ötletek', group='Használat', terra=1.0, src=B, unit=2.4,
  unit_label='kérés', freq=[1, 2, 4, 6, 10],
  visible='igen (Szokások → Boop javasol)', owner='nem használt', value='Öt szokásötlet a céljaidhoz.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='portrait', name='„Mit tud rólam Boop” összefoglaló', group='Használat', terra=0.0, src=M, unit=0.75,
  unit_label='frissítés', freq=[2, 4, 8, 15, 25],
  visible='igen (Tudás)', owner='1 frissítés (12-10)', value='Egy bekezdésben, mit tud rólad Boop.',
  verdict='megtartjuk', save=0, covered='—', why='A naplóban „ismeretlen” néven fut, ezért eddig nem látszott.')
f(key='brief', name='Ma oldal: Boop napi értékelése', group='Használat', terra=0.0, src=M, unit=0.28,
  unit_label='frissítés', freq=per_day([3, 5, 9, 12, 16]),
  visible='igen (Ma)', owner='igen — napi ~9 frissítés, 12-13', value='Reggel megmondja, milyen napod lesz és mire figyelj.',
  verdict='olcsóbbra', save=0.5, covered='nem',
  why='Rövid értékelés, de hívásonként ~1700 token gondolkodás: a kimenet 82 %-a.')
f(key='day_review', name='Napértékelés', group='Használat', terra=0.0, src=M, unit=0.37,
  unit_label='frissítés', freq=per_day([1, 1.5, 2.4, 3, 4]),
  visible='igen (Napértékelés)', owner='igen — napi 2–3, 12-12', value='Este összefoglalja a napot.',
  verdict='olcsóbbra', save=0.4, covered='nem', why='Magas gondolkodási szint egy rövid összefoglalóhoz.')
f(key='capacity', name='Naptár-terhelés pontozása, átrendezési javaslatok', group='Használat', terra=0.0, src=M, unit=0.2,
  unit_label='pontozás', freq=per_day([0.8, 1.2, 1.7, 2.5, 3.5]),
  visible='igen (Átrendezés)', owner='igen — napi ~2, 12-13', value='Látja, melyik nap túl zsúfolt.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='szakertok', name='Szakértők napi javaslata (kísérlet, előrejelzés)', group='Használat', terra=1.0, src=M, unit=0.6,
  unit_label='javaslat', freq=[4, 4, 4, 6, 8],
  visible='igen (Szakértők)', owner='igen — 3 javaslat, 12-13', value='Kipróbálható kísérlet vagy előrejelzés a szakértőktől.',
  verdict='megtartjuk', save=0, covered='—', why='')
f(key='penz', name='Pénz: napi hír-összefoglaló és heti áttekintés', group='Használat', terra=0.0, src=B, unit=0.25,
  unit_label='összefoglaló', freq=[30 + 4, 30 + 4, 60 + 4, 60 + 4, 60 + 4],
  visible='igen (Pénz)', owner='0 USD — mind az 51 nap „csendes” volt, AI nélkül', value='A befektetéseidet érintő hírek röviden.',
  verdict='megtartjuk', save=0, covered='—', why='Mindenkinek lefut naponta kétszer, akkor is, ha meg sem nyitja.')
f(key='mail', name='Levelek osztályozása (ha be van kötve postafiók)', group='Használat', terra=0.0, src=B, unit=0.13,
  unit_label='levél', freq=per_day([10, 20, 40, 60, 100]), cap_per_month=0.15 * 100 * 30,
  visible='igen (Levél)', owner='nincs bekötve postafiók: 0 hívás', value='A fontos leveleket és ajánlatokat kiemeli.',
  verdict='megtartjuk', save=0, covered='—', why='Napi 0,15 USD plafon védi.')

# ---------------- Háttér (scheduled, per user) ----------------
f(key='hypothesis', name='Éjszakai észrevétel-keresés (hipotézis javaslat + bírálat)', group='Háttér', terra=1.0, src=M,
  unit=13.96, unit_label='nap', freq=[D30 * m for m in mult_bg],
  visible='részben (A héted mintázatok — 30 nap alatt 4 új)', owner='fut minden éjjel, 12-13',
  value='Összefüggéseket keres az adataidban (pl. alvás és edzés).',
  verdict='ritkábban', save=0.7, covered='.453 1. lépés: nem (szándékosan a drága modellen marad), csak gyorsítótár (−1,2 USD)',
  why='Havi ~4 USD 30 nap alatt 4 új mintáért: mintánként ~1 USD.')
f(key='council', name='Szakértők esti tanácskozása (javaslat, vita, bírálat, havi mélyolvasás)', group='Háttér', terra=0.35,
  src=M, unit=5.19, unit_label='nap', freq=[D30 * m for m in mult_bg],
  visible='részben (Szakértők — 30 nap alatt 2 új állítás); a vita sehol nem látszik', owner='fut minden este, 12-13',
  value='Hét „szakértő” véleményt formál rólad; a végeredmény a Szakértők oldalon.',
  verdict='ritkábban', save=0.6, covered='.453 1. lépés részben (character → olcsó modell)',
  why='Napi ~30 hívás, köztük ~18 vita-üzenet, amit senki nem lát; 30 nap alatt 2 új állítás.')
f(key='fact_merge', name='Heti tény-összevonás (minden tényt újra elbírál)', group='Háttér', terra=1.0, src=M,
  unit=0.98, unit_label='nap', freq=[D30 * m for m in [0.5, 0.8, 1.5, 2, 3]],
  visible='részben (Tudás összevonási javaslatok)', owner='igen — 12-07', value='Rendben tartja, mit tud rólad Boop.',
  verdict='ritkábban', save=0.7, covered='.453 1. lépés (olcsó modellre kerül)',
  why='Minden hétfőn az összes tényt újraküldi, akkor is, ha semmi nem változott.')
f(key='weekly', name='Heti áttekintés és vasárnapi visszatekintés', group='Háttér', terra=1.0, src=M,
  unit=1.18, unit_label='nap', freq=[D30 * m for m in [0.8, 0.9, 1, 1.1, 1.2]],
  visible='igen (A héted)', owner='igen — 12-07, 12-13', value='Hét végén összefoglalja, mi történt.',
  verdict='megtartjuk', save=0.85, covered='.453 1. lépés (olcsó modellre kerül)', why='')
f(key='prediction', name='Heti előrejelzések', group='Háttér', terra=1.0, src=M, unit=0.36, unit_label='nap',
  freq=[D30 * m for m in [0.8, 0.9, 1, 1.1, 1.2]],
  visible='NEM (az iPhone-on nincs hol megjelenjen)', owner='fut hetente, 12-07', value='Előrejelzi, mi várható a héten.',
  verdict='kikapcsolnánk', save=1.0, covered='.453 1. lépés csak olcsóbbá teszi', why='Az eredmény sehol nem látszik a telefonon.')
f(key='memory', name='Emlékezet karbantartása (napi összefoglaló, kapcsolati háló, emberek, profil, keresés)', group='Háttér',
  terra=0.0, src=M, unit=0.25, unit_label='nap', freq=[D30 * m for m in [0.6, 0.8, 1, 1.3, 1.6]],
  visible='nem közvetlenül (a chat és a Tudás használja)', owner='fut minden éjjel, 12-13',
  value='Ettől emlékszik Boop a régi napokra.', verdict='megtartjuk', save=0, covered='—', why='Nagyon olcsó.')

# ---------------- Kikapcsolt / nincs belépési pont (only if switched back on) ----------------
OFF = [
    dict(name='Napi üzenetek (reggel, délben, este)', unit='3 × 4,1 c/nap', usd=3.69, src=M,
         state='időzítő kikapcsolva 11-19 óta; egy nyitva maradt webes lap 12-09-ig mégis indította (30 nap alatt 2,14 USD)',
         verdict='kikapcsolnánk (a kaput is bezárnánk)'),
    dict(name='Napi kihívás', unit='2,2 c/nap', usd=0.65, src=M, state='kikapcsolva 11-19 óta', verdict='kikapcsolva marad'),
    dict(name='Heti kísérlet-javaslat', unit='1,5 c/hét', usd=0.07, src=M, state='kikapcsolva', verdict='kikapcsolva marad (a Szakértők kiváltja)'),
    dict(name='Heti edzés-/étrendjavaslat', unit='1,4 c/hét', usd=0.06, src=M, state='kikapcsolva', verdict='kikapcsolva marad'),
    dict(name='Csapat-csevegés, csapat-kiadás', unit='~0,1–0,3 c/üzenet', usd=0.10, src=B, state='kikapcsolva', verdict='kikapcsolva marad'),
    dict(name='Tanácskártyák, beállítás-ellenőrzés', unit='~0,1 c/kártya', usd=0.05, src=B, state='kikapcsolva', verdict='kikapcsolva marad'),
    dict(name='Alvás-képernyőkép, életcél-javaslat, étrendsablon-értékelés, diagnózis', unit='egyenként 0,5–5 c',
         usd=0.0, src=B, state='bekapcsolva, de az iPhone-on nincs gomb hozzá', verdict='kikapcsolnánk (rendrakás)'),
    dict(name='Napzáró mondat', unit='0,04 c', usd=0.0, src=M, state='csak egy régi tesztapp hívja', verdict='kikapcsolnánk (rendrakás)'),
]

CAP = {'degrade': 2100, 'throttle': 2700, 'stop': 3000}  # cents, rolling 30 days
THROTTLED = {'hypothesis', 'day_review', 'weekly', 'prediction', 'mail'}


def feature_cost(x, u):
    if x.get('fixed'):
        return x['fixed'][u]
    c = x['unit'] * x['freq'][u]
    if x.get('extra'):
        c += x['freq'][u] * x['extra'][u] * 5.5
    if x.get('cap_per_month'):
        c = min(c, x['cap_per_month'])
    return c


HIT = {}

def capped_month(u):
    """Day-by-day: full rate until 21 USD, then terra parts at 1/10, then throttled features stop, then all stop."""
    daily = {x['key']: feature_cost(x, u) / D30 for x in F}
    spent = 0.0
    HIT[u] = {}
    for day in range(D30):
        for lvl in ('degrade', 'throttle', 'stop'):
            if spent >= CAP[lvl] and lvl not in HIT[u]:
                HIT[u][lvl] = day + 1
        for k, c in daily.items():
            x = next(y for y in F if y['key'] == k)
            if spent >= CAP['stop']:
                continue
            if spent >= CAP['throttle'] and k in THROTTLED:
                continue
            if spent >= CAP['degrade']:
                c = c * (1 - x['terra']) + c * x['terra'] / 10
            spent += c
    return min(spent, CAP['stop'])


users = ['1. Alkalmi', '2. Laza', '3. Átlagos', '4. Elkötelezett', '5. Power']
out = {'features': [], 'users': users}
tot = [0.0] * 5
for x in F:
    costs = [feature_cost(x, u) for u in range(5)]
    tot = [a + b for a, b in zip(tot, costs)]
    out['features'].append({k: v for k, v in x.items() if k not in ('freq', 'fixed', 'extra')} | {
        'usd': [round(c / 100, 2) for c in costs],
        'saving_usd': [round(c / 100 * x['save'], 2) if x['verdict'] != 'megtartjuk' else 0 for c in costs]})
out['total_usd'] = [round(t / 100, 2) for t in tot]
out['capped_usd'] = [round(capped_month(u) / 100, 2) for u in range(5)]
out['use_usd'] = [round(sum(feature_cost(x, u) for x in F if x['group'] == 'Használat') / 100, 2) for u in range(5)]
out['bg_usd'] = [round(sum(feature_cost(x, u) for x in F if x['group'] == 'Háttér') / 100, 2) for u in range(5)]
out['off'] = OFF
# savings not already covered by .453 vs covered
sav_all = [0.0] * 5
for x in out['features']:
    sav_all = [a + b for a, b in zip(sav_all, x['saving_usd'])]
out['saving_usd'] = [round(s, 2) for s in sav_all]
json.dump(out, open('model.json', 'w'), ensure_ascii=False, indent=1)

print('TOTAL', out['total_usd'], 'use', out['use_usd'], 'bg', out['bg_usd'])
print('CAPPED', out['capped_usd'])
print('SAVINGS (verdicts)', out['saving_usd'])
for x in sorted(out['features'], key=lambda r: -r['usd'][2]):
    print(f"{x['name'][:60]:60} {x['src']:8} {x['usd']}  {x['verdict']:13} save={x['saving_usd']}")

# ---- Scenarios: today -> after the .453 plan -> after .453 + this audit's proposals (multipliers on feature cost)
A453 = {'chat': 0.45, 'hypothesis': 0.71, 'council': 0.69, 'fact_merge': 0.1, 'weekly': 0.1, 'prediction': 0.1}
AUD = {'hypothesis': 0.3 * 0.71, 'council': 0.4 * 0.69 / 0.69 * 0.69, 'fact_merge': 0.1 * 0.3, 'prediction': 0.0,
       'chat_post': 0.5, 'meal_coach': 0.4, 'brief': 0.5, 'day_review': 0.6, 'recipe_breakdown': 0.6}
def scen(u, table):
    return sum(feature_cost(x, u) * table.get(x['key'], 1.0) for x in F) / 100
def scen_audit(u):
    t = dict(A453); t.update(AUD); return sum(feature_cost(x, u) * t.get(x['key'], 1.0) for x in F) / 100
def threshold_days(u):
    daily = sum(feature_cost(x, u) for x in F) / D30
    return [round(CAP[k] / daily, 1) if daily * D30 > CAP[k] else None for k in ('degrade', 'throttle', 'stop')]
out['after453_usd'] = [round(scen(u, A453), 2) for u in range(5)]
out['after_audit_usd'] = [round(scen_audit(u), 2) for u in range(5)]
out['threshold_days'] = [[HIT[u].get(k) for k in ('degrade', 'throttle', 'stop')] for u in range(5)]
out['off_total_usd'] = round(sum(o['usd'] for o in OFF), 2)
json.dump(out, open('model.json', 'w'), ensure_ascii=False, indent=1)
print('after453', out['after453_usd'], 'after audit', out['after_audit_usd'])
print('days to degrade/throttle/stop', out['threshold_days'], 'off', out['off_total_usd'])
