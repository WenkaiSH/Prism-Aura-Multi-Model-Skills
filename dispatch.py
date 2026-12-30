"""按任务内容预览或提交到 studio 队列。"""
import argparse, os, sys
from contextlib import closing
import studio,meter

def route(task):
    def has(*words):
        return any(w in task for w in words)
    if has('隐私','密钥','病历','个人资料','仅本地','不外发','密码'):
        return 'hold','先由主控确认本地处理方式'
    if has('架构','框架','实现','编写','开发','重构','修复','修改','部署','渲染','导出','实际剪辑'):
        return 'main','主控在工程中设计或实施'
    review=has('校验','检查','审查','审核','走查','复核','验证')
    if has('复杂','跨模块','跨文件','并发','权限','安全','核心'):
        return ('codex','复杂审查') if review else ('main','主控处理复杂任务')
    if review or has('分析','比较','推演','方案','分镜','剪辑单'):
        return 'cherry','基础审查或方案分析'
    if has('分类','抽取','提取','整理','标签','摘要','去重'):
        return 'local','短文本整理'
    return 'hold','分工不明确，主控先拆解'

def dispatch(task,submit=False,cloud=False):
    with meter.span('派单','script','route') as event:
        i=_dispatch(task,submit,cloud)
        if i:event['task_id']=str(i)
        return i

def _dispatch(task,submit,cloud):
    if not task.strip(): raise ValueError('空任务')
    agent,reason=route(task)
    print(agent,reason)
    if not submit or agent=='hold': return
    if agent in ('codex','cherry') and not cloud:
        raise SystemExit('云端任务请核对内容后指定 --cloud')
    state='handoff' if agent=='main' else 'pending'
    with closing(studio.connect()) as c,c:
        i=c.execute('insert into jobs(agent,task,state) values(?,?,?)',(agent,task,state)).lastrowid
    print(i,state)
    return i

if __name__=='__main__':
    os.umask(0o077)
    p=argparse.ArgumentParser()
    p.add_argument('task',help='任务描述，- 从标准输入读取')
    p.add_argument('--submit',action='store_true')
    p.add_argument('--cloud',action='store_true')
    a=p.parse_args()
    dispatch(sys.stdin.read() if a.task=='-' else a.task,a.submit,a.cloud)
