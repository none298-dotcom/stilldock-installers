import sys, subprocess, csv, io, re
img, phrase = sys.argv[1], sys.argv[2].lower().split()
def run(neg):
    subprocess.run(['convert', img, '-colorspace', 'Gray', '-resize', '200%', '-normalize'] + (['-negate'] if neg else []) + ['/tmp/oc_p.png'])
    return subprocess.run(['tesseract', '/tmp/oc_p.png', 'stdout', '--psm', '11', 'tsv'], capture_output=True, text=True).stdout
outs = [run(False), run(True)]
norm = lambda w: re.sub(r'[^a-z0-9]', '', w)
for out in outs:
  rows = [r for r in csv.reader(io.StringIO(out), delimiter='\t', quoting=csv.QUOTE_NONE) if len(r) >= 12 and r[0] != 'level']
  words = [(r[11].strip().lower(), int(r[6])//2, int(r[7])//2, int(r[8])//2, int(r[9])//2) for r in rows if r[11].strip()]
  for i in range(len(words)):
    ok = True
    for j, p in enumerate(phrase):
        if i + j >= len(words) or norm(p) not in norm(words[i + j][0]) or not norm(p): ok = False; break
    if ok:
        a, b = words[i], words[i + len(phrase) - 1]
        print((a[1] + b[1] + b[3]) // 2, (a[2] + a[4] // 2)); sys.exit(0)
