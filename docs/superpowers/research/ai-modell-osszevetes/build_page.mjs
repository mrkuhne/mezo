#!/usr/bin/env node
// Builds the owner page (index.html) from summary.json + blind-pairs.json and the reviewed recommendations below.
//   node docs/superpowers/research/ai-modell-osszevetes/build_page.mjs
import fs from 'node:fs';

const dir = new URL('.', import.meta.url);
const read = (f) => JSON.parse(fs.readFileSync(new URL(f, dir), 'utf8'));
const summary = read('summary.json');
const pairs = read('blind-pairs.json');

const arms = { L56: '5.6 Luna (mostani olcsó)', L6: '6 Luna (újabb olcsó)', 'L6-low': '6 Luna, kevesebb gondolkodással',
  T56: '5.6 Terra (mostani közepes)', T61: '6.1 Terra (újabb közepes)', S62: '6.2 Sol (erős)' };

// Reviewed by hand against the judge, the independent Claude check and the machine checks (README §Recommendations).
const review = {
  chat_deep: { name: 'Chat: mély kérdés', rec: 'T61', conf: 'valószínű',
    why: 'Mindkét bíró szerint legalább olyan jó, mint a mostani, és kérdésenként kb. 1,6 cent a 4 cent helyett. Az újabb olcsó modell 0,3 centért közel van hozzá: a vak párjaid mutatják meg, elég-e az is.',
    basis: '20 kérdés, vak bíró. A független ellenőrzés itt nem látott nagy különbséget a modellek között.' },
  chat_actions: { name: 'Chat: egyszerű kérés és akciókártya', rec: 'L6', conf: 'biztos',
    why: 'Gép mérte: 79 beszélgetésből 75-ben adott jó kártyát, a mostani 73 helyett, fele áron.',
    basis: '79 rövid beszélgetés, gépi ellenőrzés: a várt kártya jött-e (vagy várt esetben egy sem).' },
  proactive_feed: { name: 'Napi kártyák', rec: 'T61', conf: 'biztos',
    why: 'Mindkét bíró szerint egyértelműen ez a legjobb. Drágább a mostaninál (1,2 cent a 0,25 helyett), de havonta egy felhasználónál is csak kb. 1 dollár. A napi kártyák időzítője most ki van kapcsolva.',
    basis: '12 helyzet (súly, alvás, reggel, emberek…), vak bíró; a független ellenőrzés 6-ból 5 helyzetben ugyanezt választotta.' },
  proactive_weekly_review: { name: 'Heti áttekintés', rec: 'T61', conf: 'valószínű',
    why: 'A mostani olcsó modell itt gyenge. Havonta csak 4–5 áttekintés készül, így a jobb modell havi 6 centbe kerül.',
    basis: '4 hét, vak bíró: kis minta. A független ellenőrzés az erős vagy az újabb modelleket tette előre, a mostanit egyszer sem.' },
  proactive_memoir: { name: 'Emlékkönyv', rec: 'T61', conf: 'bizonytalan',
    why: 'A bíró szerint ez a legjobb, de a független ellenőrzés az olcsót is jónak látta. Havonta 4–5 darab, a különbség havi 2 cent.',
    basis: '4 hét, vak bíró: kis minta.' },
  character: { name: 'Jellemrajz (napi megfigyelés)', rec: 'L6', conf: 'valószínű',
    why: 'Az újabb olcsó modell jobb a mostaninál és még olcsóbb is. A közepes alig jobb, de tizenötször drágább.',
    basis: '4 nap, vak bíró: kis minta.' },
  companion_fact_merge: { name: 'Tények összefésülése', rec: 'L6-low', conf: 'biztos',
    why: 'Gép mérte: 20-ból 19 jó döntés, ugyanannyi, mint most, fele áron és gyorsabban.',
    basis: '20 ténypár (10 ugyanazt jelenti, 10 nem), gépi ellenőrzés.' },
  companion_profile: { name: '„Rólad tanultam” profil', rec: 'T61', conf: 'bizonytalan',
    why: 'A bíró szerint messze ez a legjobb, a független ellenőrzés viszont az olcsót választotta. Havonta 4 frissítés, a költség elhanyagolható (havi 1 cent).',
    basis: '4 felhasználó, vak bíró: kis minta, és a két bíró nem ért egyet.' },
  companion_hypothesis: { name: 'Hipotézisek és kétkedő ellenőrzés', rec: 'S62', conf: 'valószínű',
    why: 'Mindkét bíró szerint az erős modell a legjobb, és futásonként még olcsóbb is a mostaninál (10,4 cent a 12,7 helyett).',
    basis: '4 felhasználó, vak bíró; a független ellenőrzés mind a 3 mintájában ugyanezt választotta.' },
  meal_draft: { name: 'Étel felismerése szövegből', rec: 'L6', conf: 'biztos',
    why: 'Gép mérte: átlagosan 11%-ot téved a kalóriában a mostani 14% helyett, fele áron.',
    basis: '20 ételleírás, a kalória eltérése a táblázati értéktől (a pontszám: 100 mínusz a középső eltérés %-ban).' },
};

