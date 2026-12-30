#!/usr/bin/env python3
import argparse, json, os, shutil, sqlite3, subprocess, tempfile, urllib.request
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing

ROOT=Path(__file__).resolve().parent
DB=ROOT/'tasks'/'studio.db'
DSH='/Applications/DeepSeek Harness.app/Contents/Resources/runtime/cli/bin/dsh'
CODEX=shutil.which('codex') or '/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex'
roles={'local':'本地整理员，负责分类与摘要','dsh':'工程师，负责算法与实现方案','codex':'审查员，负责找出缺陷并提出测试'}
roles["cherry"]="方案分析员，负责方案比较与风险分析"
def connect():
    DB.parent.mkdir(exist_ok=True)
    c=sqlite3.connect(DB,timeout=15)
    c.row_factory=sqlite3.Row
    c.execute("""create table if not exists jobs(
      id integer primary key, agent text, task text, state text default 'pending',
      result text default '', previous integer, created text default current_timestamp,
      updated text default current_timestamp)""")
    return c

import meter
def record_usage(agent,usage):
    meter.usage(agent,usage)

team={}
def execute(agent,task):
    info=team.get(agent,{})
    provider=info.get('provider',agent)
    requested=info.get('model')
    if requested:
        event=meter.active.get()
        if event is not None:
            event.update(model=requested,source='Ollama generate' if provider=='local' else 'Cherry usage')
    if provider not in roles:raise ValueError('未知模型')
    prompt=roles[provider]+'。只返回文本，不使用工具，不读取文件。\n'+task
    if provider=="cherry":
        import cherry_api
        answer,usage,_=cherry_api.request(prompt,model=requested or cherry_api.MODEL,max_tokens=int(os.getenv("CHERRY_LIMIT","2048")))
        record_usage(agent,usage)
        return answer
    if provider=='local':
        data=json.dumps(dict(model=requested or 'qwen3.5:9b',prompt=prompt,stream=False,think=False,
                             options=dict(num_ctx=4096,temperature=0))).encode()
        req=urllib.request.Request('http://127.0.0.1:11434/api/generate',data,{'Content-Type':'application/json'})
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(req,timeout=240) as r:
            data=json.load(r)
            record_usage(agent,data)
            return data['response'].strip()
    with tempfile.TemporaryDirectory() as wd:
        out=Path(wd)/'answer'
        cmd=([DSH,'headless','--permission-mode','read-only','--approval-policy','never','-'] if agent=='dsh'
             else [CODEX,'exec','--json','--ephemeral','--skip-git-repo-check','-s','read-only','-o',str(out),'-'])
        p=subprocess.run(cmd,input=prompt,text=True,capture_output=True,cwd=wd,timeout=300)
        if agent=='codex': meter.cli(p.stdout)
        if p.returncode:
            if 'MISSING_CREDENTIAL' in p.stderr: raise RuntimeError('DSH 缺少 DEEPSEEK_API_KEY')
            raise RuntimeError(f'{agent} exit {p.returncode} '+ ('请检查登录' if '401' in p.stderr else '请检查 CLI 配置与网络'))
        return (p.stdout if agent=='dsh' else out.read_text()).strip()

def run(i):
    with closing(connect()) as c:
        with c:
            if not c.execute("update jobs set state='running',updated=current_timestamp where id=? and state='pending'",(i,)).rowcount:
                return '未领取'
        row=c.execute('select * from jobs where id=?',(i,)).fetchone()
        try:
            stage=os.getenv('STAGE') or ('返工' if row['previous'] else '执行' if row['agent']=='local' else '混合/无法归类')
            with meter.span(stage,row['agent'],i):
                answer=execute(row['agent'],row['task'])
                if row['agent']=='local' and row['task'].startswith('素材整理：'):
                    from media_filter import guard
                    answer=guard(row['task'],answer)
                if not answer: raise ValueError('空结果')
            state='review'
        except (Exception,KeyboardInterrupt) as e:
            state,answer='failed',type(e).__name__+' '+str(e)[:300]
        with c:
            c.execute("update jobs set state=?,result=?,updated=current_timestamp where id=? and state='running'",(state,answer,i))
        return state

def main():
    p=argparse.ArgumentParser()
    sub=p.add_subparsers(dest='op',required=True)
    a=sub.add_parser('add')
    a.add_argument('agent',choices=roles)
    a.add_argument('task')
    sub.add_parser('list')
    h=sub.add_parser('deliver')
    h.add_argument('id',type=int)
    h.add_argument('result')
    for name in ('show','approve','retry','recover'):
        sub.add_parser(name).add_argument('id',type=int)
    sub.add_parser('run').add_argument('ids',nargs='+',type=int)
    a=p.parse_args()
    if a.op=='run':
        with ThreadPoolExecutor(2) as pool:
            states=list(pool.map(run,a.ids))
        for i,s in zip(a.ids,states): print(i,s)
        return int(any(s!='review' for s in states))
    with closing(connect()) as c,c:
        if a.op=='add':
            print(c.execute('insert into jobs(agent,task) values (?,?)',(a.agent,a.task)).lastrowid)
        elif a.op=='deliver':
            if not a.result.strip() or not c.execute("update jobs set state='review',result=?,updated=current_timestamp where id=? and state='handoff'",(a.result,a.id)).rowcount:
                raise SystemExit('交付内容为空或任务状态不符')
        elif a.op=='list':
            for row in c.execute('select id,agent,state,previous,updated,substr(task,1,36) from jobs order by id desc'):
                print(*row)
        elif a.op=='show':
            r=c.execute('select * from jobs where id=?',(a.id,)).fetchone()
            if not r: raise SystemExit('编号不存在')
            print(json.dumps(dict(r),ensure_ascii=False,indent=2))
        else:
            sql={'approve':"update jobs set state='done',updated=current_timestamp where state='review' and id=?",
                 'recover':"update jobs set state='failed',result='手动恢复',updated=current_timestamp where state='running' and id=?",
                 'retry':"insert into jobs(agent,task,previous) select agent,task,id from jobs where state='failed' and id=?"}
            cur=c.execute(sql[a.op],(a.id,))
            if not cur.rowcount: raise SystemExit('编号或状态不符')
            print(cur.lastrowid if a.op=='retry' else 'OK')
if __name__=='__main__':
    os.umask(0o077)
    raise SystemExit(main())
