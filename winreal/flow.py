import subprocess, time, os, sys, json, re
from drv import *
from cdp import Page
SUBMIT = os.environ.get('SUBMIT') == '1'
PROMO = os.environ['PROMO']; BUYER = os.environ['BUYER']
def log(*a): print(*a, flush=True)
def safe(s): return (s or '').replace(PROMO, '<code>').replace(PROMO.lower(), '<code>').replace(BUYER, '<email>')
def tidy(u):
    u = re.sub(r'(install|session_id)=[^&#]*', r'\1=<id>', u or ''); u = re.sub(r'#.*', '', u); return safe(u)[:140]
subprocess.Popen(['python', 'sink.py'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1)
exe = os.environ['APP_EXE']
env = dict(os.environ, STILLDOCK_CHECKOUT_HELPER=os.environ['HELPER'], WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS='--remote-debugging-port=9222',
           JAVA_TOOL_OPTIONS='-Dskiko.renderApi=SOFTWARE -Dstilldock.stats.endpoint=http://127.0.0.1:8124/')
app = subprocess.Popen([exe], env=env, stdout=open('app.out', 'w'), stderr=subprocess.STDOUT)
time.sleep(12)
for h in find_win('Still Dock'):
    if title(h) == 'Still Dock': u.SetWindowPos(h, 0, 0, 0, 1024, 728, 0x0040)
time.sleep(2); shot('01-app-first-run-video')
click(920, 67); time.sleep(2.5); shot('02-tour-welcome')
steps = [('03-tour-lock-your-dock', 512, 603), ('04-tour-guard-keys', 512, 603), ('05-tour-alerts', 512, 603), ('06-tour-alerts-allowed', 745, 444),
         ('07-tour-widgets-before', 512, 603), ('08-tour-widgets', 512, 603), ('09-tour-devices', 512, 664), ('10-tour-last-question', 174, 333), ('11-tour-last-question-picked', 512, 603)]
# welcome: Pick Dock Locks
click(512, 603); time.sleep(2.5)
shot('03-tour-lock-your-dock'); click(512, 603); time.sleep(2.5)
shot('04-tour-guard-keys'); click(512, 603); time.sleep(2.5)
shot('05-tour-alerts'); click(745, 444); time.sleep(1.5)
shot('06-tour-alerts-allowed'); click(512, 603); time.sleep(2.5)
shot('07-tour-widgets'); click(512, 603); time.sleep(2.5)
shot('08-tour-devices'); click(512, 664); time.sleep(2.5)
shot('09-tour-last-question'); click(174, 333); time.sleep(1)
shot('10-tour-last-question-picked'); click(512, 603); time.sleep(7)
im = shot('11-upgrade-offer')
time.sleep(2); shot('11-upgrade-offer')
click(806, 344); time.sleep(4); shot('11b-upgrade-prices')
click(806, 468)
time.sleep(1); shot('12-offer-after-click')
# the checkout window: loading screen, then the real page
t0 = time.time()
for i in range(8):
    ws = [h for h in find_win('Still Dock Checkout')]
    shot(f'13-checkout-window-{i}'); log('windows', [(title(h), rect(h)) for h in ws]); time.sleep(0.6)
pg = Page('stilldock.com/checkout', timeout=40)
cur = pg.url()
for _i in range(40):
    if cur and cur.startswith('https://stilldock.com/checkout'): break
    time.sleep(1.5); cur = pg.url()
log('checkout url', tidy(cur))
time.sleep(4); shot('14-checkout-loaded-real-page')
# the page has no promo field: the code goes in as ?referral=CODE (the website's own way), the welcome offer is dropped (the Worker refuses the two together)
from urllib.parse import urlparse, parse_qsl, urlencode
pu = urlparse(cur); q = [(k, v) for k, v in parse_qsl(pu.query) if k != 'offer']; q.append(('referral', PROMO))
newurl = pu._replace(query=urlencode(q)).geturl()
pg.nav(newurl); time.sleep(3); shot('15-after-referral-navigation')
time.sleep(8)
log('now at', tidy(pg.url() or '')); shot('16-stripe-hosted-page')
info = pg.ev("JSON.stringify({t:document.title,btn:[...document.querySelectorAll('button')].map(b=>b.innerText.trim().slice(0,40)),inp:[...document.querySelectorAll('input')].map(i=>i.id+':'+i.type+':'+i.name),txt:document.body.innerText.slice(0,600)})")
log('page info', safe(info))

# the Stripe page's fields are not reachable from page script here: real mouse and keyboard input into the window
before = shot('17a-stripe-before-typing')
click(512, 500); time.sleep(0.8); typ(BUYER); time.sleep(1.5)
after = shot('17-stripe-email-entered')
from PIL import ImageChops
diff = ImageChops.difference(before.crop((300, 470, 740, 530)).convert('L'), after.crop((300, 470, 740, 530)).convert('L')).getbbox()
log('email typed (pixels changed in the field):', diff is not None)
if not SUBMIT or diff is None:
    log('NOT submitting (explore or email did not appear)'); time.sleep(2); app.kill(); sys.exit(0)

# ---- THE ONE PAYMENT SUBMISSION ($0, 100% off code). Never retried. ----
log('SUBMITTING the $0 order once')
vk(0x0D)   # Enter submits the form; the button moves when Stripe shows its 'did you mean' hint
time.sleep(3)
try:
    if 'checkout.stripe.com' in (pg.url() or ''): click(505, 635)
except Exception: pass
shot('18-subscribe-clicked'); time.sleep(2); shot('18b-subscribe-after-2s')
tpg = None
for i in range(30):
    time.sleep(2)
    try:
        u0 = pg.url()
    except Exception as e:
        u0 = 'err ' + str(e)[:60]
    log('url', tidy(u0))
    if u0 and '/thanks' in u0: break
shot('19-thanks-first-look')
time.sleep(3); shot('20-thanks-default')
def vis_click(sel):
    r = pg.ev("(()=>{var l=[...document.querySelectorAll(%s)].filter(e=>e.offsetParent!==null);if(!l.length)return null;var e=l[0];e.scrollIntoView({block:'center'});var b=e.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2]})()" % json.dumps(sel))
    log('click', sel, r)
    if r: pg.click_xy(*r)
    return bool(r)
def vis_type(sel, text):
    pg.ev("[...document.querySelectorAll(%s)].filter(e=>e.offsetParent!==null)[0].focus()" % json.dumps(sel)); pg.call('Input.insertText', text=text)
def state():
    return tidy(pg.url()) + ' | ' + safe(pg.ev("document.body.innerText.replace(/\\s+/g,' ').slice(0,260)") or '')
log('state', state())
time.sleep(8); shot('21-thanks-after-claim-wait'); log('state', state())
# email sent state: ONE real install-link email
vis_click('#tkEmailIn'); time.sleep(.5); vis_type('#tkEmailIn', BUYER); time.sleep(1); shot('22-thanks-email-typed')
vis_click('#tkSend'); time.sleep(1.5); shot('23-thanks-email-sending'); time.sleep(4); shot('24-thanks-email-sent'); log('state', state())
# review stars: the same window goes to /review, then Back
vis_click('a[data-act=stars]'); time.sleep(4); shot('25-review-page-same-window'); log('state', state())
log('review page buttons', safe(pg.ev("JSON.stringify([...document.querySelectorAll('a,button')].map(e=>e.innerText.trim().slice(0,30)+'|'+(e.getAttribute('href')||'')).slice(0,14))")))
time.sleep(1)
if not vis_click('.tkback, #tkBack, [data-act=back]'):
    pg.ev('history.back()'); log('history.back() used')
time.sleep(4); shot('26-after-back'); log('state', state())
# Close flow
vis_click('#tkClose'); time.sleep(2); shot('27-close-1'); log('state', state())
for n in range(2, 6):
    ws = find_win('Still Dock Checkout')
    if not ws: break
    vis_click('[data-act=later]'); time.sleep(2.5); shot(f'27-close-{n}'); log('state', state() if find_win('Still Dock Checkout') else 'window closed')
time.sleep(3); shot('28-window-closed-app-behind'); log('windows', [(title(h), rect(h)) for h in find_win('Still Dock')])
# the app afterwards
time.sleep(6); shot('29-app-after-close')
for i in range(30, 37):
    im = shot(f'{i}-app-step'); time.sleep(3)
os.system('copy "%APPDATA%\\StillDock\\settings.properties" state-settings.txt')
app.kill()
