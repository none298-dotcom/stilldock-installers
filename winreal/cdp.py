import json, urllib.request, websocket, time
class Page:
    def __init__(self, match, port=9222, timeout=60):
        end=time.time()+timeout
        while time.time()<end:
            try:
                ts=json.load(urllib.request.urlopen(f'http://127.0.0.1:{port}/json'))
                pg=[t for t in ts if t['type']=='page' and match in t['url']]
                if pg: self.t=pg[0]; break
            except Exception as e: pass
            time.sleep(1)
        else: raise RuntimeError('no page '+match)
        self.ws=websocket.create_connection(self.t['webSocketDebuggerUrl'], timeout=20, suppress_origin=True); self.n=0
    def call(self, method, **p):
        self.n+=1; self.ws.send(json.dumps({'id':self.n,'method':method,'params':p}))
        while True:
            r=json.loads(self.ws.recv())
            if r.get('id')==self.n: return r
    def ev(self, js):
        r=self.call('Runtime.evaluate', expression=js, returnByValue=True, awaitPromise=True)
        return r.get('result',{}).get('result',{}).get('value')
    def url(self): return self.ev('location.href')
    def nav(self, url): return self.call('Page.navigate', url=url)
    def click_xy(self, x, y):
        for t in ('mouseMoved','mousePressed','mouseReleased'):
            self.call('Input.dispatchMouseEvent', type=t, x=x, y=y, button='left', clickCount=1)
    def click_sel(self, sel):
        r=self.ev("(()=>{var e=document.querySelector(%s);if(!e)return null;e.scrollIntoView({block:'center'});var b=e.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2]})()"%json.dumps(sel))
        if not r: return False
        self.click_xy(*r); return True
    def type_into(self, sel, text):
        self.ev("document.querySelector(%s).focus()"%json.dumps(sel)); self.call('Input.insertText', text=text)
