from pathlib import Path
def select_media(names, extensions=('mov','mp4')):
    allowed={'.'+x.lower().lstrip('.') for x in extensions}
    return [x for x in names if Path(x).suffix.lower() in allowed]

def guard(task,answer):
    import re
    m=re.fullmatch(r'素材整理：按原顺序提取所有视频文件名，扩展名MOV和MP4不分大小写。素材为 (.+)。只输出文件名，英文逗号隔开。',task)
    if not m: return answer
    names=[x.strip() for x in m[1].split('、')]
    if any(',' in x or not x for x in names):raise ValueError('文件名分隔不明确')
    expected=','.join(select_media(names))
    return answer if answer==expected else expected
