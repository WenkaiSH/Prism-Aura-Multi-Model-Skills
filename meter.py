import os,time,json,uuid,contextvars,contextlib,collections,csv
from pathlib import Path
DEFAULT_RUN=uuid.uuid4().hex
active=contextvars.ContextVar('usage',default=None)
def path():
    return Path(os.environ.get('TRACE_DIR',str(Path(__file__).parent/'tasks')))/'calls.jsonl'
def now():return time.time()
def usage(agent,u):
    r=active.get()
    if r is None:return
    if isinstance(u,list): u=dict(zip(['input_tokens','output_tokens'],u))
    u=u or {}
    r.update(input=u.get('input_tokens',u.get('prompt_tokens',u.get('prompt_eval_count'))),
             output=u.get('output_tokens',u.get('completion_tokens',u.get('eval_count'))),
             cached=u.get('cached_input_tokens',(u.get('prompt_tokens_details') or {}).get('cached_tokens')),
             reasoning=u.get('reasoning_output_tokens',(u.get('completion_tokens_details') or {}).get('reasoning_tokens')))
def emit(r):
    p=path();p.parent.mkdir(exist_ok=True,parents=True)
    with p.open('a') as f:f.write(json.dumps(r,ensure_ascii=False)+'\n')
@contextlib.contextmanager
def span(stage,agent,task,source=None,model=None):
    z=0 if agent=='script' else None
    r=dict(run_id=os.environ.get('RUN_ID',DEFAULT_RUN),project=os.getenv('PROJECT','studio'),task_id=str(task),stage=stage,agent=agent,model=model or {'local':'qwen3.5:9b','cherry':'deepseek-v4.1-flash-1214','codex':'CLI default','script':'none'}.get(agent,'unknown'),call_id=uuid.uuid4().hex,start=now(),input=z,output=z,cached=z,reasoning=z,success=False,source=source or {'local':'Ollama generate','cherry':'Cherry usage','codex':'exec --json turn.completed'}.get(agent,'program'))
    token=active.set(r)
    try:
        yield r
        r['success']=True
    finally:
        active.reset(token);r['end']=now();r['seconds']=round(r['end']-r['start'],4);emit(r)
def cli(stdout):
    turns=[]; seen=set()
    for line in stdout.splitlines():
        try:e=json.loads(line)
        except ValueError:continue
        if e.get('type')=='turn.completed':
            tid=e.get('turn_id') or e.get('id')
            if tid and tid in seen:continue
            seen.add(tid)
            turns.append(e.get('usage') or {})
    if turns:usage('codex',{k:sum(t[k] for t in turns) for k in turns[0] if all(isinstance(t.get(k),int) for t in turns)})
def report(rows):
    rows=list({(r['run_id'],r['call_id']):r for r in rows}.values())
    def count(rs):
        known=[r for r in rs if r['input']!=None and r['output']!=None]
        return dict(tokens=sum(r['input']+r['output'] for r in known),unknown=len(rs)-len(known),failed=sum(not r['success'] for r in rs))
    out=count(rows)
    timed=[r for r in rows if r['start'] is not None and r['end'] is not None]
    out.update(seconds=round(max(r['end'] for r in timed)-min(r['start'] for r in timed),2) if timed else None,rework=sum(r['stage']=='返工' for r in rows))
    for k in ['stage','model']:
        out[k]={}
        for v in sorted(set(r[k] for r in rows)):
            x=count([r for r in rows if r[k]==v])
            x['known_pct']=round(x['tokens']*100/out['tokens'],2) if out['tokens'] else None
            out[k][v]=x
    return out
def export():
    rows=[json.loads(l) for l in path().read_text().splitlines()]
    rows=list({(r['run_id'],r['call_id']):r for r in rows}.values())
    with path().with_suffix('.csv').open('w') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
    data={run:report([r for r in rows if r['run_id']==run]) for run in set(r['run_id'] for r in rows)}
    path().with_name('summary.json').write_text(json.dumps(data,ensure_ascii=False,indent=2))
if __name__=='__main__':export()
