import subprocess, time, os, sys, json, re
from drv import *
from cdp import Page
import io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace', line_buffering=True)
SUBMIT = False
os.makedirs(os.path.join(os.environ['APPDATA'], 'StillDock'), exist_ok=True)
open(os.path.join(os.environ['APPDATA'], 'StillDock', 'settings.properties'), 'w').write('install=' + os.environ['INSTALL'] + '\n')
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
pg = Page('stilldock.com', timeout=40)
for i in range(45):
    try: u0 = pg.url() or ''
    except Exception as e: u0 = ''
    log('url', tidy(u0))
    if '/thanks' in u0: break
    time.sleep(2)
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
import shutil
shutil.copy(os.path.join(os.environ['APPDATA'], 'StillDock', 'settings.properties'), 'state-settings.txt')
time.sleep(40)
app.kill()
