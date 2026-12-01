import subprocess, time, os, sys, io, base64
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace', line_buffering=True)
from drv import *
d = os.path.join(os.environ['APPDATA'], 'StillDock'); os.makedirs(d, exist_ok=True)
open(os.path.join(d, 'settings.properties'), 'w').write(base64.b64decode(os.environ['STATE']).decode())
env = dict(os.environ, STILLDOCK_CHECKOUT_HELPER=os.environ['HELPER'], JAVA_TOOL_OPTIONS='-Dskiko.renderApi=SOFTWARE -Dstilldock.stats.endpoint=http://127.0.0.1:8124/')
app = subprocess.Popen([os.environ['APP_EXE']], env=env, stdout=open('app.out','w'), stderr=subprocess.STDOUT)
time.sleep(12)
for h in find_win('Still Dock'):
    if title(h) == 'Still Dock': u.SetWindowPos(h, 0, 0, 0, 1024, 728, 0x0040)
time.sleep(4); shot('40-app-pro-home')
im = shot('40b-home'); 
for (x, y, n) in [(880, 80, '41-after-click-settings')]:
    click(x, y); time.sleep(3); shot(n)
time.sleep(2); shot('42-settings-or-home')
app.kill()
