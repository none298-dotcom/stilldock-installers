import sys, subprocess, csv, io, re
img, phrase = sys.argv[1], sys.argv[2].lower().split()
out = subprocess.run(['tesseract', img, 'stdout', '--psm', '11', 'tsv'], capture_output=True, text=True).stdout
rows = [r for r in csv.reader(io.StringIO(out), delimiter='\t', quoting=csv.QUOTE_NONE) if len(r) >= 12 and r[0] != 'level']
words = [(r[11].strip().lower(), int(r[6]), int(r[7]), int(r[8]), int(r[9])) for r in rows if r[11].strip()]
norm = lambda w: re.sub(r'[^a-z0-9]', '', w)
for i in range(len(words)):
    ok = True
    for j, p in enumerate(phrase):
        if i + j >= len(words) or norm(p) not in norm(words[i + j][0]) or not norm(p): ok = False; break
    if ok:
        a, b = words[i], words[i + len(phrase) - 1]
        print((a[1] + b[1] + b[3]) // 2, (a[2] + a[4] // 2)); sys.exit(0)
