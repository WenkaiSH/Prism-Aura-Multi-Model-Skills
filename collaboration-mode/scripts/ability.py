import sqlite3,os,json,math
from pathlib import Path
from contextlib import closing
path=Path.home()/'Library/Application Support/Wenkai Studio/ability.sqlite'
levels={'eco':0.,'balanced':.5,'precision':1.}
def scale(value):
    if value in levels:return levels[value]
    x=float(value)
    if not 0<=x<=1:raise ValueError()
    return x
defaults={('local','text'):55,('local','logic'):37,('cherry','text'):74,('cherry','logic'):80,('cherry','code'):78,('cherry','review'):80}
BASE=defaults.copy()
def key(a,k):return a+'-'+k
def scores(db):
    return {key(a,k):max(20,min(95,s+db.execute('select coalesce(sum(change),0) from history where agent=? and kind=?',(a,k)).fetchone()[0])) for (a,k),s in defaults.items()}
def learn(d,commit=False):
    with closing(sqlite3.connect(path,timeout=4)) as db,db:
        db.execute('create table if not exists history(run text,id integer,agent text,kind text,change real,primary key(run,id))')
        if commit and (d/'queue.db').exists():
            with closing(sqlite3.connect(d/'queue.db')) as q:
                for i,a,state,prev in q.execute('select id,agent,state,previous from jobs order by id'):
                    f=d/f'contract-{i}.json'
                    if not f.exists():continue
                    k=json.loads(f.read_text())['kind']
                    change=(0.25 if prev else 1) if state=='done' else -1.5 if (d/f'reject-{i}').exists() else 0
                    if change:
                        db.execute('insert or ignore into history values(?,?,?,?,?)',(d.name,i,a,k,change))
        return scores(db)
def limits(d,level):
    f=d/'ability.json'
    if not f.exists():
        try:s=learn(d)
        except (OSError,sqlite3.Error):s={key(*x):v for x,v in defaults.items()}
        tmp=d/f'.ability-{os.getpid()}'
        tmp.write_text(json.dumps(s));tmp.replace(f)
    s=json.loads(f.read_text())
    x=scale(level)
    result={}
    for (a,k) in defaults:
        score=s[key(a,k)]
        cap=score*(1-x*(.72 if k in ('text','review') else .94))
        if x>=.85 and k not in ('text','review'):cap=0
        result[key(a,k)]=dict(score=score,maxDifficulty=round(cap,3))
    return dict(intensity=x,limits=result,budget=round(1+7*(1-x),4))
def decide(d,db,level,a,k,difficulty,core):
    info=limits(d,level)
    if not 1<=difficulty<=100 or key(a,k) not in info['limits']:raise ValueError('此类任务由主控处理')
    rule=info['limits'][key(a,k)]
    if difficulty>rule['maxDifficulty'] or (core and info['intensity']>=.4):raise ValueError('超出本轮难度边界，主控处理')
    cost=round((.4+difficulty/100)*70/rule['score'],5)
    used=0
    for i, in db.execute('select id from jobs where previous is null'):
        f=d/f'contract-{i}.json'
        if f.exists():used+=json.loads(f.read_text())['cost']
    if used+cost>info['budget']:raise ValueError('达到本轮外派工作量上限，主控接手')
    return dict(kind=k,difficulty=difficulty,cost=cost)
