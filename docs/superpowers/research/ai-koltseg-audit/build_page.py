"""Builds index.html (the owner's Artifact page) from model.json. Run: python3 build_page.py"""
import json, os, html

here = os.path.dirname(os.path.abspath(__file__))
m = json.load(open(os.path.join(here, 'model.json')))

def hu(s):
    return (s.replace('.453 1. lépés', 'a terv 1. lépése').replace('.453 2. és 3. lépés', 'a terv 2. és 3. lépése')
             .replace('.453', 'a terv'))

for x in m['features']:
    x['covered'] = hu(x['covered'])
    x['why'] = x.get('why', '')

ASSUME = [
    ['Megnyitja az appot (Ma oldal frissül)', '3/nap', '5/nap', '9/nap', '12/nap', '16/nap'],
    ['Rögzített étkezés (fotó vagy szöveg)', '1/nap', '2/nap', '4/nap', '5/nap', '6/nap'],
    ['Chatkérdés', '2/nap', '5/nap', '15/nap', '25/nap', '40/nap'],
    ['… ebből „mélyebb gondolkodás” módban', '0 %', '0 %', '5 %', '10 %', '20 %'],
    ['Fotó vagy fájl a chatben', '0/hét', '1/hét', '3/hét', '7/hét', '14/hét'],
    ['Új recept (beolvasás + elemzés)', '1/hó', '4/hó', '10/hó', '15/hó', '25/hó'],
    ['„Ezt főztem” rögzítés', '1/hó', '4/hó', '8/hó', '12/hó', '20/hó'],
    ['Receptműhely-üzenet', '0/hó', '2/hó', '5/hó', '10/hó', '20/hó'],
    ['Kamra: címkefotó, webes termék', '2/hó', '4/hó', '8/hó', '15/hó', '30/hó'],
    ['Napló- vagy hálabejegyzés', '1/hét', '3/hét', '7/hét', '10/hét', '14/hét'],
    ['Hangjegyzet', '0/hét', '1/hét', '3/hét', '7/hét', '14/hét'],
    ['Új edzésblokk (+ értékelés a végén)', '0,5/hó', '1/hó', '1/hó', '2/hó', '3/hó'],
    ['„Boop javasol” szokásötletek', '1/hó', '2/hó', '4/hó', '6/hó', '10/hó'],
    ['Feldolgozandó levél (bekötött postafiók)', '10/nap', '20/nap', '40/nap', '60/nap', '100/nap'],
    ['Háttérmunka adatmennyisége a tulajdonoshoz képest', '70 %', '85 %', '100 %', '115 %', '130 %'],
]

DECISIONS = [
    dict(t='Éjszakai észrevétel-keresés',
         s='Minden éjjel a drága modellen keres összefüggéseket az adataidban. Ez a legdrágább háttérmunka: felhasználónként havi kb. 4,2 USD.',
         g='30 nap alatt 4 új mintát hozott, ebből kettő még a jóváhagyásodra vár. Mintánként kb. 1 USD. A már jóváhagyott terv szándékosan a drága modellen hagyja.',
         o=[['Marad így', 'Minden éjjel fut, drága modellen', '4,2 USD/hó/fő'],
            ['Hetente kétszer', 'Kedd és péntek éjjel fut, ugyanazzal a minőséggel', '−2,9 USD/hó/fő; a minták lassabban jönnek'],
            ['Olcsó modellre', 'Minden éjjel fut, de olcsó modellen', '−3,8 USD/hó/fő; gyengébb, felszínesebb minták kockázata']],
         r='Hetente kétszer: a minőség marad, a költség 70 %-kal esik, és heti két új észrevételnél többet úgysem olvasol el.'),
    dict(t='Szakértők esti tanácskozása',
         s='Este hét „szakértő” javasol, vitatkozik, és egy bíráló dönt. Naponta kb. 30 hívás, havi kb. 1,6 USD/fő.',
         g='A vitát (napi ~18 üzenet) sehol nem látod. 30 nap alatt 2 új állítás jelent meg a Szakértők oldalon.',
         o=[['Marad így', 'Minden este teljes tanácskozás', '1,6 USD/hó/fő'],
            ['Ritkábban, vita nélkül', 'Heti 3 este, a láthatatlan vitakör kimarad', '−0,9 USD/hó/fő; ugyanannyi állítás, lassabban'],
            ['Csak a napi javaslat', 'Az esti tanácskozás leáll, a reggeli kísérlet- és előrejelzés-javaslat marad', '−1,5 USD/hó/fő; nem jön új szakértői állítás']],
         r='Ritkábban, vita nélkül: a Szakértők oldal ugyanúgy él, és nem fizetünk olyan beszélgetésért, amit senki nem olvas.'),
    dict(t='Rövid szövegek „túlgondolása”',
         s='A Ma oldal értékelése, az étel-tanács, a napértékelés és a chat utómunkái olcsó modellen futnak, de a legmagasabb gondolkodási szinten.',
         g='A Ma oldal egy rövid értékeléséhez a gép kb. 1700 szónyi belső gondolkodást is kifizettet (a kimenet 82 %-a). Az étel-tanács ráadásul minden szerkesztésnél újra elkészül: étkezésenként átlag kétszer.',
         o=[['Marad így', 'Minden rövid szöveg maximális gondolkodással', 'kb. 4,1 USD/hó egy átlagos felhasználónál'],
            ['Gondolkodás lejjebb', 'Ezek a szövegek alacsony gondolkodással készülnek; az étel-tanács csak érdemi változásnál íródik újra', '−2,1 USD/hó átlagos felhasználónál; a szövegeket 20 mintán összevetjük']],
         r='Gondolkodás lejjebb: egy beállítás, a látható szövegek minősége mintán ellenőrizhető, és a költség a felére esik.'),
]

data = dict(m=m, assume=ASSUME, decisions=DECISIONS)
tpl = open(os.path.join(here, 'page_template.html'), encoding='utf-8').read()
payload = json.dumps(data, ensure_ascii=False).replace('</', '<\\/')
open(os.path.join(here, 'index.html'), 'w', encoding='utf-8').write(tpl.replace('/*DATA*/null', payload))
print('ok', len(payload))
