import argparse,os,sys,json,tempfile,uuid,hashlib,http.client,signal,re
from pathlib import Path
from contextlib import closing
here=Path(__file__).resolve().parent
engine=here.parent/'engine'
if not engine.is_dir():engine=here.parents[1]
if not all((engine/f).is_file() for f in ('studio.py','dispatch.py','meter.py','cherry_api.py')):
    raise SystemExit('缺少本机调度工程，主控接手')
sys.path[:0]=[str(here),str(engine)]
import ability,sqlite3,team
ability.path=team.root/"ability.sqlite"
import studio,meter,dispatch,turn,subprocess,time

def publish(file,data):
    tmp=file.with_suffix('.'+uuid.uuid4().hex)
    tmp.write_text(json.dumps(data))
    tmp.replace(file)
LEVELS=('eco','balanced','precision')
def policy(level,agent,review,core):
    if core and level!='eco':
        return '关键模块由 Codex 主控完成'
    if level=='precision' and agent=='cherry' and not review:
        return '精研档仅允许 DeepSeek 独立审查，开发交给 Codex'
    if level=='precision' and agent=='local' and review:
        return '精研审查由 Codex 负责，可用 DeepSeek 辅助'
    return None
def confirm():
    chooser=Path.home()/'Applications/Studio PrismAura.app/Contents/MacOS/StudioPrismAura'
    try:
        choice=subprocess.run([str(chooser),'--choose'],capture_output=True,text=True,check=True).stdout.strip()
    except subprocess.CalledProcessError as e:
        if e.returncode==2:raise SystemExit('已取消，未启动任务')
        raise SystemExit('确认弹窗失败，未启动任务')
    except OSError:
        raise SystemExit('无法打开确认弹窗，未启动任务')
    try:ability.scale(choice)
    except ValueError:raise SystemExit('协作程度未确认，未启动任务')
    return choice

def launch(d,level):
    pref=Path.home()/'Library/Application Support/Wenkai Studio/style.txt'
    try:name=pref.read_text().strip()
    except OSError:name='PrismAura'
    if name not in ('Prism','PrismPet','PrismCyber','PrismAura'):name='PrismAura'
    app=Path.home()/f'Applications/Studio {name}.app'
    publish(d/'quality.json',level)
    publish(d/'start.json',dict(thread=os.getenv('CODEX_THREAD_ID',''),confirmed=True))
    publish(d.parent/'wk-collaboration-active.json',d.name)
    print('QUALITY='+level,file=sys.stderr)
    if os.getenv('COLLAB_NO_WINDOW')!='1':
        try:
            subprocess.run(['/usr/bin/open','-g',str(app)],timeout=5,check=True,stdout=subprocess.DEVNULL)
        except (OSError,subprocess.SubprocessError):
            print('小窗未打开，调度可继续',file=sys.stderr)
def quality(d):
    try:
        mark=json.loads((d/'start.json').read_text())
        level=json.loads((d/'quality.json').read_text())
    except (OSError,ValueError):raise SystemExit('未确认协作程度')
    try:ability.scale(level)
    except (TypeError,ValueError):raise SystemExit('未确认协作程度')
    if not isinstance(mark,dict) or mark.get('confirmed') is not True:
        raise SystemExit('未确认协作程度')
    return level
def phase(d,state,seconds):
    publish(d/'phase.json',dict(state=state,until=time.time()+seconds))

def probe(agent):
    if agent in studio.team:
        v=studio.team[agent]
        try:return v['model'] in team.catalog(v['provider'])
        except Exception:return False
    local=agent=='local'
    c=http.client.HTTPConnection('127.0.0.1',11434 if local else 23333,timeout=2)
    try:
        c.request('GET','/api/tags' if local else '/v1/models')
        r=c.getresponse()
        if r.status!=200:return False
        d=json.load(r)
        if local:return any(x.get('name')=='qwen3.5:9b' for x in d['models'])
        from cherry_api import MODEL
        return any(x.get('id')==MODEL for x in d['data'])
    except (OSError,ValueError,KeyError,TypeError,http.client.HTTPException,AttributeError):return False
    finally:c.close()

