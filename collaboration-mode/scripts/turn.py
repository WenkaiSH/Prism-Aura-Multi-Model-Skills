"""Read only counters bounded by one task in the active thread."""
import json,os,re,time
from pathlib import Path

def locate():
    thread=os.getenv('CODEX_THREAD_ID','')
    if not re.fullmatch('[0-9a-fA-F-]{36}',thread):return
    home=Path(os.getenv('CODEX_HOME',str(Path.home()/'.codex')))
    return next((home/'sessions').glob('*/*/*/rollout-*-'+thread+'.jsonl'),None)

def read(path,target=None):
    start=end=base=prev=last=first=None
    def rates(p):
        r=p.get('rate_limits') or {}
        return [(r.get(k) or {}).get('used_percent') for k in ('primary','secondary')]
    with path.open() as f:
        for line in f:
            if '"event_msg"' not in line or not any('"'+t+'"' in line for t in ('token_count','task_started','task_complete')):continue
            try:e=json.loads(line)
            except ValueError:continue
            if e.get('type')!='event_msg':continue
            p=e['payload'];t=p.get('type')
            if t=='task_started':
                if target and start:break
                if target and target!=p.get('turn_id'):continue
                start=e['timestamp'];tid=p.get('turn_id');base=prev;first=last=end=None
            elif t=='task_complete' and start and p.get('turn_id')==tid:
                end=e['timestamp']
                if target:break
            elif t=='token_count':
                u=(p.get('info') or {}).get('total_token_usage')
                if not u:continue
                prev=(u,rates(p))
                if start and not end:first=first or prev;last=prev
    if not start or not tid:return {}
    delta={}
    if base and last:
        for k in ['input_tokens','cached_input_tokens','output_tokens','reasoning_output_tokens','total_tokens']:
            a,b=last[0].get(k),base[0].get(k)
            delta[k]=a-b if isinstance(a,int) and isinstance(b,int) and a>=b else None
    return dict(turn=tid,start=start,end=end,usage=delta or None,used_percent=[r[1] if r else None for r in [base,first,last]],stage='混合/无法归类')
def capture(root,init=False,wait=False):
    info=root/'turn.json'
    try:
        path=locate()
        if not path:return None
        tid=None if init else json.loads(info.read_text())['turn']
        for i in range(151 if wait else 1):
            data=read(path,tid)
            if not data or (init and data['end']):return None
            tid=data['turn']
            tmp=root/('turn-%d.tmp'%os.getpid())
            tmp.write_text(json.dumps(data,ensure_ascii=False,indent=2));tmp.replace(info)
            if data['end'] or not wait or i==150:return data
            time.sleep(2)
    except (OSError,KeyError,ValueError):return None
