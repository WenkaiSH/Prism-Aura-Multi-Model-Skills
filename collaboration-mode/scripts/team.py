"""User-scoped roster. Model endpoints and credentials stay in their host apps."""
import json,os,sys,re,hashlib,http.client,uuid
from pathlib import Path
root=Path.home()/'Library/Application Support/Wenkai Studio'
config=root/'models.json'
legacy=[dict(provider='cherry',model='cherryai-subscription:deepseek-v4.1-flash-1214',name='DeepSeek',logo='deepseek'),dict(provider='local',model='qwen3.5:9b',name='Qwen',logo='qwen')]
def normalize(raw):
    if not isinstance(raw,list) or len(raw)>4:raise ValueError('最多四位协作者，加上 Codex 共五位')
    out=[];names={'codex'};seen=set()
    for v in raw:
        if not isinstance(v,dict):raise ValueError('需要模型对象')
        p=v.get('provider');m=v.get('model');n=v.get('name');logo=v.get('logo','')
        if p not in ('local','cherry') or not isinstance(m,str) or not re.fullmatch(r'[!-~]{1,220}',m) or '://' in m or m.startswith('sk-'):raise ValueError('请提供网关中的准确模型 ID，不要填写地址或密钥')
        if not isinstance(n,str) or not re.fullmatch(r'[\w.+-][\w .+-]{0,13}',n) or n.strip()!=n:raise ValueError('显示名应为1至14字符')
        if not isinstance(logo,str) or not re.fullmatch(r'codex|deepseek|qwen|[a-f0-9]{64}|',logo):raise ValueError('无效图标')
        if n.casefold() in names or (p,m) in seen:raise ValueError('重复模型或显示名')
        names.add(n.casefold());seen.add((p,m))
        key=p if any(x['model']==m and x['provider']==p for x in legacy) else p+'_'+hashlib.sha256(m.encode()).hexdigest()[:12]
        out.append(dict(id=key,name=n,model=m,provider=p,logo=logo))
    return out
def read(f=None):
    return normalize(json.loads((f or config).read_text()))
def write(f,data):
    f.parent.mkdir(exist_ok=True,parents=True)
    tmp=f.with_name(uuid.uuid4().hex)
    tmp.write_text(json.dumps(data,ensure_ascii=False,indent=2));tmp.replace(f)
def catalog(provider):
    local=provider=='local'
    c=http.client.HTTPConnection('127.0.0.1',11434 if local else 23333,timeout=4)
    try:
        c.request('GET','/api/tags' if local else '/v1/models')
        r=c.getresponse()
        if r.status!=200:raise ValueError(f'{provider} HTTP {r.status}')
        d=json.load(r)
        return [x['name' if local else 'id'] for x in d['models' if local else 'data']]
    finally:c.close()
def register(raw):
    rows=normalize(raw)
    try:old=read() if config.exists() else []
    except (ValueError,TypeError):old=[]
    for v in rows:
        if any(x['id']==v['id'] for x in old):continue
        if v['model'] not in catalog(v['provider']):raise ValueError(v['name']+' 未在模型列表中，原名单保留')
        import studio
        configure([v])
        answer=studio.execute(v['id'],'Reply with just the digit 7.')
        if answer.strip()!='7':raise ValueError('测试未得到预期数字，原名单保留')
    write(config,rows)
    return rows
def configure(rows):
    import studio,ability
    base=dict(ability.BASE)
    studio.team={v['id']:v for v in rows}
    ability.defaults={(v['id'],kind):score for v in rows for (provider,kind),score in base.items() if provider==v['provider']}
def logo(agent,src):
    rows=read()
    row=next((v for v in rows if v['id']==agent),None)
    if not row:raise ValueError('请先添加模型')
    data=Path(src).read_bytes()
    if len(data)>1048576 or not data.startswith(b'\x89PNG\r\n\x1a\n') or len(data)<33 or any(not 1<=int.from_bytes(data[i:i+4],'big')<=1024 for i in [16,20]):raise ValueError('使用最大1024px、1MB的透明PNG')
    key=hashlib.sha256(data).hexdigest()
    folder=root/'logos';folder.mkdir(exist_ok=True)
    (folder/(key+'.png')).write_bytes(data);row['logo']=key;write(config,rows)
def picker():
    import subprocess
    try:current=read() if config.exists() else []
    except (ValueError,TypeError):current=[]
    options=dict(current=current,available=[],offline=[])
    for p in ['local','cherry']:
        try:ids=catalog(p)
        except Exception:options['offline'].append('Ollama' if p=='local' else 'Cherry Studio');continue
        for m in ids:
            if not isinstance(m,str):continue
            name=re.sub(r'[^\w.+-]','',m.split('/')[-1].split(':')[0]).strip('-+.')[:14] or 'Model'
            logo=next((x for x in ['deepseek','qwen','codex'] if x in m.lower()),'')
            try:v=normalize([dict(provider=p,model=m,name=name if name.lower()!='codex' else 'Aux Codex',logo=logo)])[0]
            except ValueError:continue
            options['available'].append(v)
    exe=Path.home()/'Applications/Studio PrismAura.app/Contents/MacOS/StudioPrismAura'
    r=subprocess.run([str(exe),'--models'],input=json.dumps(options),capture_output=True,text=True)
    if r.returncode:raise SystemExit('已取消或面板不可用，原名单不变')
    return register(json.loads(r.stdout))