const features = summary.features.map((f) => ({ ...f, ...review[f.feature] }));
const monthly = (pick) => features.reduce((s, f) => s + (f.rows.find((r) => r.arm === pick(f))?.monthlyUsd ?? 0), 0);
const now = monthly((f) => f.current);
const after = monthly((f) => f.rec);
const better = features.filter((f) => f.rows.find((r) => r.arm === f.rec).quality > f.rows.find((r) => r.arm === f.current).quality).length;
const fmt = (v) => v.toFixed(2).replace('.', ',');
const trialUsd = 0.72;
const total = summary.spend.totalUsd + trialUsd;

const figs = [
  { v: `−${Math.round((1 - after / now) * 100)}%`, l: `havi AI-költség a tíz funkción (${fmt(now)} → ${fmt(after)} USD, kitalált adatokon)` },
  { v: `${better} / ${features.length}`, l: 'funkcióban jobb az ajánlott modell a vak bíró szerint, a többiben azonos' },
  { v: `${fmt(total)} USD`, l: 'volt a mérés teljes ára, próbafutásokkal (keret: 15 USD)' },
];

const show = (feature, text) => {
  if (feature === 'character') return text.replace(/\[[^\]]*\]\s*/g, '');
  if (feature === 'companion_hypothesis' || feature === 'meal_draft') {
    try {
      const list = JSON.parse(text);
      return list.map((x) => feature === 'meal_draft'
        ? `• ${x.name}, ${x.amount} ${x.unit}: ${x.kcal} kcal`
        : `• ${x.title}\n  ${x.observation ?? ''}${x.skeptic ? `\n  Kétkedő: ${typeof x.skeptic === 'string' ? x.skeptic : (x.skeptic.reasoning ?? '')}` : ''}`).join('\n');
    } catch { return text; }
  }
  return text;
};
const pairData = pairs.map((p) => ({ n: p.n, name: review[p.feature].name, input: p.input,
  A: show(p.feature, p.A), B: show(p.feature, p.B) }));

const method = [
  'Négy kitalált felhasználó, egyenként négy hétnyi alvással, súllyal, edzéssel, étkezéssel, hangulattal és naplóval. A te adataid nem szerepelnek.',
  'Hat beállítás: ' + Object.values(arms).join(', ') + '. Az erős modell csak a heti áttekintésen és a hipotéziseken indult, mert a kártyás chatet a mostani bekötésünkkel nem tudja.',
  'Gép mérte: akciókártyák (79 beszélgetés), tények összefésülése (20 pár), étel kalóriája (20 leírás). A szöveges funkciókat az OpenAI legerősebb modellje (6.3 Astra) pontozta vakon, négy szempont szerint: igaz-e az adatok alapján, betartja-e Boop szabályait, hasznos-e, jó-e a magyarsága.',
  'Fontos: a bíró az újabb generáció válaszait jobban kedveli. Egy független, Claude-alapú ellenőrzés 22 mintán az újabb modellek előnyét kb. 6 pontnak látta, a bíró kb. 16-nak. Ezért egy ajánlás akkor „biztos”, ha gép mérte vagy a két bíró egyetért; különben „valószínű” vagy „bizonytalan”.',
  'A 4 elemes funkciók (heti áttekintés, emlékkönyv, jellemrajz, profil, hipotézis) kis minták: egy-két jobb vagy rosszabb válasz sokat mozdít a pontszámon.',
  'A havi összegek kitalált felhasználókon készültek, akiknek kevesebb adatuk van, mint egy valódi felhasználónak, ezért a valódi összegek nagyobbak. A modellek közti arány számít. Átlagos felhasználó: napi 15 chatkérdés (fele mély kérdés, fele egyszerű kérés), napi 4 étkezés, éjszakánként egy hipotézis-futás.',
  'Az ételfotó-felismerést nem mértük, mert nincs kitalált fotónk.',
  'A mérés egy paranccsal megismételhető, például ha új modell jön. Ez a munka modellt nem cserélt; amit jóváhagysz, az külön tervvel megy élesbe.',
];

const data = { arms, figs, features, pairs: pairData, method };
const html = fs.readFileSync(new URL('page_template.html', dir), 'utf8')
  .replace('/*DATA*/null', JSON.stringify(data).replace(/</g, '\\u003c'));
fs.writeFileSync(new URL('index.html', dir), html);
console.log(`index.html written: now ${fmt(now)} USD/month -> ${fmt(after)} USD/month, ${better} better, spend ${fmt(total)} USD`);