def main():
    os.umask(0o077)
    p=argparse.ArgumentParser()
    p.add_argument('op',choices=['picker','roster','configure','catalog','logo','start','quality','plan','reject','submit','run','show','approve','fix','report','post','check'])
    p.add_argument('run',nargs='?');p.add_argument('arg',nargs='?')
    p.add_argument('--kind',choices=['text','logic','code','review'])
    p.add_argument('--difficulty',type=float)
    p.add_argument('--core',action='store_true')
    p.add_argument('--review',action='store_true')
    p.add_argument('--public',action='store_true')
    a=p.parse_args()
    if a.op in ('picker','roster','configure','catalog','logo','check'):
        try:
            if a.op=='catalog':
                if a.run not in ('local','cherry'):p.error('local 或 cherry')
                print(json.dumps(team.catalog(a.run)));return
            if a.op=='picker':rows=team.picker()
            elif a.op=='configure':rows=team.register(json.load(sys.stdin))
            elif not team.config.exists():print('FIRST_USE');return
            else:
                if a.op=='logo':team.logo(a.run,a.arg)
                rows=team.read()
            team.configure(rows)
            print(json.dumps({v['id']:probe(v['id']) for v in rows} if a.op=='check' else rows,ensure_ascii=False));return
        except Exception as e:
            p.error(str(e) if type(e) in (ValueError,RuntimeError) else '模型配置失败，请检查服务和配置格式')
    project=hashlib.sha256(os.fsencode(os.getcwd())).hexdigest()[:16]
    run=uuid.uuid4().hex if a.op=='start' else a.run
    if not run or not re.fullmatch('[a-f0-9]{32}',run):p.error('需要运行号')
    d=Path(tempfile.gettempdir())/('collab-'+project+'-'+run)
    if a.op=='start':
        if not team.config.exists():p.error('FIRST_USE 请先询问用户要添加哪些协作模型，可选择仅 Codex')
        try:rows=team.read()
        except Exception:p.error('模型名单损坏，请恢复或重新配置')
        level=confirm()
        d.mkdir(mode=0o700)
        team.write(d/"models.json",rows)
    if not d.is_dir() or d.is_symlink() or d.stat().st_uid!=os.getuid():p.error('请返回原项目目录并核对运行号')
    os.environ.update(RUN_ID=run,TRACE_DIR=str(d),PROJECT=project)
    studio.DB=d/'queue.db'
    team.configure(team.read(d/'models.json') if (d/'models.json').exists() else team.normalize(team.legacy))
    if a.op=='start':turn.capture(d,init=True);launch(d,level);print(run);return
    if a.op in ('submit','fix','run'):quality(d)
    if a.op=='quality':print(quality(d));return
    if a.op=='plan':print(json.dumps(ability.limits(d,quality(d))));return
    if a.op in ('report','post'):
        try:print('Scores',ability.learn(d,True))
        except (OSError,sqlite3.Error):print('分数暂未写入，请在授权后重试报告',file=sys.stderr)
        if meter.path().exists():meter.export()
        counters=turn.capture(d,wait=a.op=='post')
        print(d,counters or '主控用量未知')
        if (d/'summary.json').exists():print((d/'summary.json').read_text())
        return
    with closing(studio.connect()) as db:
        if a.op!='submit':
            row=db.execute('select * from jobs where id=?',(int(a.arg),)).fetchone()
            if not row:p.error('任务不存在')
            agent=row['agent']
        else:agent=a.arg
        if agent not in studio.team:p.error('本轮未配置该模型')
        provider=studio.team[agent]['provider']
        if a.op=='reject':
            with db:
                if not db.execute("update jobs set state='failed' where id=? and state='review'",(row['id'],)).rowcount:p.error('只能拒收待验收结果')
                (d/f"reject-{row['id']}").touch()
            return
        if a.op in ('submit','fix'):
            review=a.review or (a.op=='fix' and (d/f'review-{row[0]}').exists())
            if a.kind=='review':review=True
            level=quality(d)
            x=ability.scale(level)
            reason=policy('precision' if x>=.85 else 'balanced' if x>=.4 else 'eco',provider,review,a.core)
            if reason:p.error(reason)
            if provider=='cherry' and not a.public:p.error('请先确认公开契约或交主控')
            task=sys.stdin.read().strip()
            if not task or len(task)>6000 or re.search(r'密码|病历|隐私|凭据|密钥|/Users/|PRIVATE KEY|sk-[\w-]{15}',task):p.error('请主控处理')
            if not probe(agent):raise SystemExit('服务或模型不可用，主控接手')
            with meter.span('派单','script','submit') as ev,db:
                db.execute('begin immediate')
                prev=None
                if a.op=='fix':
                    src=d/f"contract-{row['id']}.json"
                    contract=json.loads(src.read_text()) if src.exists() else dict(kind='text',cost=0)
                    review=contract['kind']=='review'
                    prev=row['id']
                    if row['previous'] or row['state'] not in ('review','failed') or db.execute('select 1 from jobs where previous=?',(prev,)).fetchone():p.error('无法再次返工，主控接手')
                    db.execute("update jobs set state='failed' where id=?",(prev,))
                    if row['state']=='review':(d/f'reject-{prev}').touch()
                else:
                    kind='review' if review else a.kind or ('text' if provider=='local' else 'code')
                    diff=a.difficulty if a.difficulty is not None else (15 if kind=='text' else 30)
                    try:contract=ability.decide(d,db,level,agent,kind,diff,a.core)
                    except ValueError as e:p.error(str(e))
                i=db.execute('insert into jobs(agent,task,previous) values(?,?,?)',(agent,task,prev)).lastrowid
                publish(d/f'contract-{i}.json',contract)
                ev['task_id']=str(i)
            if review or (prev and (d/f'review-{prev}').exists()):(d/f'review-{i}').touch()
            phase(d,'分配任务',2)
            print(i);return
        if a.op=='run':
            if row['state']!='pending':p.error('不可重复领取')
            os.environ.update(STAGE='返工' if row['previous'] else ('模型审查' if (d/f'review-{row[0]}').exists() else '执行'),CHERRY_LIMIT='6144')
            def stop(*args):raise TimeoutError('限时已到，主控接手')
            signal.signal(signal.SIGALRM,stop);signal.alarm(100)
            try:print(studio.run(row['id']))
            finally:signal.alarm(0)
            return
        if a.op=='show' and row['state']=='review':phase(d,'检查中',30)
        if a.op=='approve':phase(d,'工作中',1)
        sys.argv=['studio.py',a.op,str(row['id'])]
        return studio.main()
if __name__=='__main__':main()
