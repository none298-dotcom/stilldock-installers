import subprocess, time, os, sys
from drv import *
exe = os.environ['APP_EXE']
env = dict(os.environ, STILLDOCK_CHECKOUT_HELPER=os.environ['HELPER'], WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS='--remote-debugging-port=9222', JAVA_TOOL_OPTIONS='-Dskiko.renderApi=SOFTWARE')
p = subprocess.Popen([exe], env=env, stdout=open('app.out','w'), stderr=subprocess.STDOUT)
time.sleep(12)
for h in find_win('Still Dock'):
    if title(h) == 'Still Dock': u.SetWindowPos(h, 0, 0, 0, 1024, 728, 0x0040)
time.sleep(2); shot('t00-video')
click(920, 67); time.sleep(2.5); shot('t01-after-skip')
last = None
for i in range(2, 16):
    im = shot(f't{i:02d}-before')
    b = pill(im)
    print(i, b, flush=True)
    if not b: break
    if b[1] > 690:
        click(512, 664); time.sleep(2.5); continue
    click((b[0]+b[2])/2, (b[1]+b[3])/2); time.sleep(2.5)
shot('t99-end')
for p2 in find_win('Still Dock'): print(title(p2), rect(p2))
