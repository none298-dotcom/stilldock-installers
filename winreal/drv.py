import ctypes, time, sys, os, json
from ctypes import wintypes
from PIL import ImageGrab, Image
u = ctypes.windll.user32
u.SetProcessDPIAware()
SHOTS = os.environ.get('SHOTS', 'shots'); os.makedirs(SHOTS, exist_ok=True)
def shot(name):
    im = ImageGrab.grab(all_screens=True); im.save(f'{SHOTS}/{name}.png'); return im
def click(x, y):
    u.SetCursorPos(int(x), int(y)); time.sleep(.15)
    u.mouse_event(2,0,0,0,0); time.sleep(.08); u.mouse_event(4,0,0,0,0)
class KI(ctypes.Structure): _fields_=[('wVk',wintypes.WORD),('wScan',wintypes.WORD),('dwFlags',wintypes.DWORD),('time',wintypes.DWORD),('dwExtraInfo',ctypes.POINTER(ctypes.c_ulong))]
class IU(ctypes.Union): _fields_=[('ki',KI),('pad',ctypes.c_byte*32)]
class INP(ctypes.Structure): _fields_=[('type',wintypes.DWORD),('u',IU)]
def key(vk=0, ch=None, up=False):
    f = (0x0002 if up else 0) | (0x0004 if ch else 0)
    i = INP(1, IU(KI(vk, ord(ch) if ch else 0, f, 0, None)))
    u.SendInput(1, ctypes.byref(i), ctypes.sizeof(INP))
def typ(s):
    for c in s: key(ch=c); key(ch=c, up=True); time.sleep(.04)
def vk(code): key(code); key(code, up=True); time.sleep(.1)
def find_win(sub):
    res = []
    cb = ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)(lambda h, l: (res.append(h) if u.IsWindowVisible(h) and sub in title(h) else None) or True)
    u.EnumWindows(cb, 0); return res
def title(h):
    b = ctypes.create_unicode_buffer(256); u.GetWindowTextW(h, b, 256); return b.value
def rect(h):
    r = wintypes.RECT(); u.GetWindowRect(h, ctypes.byref(r)); return r.left, r.top, r.right, r.bottom
def blobs(im, rgb=(0xC9,0x40,0x2F), tol=18, box=None):
    """bounding boxes of red button-like regions: rows/cols with many matching pixels"""
    px = im.convert('RGB'); w, h = px.size; d = px.load()
    x0,y0,x1,y1 = box or (0,0,w,h)
    pts = [(x,y) for y in range(y0,y1,2) for x in range(x0,x1,2) if all(abs(d[x,y][i]-rgb[i])<=tol for i in range(3))]
    if not pts: return None
    xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
    return min(xs),min(ys),max(xs),max(ys),len(pts)

def pill(im, rgb=(0xC9,0x40,0x2F), tol=18, box=(150,300,880,715), minrow=60):
    px = im.convert('RGB'); d = px.load(); x0,y0,x1,y1 = box
    rows = []
    for y in range(y0, y1, 2):
        xs = [x for x in range(x0, x1, 2) if all(abs(d[x,y][i]-rgb[i])<=tol for i in range(3))]
        rows.append((y, xs))
    groups=[]; cur=[]
    for y,xs in rows:
        if len(xs) >= minrow: cur.append((y,xs))
        elif cur: groups.append(cur); cur=[]
    if cur: groups.append(cur)
    if not groups: return None
    g = max(groups, key=len)
    ys=[y for y,_ in g]; xs=[x for _,r in g for x in r]
    return min(xs),min(ys),max(xs),max(ys)
