import http.client,json
MODEL='cherryai-subscription:deepseek-v4.1-flash-1214'
def request(prompt,**options):
    c=http.client.HTTPConnection('127.0.0.1',23333,timeout=150)
    try:
        body=json.dumps(dict(model=options.pop("model",MODEL),stream=False,max_tokens=options.pop("max_tokens",2048),**options,messages=[dict(role='user',content=prompt)]))
        c.request('POST','/v1/chat/completions',body,{'Content-Type':'application/json'})
        r=c.getresponse()
        if r.status!=200: raise RuntimeError('Cherry HTTP '+str(r.status))
        d=json.load(r)
        a=d['choices'][0]
        if a.get("finish_reason")=="length":
            import meter
            meter.usage("cherry",d.get("usage"))
            raise RuntimeError('达到输出上限')
        return a['message']['content'].strip(),d.get('usage'),d.get('model')
    finally: c.close()
