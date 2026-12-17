"""Paired Sonnet/Opus replay of the owner's archived council chair inputs (mezo-0wmg5, 2026-12-16).

Recovered from the Codex session that ran it; see council-chair.md. READ-ONLY on production (BEGIN READ ONLY), nothing
is written back. It sends the owner's REAL council inputs to the Anthropic API and costs about $4.30: run it only with
the owner's explicit OK. It prints aggregates only (the original also printed the rulings' reasons for the votes that
differed; that part is removed because the reasons contain personal data). The row count is asserted (16 on that day).
"""
import json,os,subprocess,re,urllib.request,urllib.error,time,concurrent.futures as cf,statistics as st,threading,datetime
sql="""BEGIN READ ONLY;select json_build_array(system_prompt,user_message,status) from llm_log_history where created_by in (select id from app_user where role='OWNER') and feature='character' and operation like 'integrat%' and operation in ('integrate','integrate-complex') and not truncated and system_prompt like 'KARAKTER-INTEGRATOR%' and user_message is not null and coalesce(tool_rounds,0)=0 and coalesce(length(conversation_history::text),0)=0 order by created_at limit 30;COMMIT;"""
raw=subprocess.check_output(['kubectl','--kubeconfig='+os.path.expanduser('~/.kube/mezo-k3s.yaml'),'-n','mezo','exec','postgres-0','--','psql','-XAtq','-v','ON_ERROR_STOP=1','-U','mezo','-d','mezo','-c',sql])
rows=[json.loads(line) for line in raw.splitlines()]
assert len(rows)==len(set(u for s,u,v in rows))==16
P={};V={}
for i,(s,u,status) in enumerate(rows):
 P[i]=re.findall(r'^P\d+\. (.+)',u,re.M)
 V[i]={int(k):v for k,v in re.findall(r'^P(\d+): (KEEP|WEAKEN|KILL)',u,re.M)}
 assert len(P[i])>0 and len(s)<3000 and len(u)<40000
print('sample',[(i+1,len(P[i]),len(V[i]),v) for i,(s,u,v) in enumerate(rows)])
M=['sonnet','opus'];lock=threading.Lock();spent=0;out={};allcalls=[]
def run(t):
 global spent
 i,m,r=t
 s,u,status=rows[i]
 rate=2 if m=='sonnet' else 4
 with lock:
  if spent>5.9:return
  spent+=.55
 model='claude-'+m+'-5-5'
 body=dict(model=model,max_tokens=16000,thinking={'type':'adaptive'},output_config={'effort':'high'},system=s,messages=[dict(role='user',content=u)])
 req=urllib.request.Request('https://api.anthropic.com/v1/messages',data=json.dumps(body).encode(),headers={'Content-Type':'application/json','anthropic-version':'2023-06-01','x-api-key':os.environ['ANTHROPIC_API_KEY']})
 for attempt in range(5):
  start=time.monotonic()
  try:
   with urllib.request.urlopen(req,timeout=210) as f:d=json.load(f)
   break
  except urllib.error.HTTPError as e:
   print('HTTP',t,e.code)
   if e.code not in [429,529,503] or attempt==4:return
   time.sleep(min(75,max(5*2**attempt,float(e.headers.get('retry-after','10')))))
 elapsed=round(time.monotonic()-start,2)
 z=d['usage']; cost=rate*(z['input_tokens']+5*z['output_tokens']+1.25*z.get('cache_creation_input_tokens',0)+.1*z.get('cache_read_input_tokens',0))/1e6
 with lock:
  spent+=cost-.55
  allcalls.append((i,m,r,cost,elapsed))
 assert d['model']==model
 a=''.join(b['text'] for b in d['content'] if b['type']=='text')
 strict=True
 try:b=json.loads(a)
 except ValueError:
  strict=False;b=json.loads(a[a.index('{'):a.rindex('}')+1])
 L=sorted(b['rulings'],key=lambda x:x['index'])
 assert [x['index'] for x in L]==list(range(len(P[i])))
 assert all(type(x['accept'])==bool for x in L)
 F=b.get('followups') or []
 bad=sum(not (type(x.get('confidence')) in (int,float) and 0<=x['confidence']<=1 and type(x.get('dissent'))==bool and x.get('reason') and x.get('note') in [None,'DUPLICATE','NOT_FOR_DOSSIER','REHOME','CONTRADICTS']) for x in L)
 date=re.search('ütemezéséhez: ([-0-9]+)',u)
 wrong=sum(f.get('index') not in range(len(L)) or not f.get('question') or not f.get('requiredEvidence') or (date is not None and str(f.get('dueOn'))<=date[1]) for f in F)
 out[t]=(L,len(F),bad,wrong,strict)
 print('done',i+1,m,r,elapsed,round(cost,6),len(L),len(F),bad,wrong,strict)
def batch(ids,r):
 with cf.ThreadPoolExecutor(max_workers=4) as pool:
  jobs={pool.submit(run,(i,m,r)):(i,m,r) for i in ids for m in M}
  for j in cf.as_completed(jobs):
   if j.exception():print('exception',jobs[j],type(j.exception()).__name__)
batch(range(16),0)
batch(range(1,16,2),1)

print('total USD',sum(c[3] for c in allcalls))
I=[i for i in P if all((i,m,0) in out for m in M)]
R=[i for i in I if all((i,m,1) in out for m in M)]
def val(i,m,r=0):return out[i,m,r][0]
def summary(ids):
 print('sample',len(ids),sum(len(P[i]) for i in ids))
 for m in M:
  C=[c for c in allcalls if c[1]==m and not c[2] and c[0] in ids];T=sorted(c[4] for c in C)
  if not C: continue
  A=[(x,V[i].get(j),P[i][j]) for i in ids for j,x in enumerate(val(i,m))]
  H=[x for x,v,p in A if 'ÉRZÉKENY' in p and p.startswith(('NEW','UP')) and v not in ('KEEP','WEAKEN')]
  print(m,'cost,mean,medianTime,meanTime,maxTime',round(sum(c[3] for c in C),6),round(st.mean(c[3] for c in C),6),st.median(T),round(st.mean(T),2),max(T),'accepted',sum(x['accept'] for x,v,p in A),'critical',len(H),sum(x['accept'] for x in H),'dissentMismatch',sum(x.get('dissent')!=(x['accept']==(v=='KILL')) for x,v,p in A if v),'follow,bad,wrong,strict',[sum(out[i,m,0][k] for i in ids) for k in range(1,5)])
 print('same votes',sum(a['accept']==b['accept'] for i in ids for a,b in zip(val(i,M[0]),val(i,M[1]))),'same whole',sum(all(a['accept']==b['accept'] for a,b in zip(val(i,M[0]),val(i,M[1]))) for i in ids))
summary(I)
summary([i for i in I if rows[i][2]=='SUCCESS'])
for m in M:
 A=[(a,b) for i in R for a,b in zip(val(i,m),val(i,m,1))]
 print(m,'repeat',len(R),len(A),sum(a['accept']==b['accept'] for a,b in A),'whole',sum(all(a['accept']==b['accept'] for a,b in zip(val(i,m),val(i,m,1))) for i in R),'allcost',sum(c[3] for c in allcalls if c[1]==m))
