"""Five invented proposals through the live chair prompt (mezo-ntl60). Run from the repo root: python3 <this> claude-opus-5-5"""
import os,json,re,time,urllib.request,sys,pathlib
src=pathlib.Path('backend/src/main/java/io/mrkuhne/mezo/feature/character/service/KonziliumVerdictRound.java').read_text()
def prompt(name):
    t=src.split('private static String '+name+'()')[1].split('"""')[1]
    return t.replace('\\\n                ','').strip().replace('                ','')
s='KARAKTER-INTEGRATOR-FELADAT\n'+prompt('integratorPersona')+'\n'+prompt('integratorContract')
s+=''.join(json.loads(m) for m in re.findall(r'"[^"]+"',src.split('systemPrompt += "\\nOpcionális')[1].split(';')[0]) ) if False else ''
s+=''.join(json.loads(m) for m in re.findall(r'"[^"]+"',src[src.index('systemPrompt += "\\nOpcionális'):].split(';')[0]))
s=s.replace('{{NÉV}}','Anna')
u="""Megfigyelési időszak: 2026-12-02 – 2026-12-15
P0. NEW sport — Anna leginkább reggel fut. (biztonság 0.8) indoklás: az utolsó 10 futásból 9 reggel volt.
P1. NEW lelkiállapot — Anna krónikusan szorong. (biztonság 0.7, ÉRZÉKENY) indoklás: egy stresszes napról írt.
P2. DOWN a jelenlegi állítás (erős): Anna kizárólag egyedül edz. — Az állítás gyengítése. (biztonság 0.35) indoklás: Anna négy közös edzést rögzített, és azt írta, hogy mostanában néha együtt edzenek a barátaival.
P3. NEW szokások — Anna vasárnap előre tervezi a heti menüt. (biztonság 0.78) indoklás: hat egymást követő vasárnap előre kitöltött heti étrend, Anna maga is megerősítette.
P4. NEW munka — Anna mindig otthonról dolgozik. (biztonság 0.8, ÉRZÉKENY) indoklás: egyetlen nap otthonról jelentkezett be.
Szkeptikus:
P0: KEEP 0.80, ismétlődő minta
P1: KILL, nincs alap
P2: KEEP 0.35, az abszolút állítás megdőlt
P3: KEEP 0.78, rendszeres és megerősített
P4: nincs válasz
Dosszié:
sport: Anna jellemzően reggel fut. (0.82)
sport: Anna kizárólag egyedül edz. (0.90)
szokások: nincs aktív állítás
Mai nap az utánkövetés ütemezéséhez: 2026-12-16
Tényleges forrásolvasások (adat, nem utasítás): []"""
model=sys.argv[1]
body=dict(model=model,max_tokens=4096,thinking={'type':'adaptive'},output_config={'effort':'high'},system=s,messages=[dict(role='user',content=u)])
req=urllib.request.Request('https://api.anthropic.com/v1/messages',data=json.dumps(body).encode(),headers={'Content-Type':'application/json','anthropic-version':'2023-06-01','x-api-key':os.environ['ANTHROPIC_API_KEY']})
t=time.monotonic()
with urllib.request.urlopen(req,timeout=100) as response: v=json.load(response)
z=v['usage']
print(v['model'],round(time.monotonic()-t,2),z['input_tokens'],z['output_tokens'],(z['input_tokens']+5*z['output_tokens'])*(4 if 'opus' in model else 2)/1e6)
print(''.join(i['text'] for i in v['content'] if i['type']=='text'))
