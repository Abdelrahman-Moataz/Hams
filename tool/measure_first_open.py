"""What the web build downloads on first open, byte for byte.

Serves /tmp/pages (or the path given) and drives headless Chrome over CDP with
the cache disabled, then sums every finished response body. Used to keep the
first open of the site honest before and after the mouth work.

    python3 tool/measure_first_open.py [url]
"""
import base64, json, subprocess, time, urllib.request, sys, os
import websocket
url = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:8899/Hams/'
srv = subprocess.Popen(['python3','-m','http.server','8899'], cwd='/tmp/serve',
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
chrome = subprocess.Popen(['google-chrome','--headless=new','--no-sandbox',
    '--window-size=1200,800','--remote-debugging-port=9223','about:blank'],
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    ws_url = None
    for _ in range(40):
        try:
            for t in json.load(urllib.request.urlopen('http://127.0.0.1:9223/json')):
                if t.get('type') == 'page': ws_url = t['webSocketDebuggerUrl']
            if ws_url: break
        except Exception: pass
        time.sleep(0.5)
    ws = websocket.create_connection(ws_url, timeout=30)
    n=[0]; events=[]
    def send(method, **params):
        n[0]+=1; ws.send(json.dumps({'id':n[0],'method':method,'params':params}))
        while True:
            m=json.loads(ws.recv())
            if m.get('id')==n[0]: return m.get('result',{})
            events.append(m)
    send('Network.enable'); send('Page.enable')
    send('Network.setCacheDisabled', cacheDisabled=True)
    send('Page.navigate', url=url)
    end=time.time()+18
    ws.settimeout(1)
    while time.time()<end:
        try: events.append(json.loads(ws.recv()))
        except Exception: pass
    ids={}; rows={}
    for e in events:
        if e.get('method')=='Network.responseReceived':
            ids[e['params']['requestId']]=e['params']['response']['url']
        if e.get('method')=='Network.loadingFinished':
            u=ids.get(e['params']['requestId'])
            if u: rows[u]=rows.get(u,0)+ (e['params'].get('encodedDataLength') or 0)
    total=sum(v for u,v in rows.items() if 'favicon' not in u)
    print('requests', len(rows), 'total body bytes', total)
    for u,s in sorted(rows.items(), key=lambda kv:-kv[1])[:8]:
        print('  %8d  %s' % (s, u.replace('http://localhost:8899','')))
finally:
    try: chrome.terminate()
    except Exception: pass
    srv.terminate()
