import json,os,time,sqlite3,tempfile,re,sys
from pathlib import Path
from contextlib import closing
sys.path.insert(0,str(Path.home()/'.agents/skills/collaboration-mode/scripts'))
import turn,team
base=Path(tempfile.gettempdir())
def get(p,default=None):
    try:return json.loads(p.read_text())
    except (ValueError,OSError):return default
def snapshot(d,ctrl):
    roster=get(team.config,[])
    if d and ctrl and ctrl.get('end') and get(d/'models.json',roster)!=roster:d=None;ctrl=None
    if d:
        roster=get(d/'models.json',roster)
    try:members=team.normalize(roster)
    except Exception:members=[]
    agents=[m['id'] for m in members]
    n=len(agents)
    states=['休息中']*(n+1)
    counts=[None]+[0]*n; caches=[None]+[0]*n
    status='等待协作'
    if d:
        status='本轮协作'
        if ctrl:
            status='已结束' if ctrl.get('end') else '协作中'
            u=ctrl.get('usage') or {}
            counts[0]=u.get('total_tokens'); caches[0]=u.get('cached_input_tokens')
            states[0]='休息中' if ctrl.get('end') else '工作中'
        else:states[0]='状态未知'
        if (d/'queue.db').exists():
            with closing(sqlite3.connect((d/'queue.db').as_uri()+'?mode=ro',uri=True,timeout=.3)) as db:
                rows=db.execute('select id,agent,state,previous from jobs order by id desc').fetchall()
        else:rows=[]
        log=d/'calls.jsonl'
        calls={}
        if log.exists():
            for line in log.read_text().splitlines():
                try:r=json.loads(line)
                except ValueError:continue
                if r.get('agent') in agents:calls[r['call_id']]=r
        for ix,agent in enumerate(agents,1):
            jobs=[r for r in rows if r[1]==agent]
            running=next((j for j in jobs if j[2]=='running'),None)
            if running:
                states[ix]='返工中' if running[3] else ('检查中' if (d/f'review-{running[0]}').exists() else '工作中')
            elif jobs and status!='已结束':
                states[ix]='排队中' if any(j[2]=='pending' for j in jobs) else '待验收' if any(j[2]=='review' for j in jobs) else '异常' if jobs[0][2]=='failed' else '休息中'
            for r in calls.values():
                if r['agent']!=agent:continue
                if r['input']==None or r['output']==None:counts[ix]=None
                elif counts[ix]!=None:counts[ix]+=r['input']+r['output']
                caches[ix]=None if caches[ix]==None or r['cached']==None else caches[ix]+r['cached']
        if status!='已结束':
            if any(j[2]=='review' for j in rows):states[0]='待检查'
            if any(j[2]=='pending' for j in rows):states[0]='分配任务'
            mark=get(d/'phase.json',{})
            if mark.get('until',0)>time.time():states[0]=mark['state']
            if time.time()- (d/'start.json').stat().st_mtime>86400 and not ctrl:states[0]='状态未知'
    return dict(names=['Codex']+[m['name'] for m in members],logos=['codex']+[m['logo'] for m in members],quality=get(d/'quality.json','balanced') if d else 'balanced',states=states,counts=counts,caches=caches,status=status,run=d.name[-6:] if d else '')
def watch():
    current=None;ctrl=None;stamp=None;path=None
    while True:
        try:
            name=get(base/'wk-collaboration-active.json','')
            if not re.fullmatch('collab-[a-f0-9]{16}-[a-f0-9]{32}',name):name=''
            d=base/name if name else None
            if d and (not d.is_dir() or d.is_symlink() or d.stat().st_uid!=os.getuid()):d=None
            if d!=current:
                current=d;ctrl=get(d/'turn.json') if d else None;stamp=path=None
                if d and ctrl:
                    os.environ['CODEX_THREAD_ID']=get(d/'start.json',{}).get('thread','')
                    path=turn.locate()
            if path and ctrl and not ctrl.get('end') and path.stat().st_mtime_ns!=stamp:
                stamp=path.stat().st_mtime_ns
                ctrl=turn.read(path,ctrl['turn']) or ctrl
            msg=snapshot(d,ctrl)
        except Exception:
            msg=snapshot(None,None);msg['status']='等待数据'
        print(json.dumps(msg,ensure_ascii=False),flush=True)
        time.sleep(1)
if __name__=='__main__':watch()
