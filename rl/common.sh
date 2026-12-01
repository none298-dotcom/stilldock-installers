# shared helpers for the real-linux runs. Sourced by explore.sh and full.sh
export DISPLAY=:99
OUT=${OUT:-$PWD/shots}; mkdir -p "$OUT"
T0=$(date +%s.%N)
el() { printf '%.1f' "$(echo "$(date +%s.%N) - $T0" | bc)"; }
log() { echo "[$(el)s] $*" | tee -a "$OUT/run-log.txt"; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null || true; log "shot $1"; }
burst() { local n=$2; for i in $(seq 1 $n); do import -window root "$OUT/$1-$i.png" 2>/dev/null || true; sleep ${3:-0.25}; done; log "burst $1 x$n"; }
click() { xdotool mousemove $1 $2; sleep 0.4; xdotool mousemove_relative 2 1; sleep 0.2; xdotool mousedown 1; sleep 0.15; xdotool mouseup 1; log "click $1 $2"; }
dclick() { xdotool mousemove $1 $2 click --repeat 2 1; }
key() { xdotool key "$@"; log "key $*"; }
typ() { xdotool type --delay 40 "$1"; log "typed text (${#1} chars)"; }
setup_x() {
  Xvfb :99 -screen 0 1600x1000x24 >/dev/null 2>&1 &
  sleep 2
  openbox >/dev/null 2>&1 &
  sleep 2
}
start_stats() {
  nohup python3 rl/stats_server.py 9911 "$OUT/stats-received.jsonl" >/dev/null 2>&1 &
  sleep 1
}
start_app() { # env: HELPER (optional)
  export HOME=$RUNNER_TEMP/home; mkdir -p $HOME/.config
  export XDG_CONFIG_HOME=$HOME/.config
  export SKIKO_RENDER_API=SOFTWARE
  [ -n "$HELPER" ] && export STILLDOCK_CHECKOUT_HELPER="$HELPER"
  nohup java -Dstilldock.stats.endpoint=http://127.0.0.1:9911/v1/events -jar "$JAR" >"$OUT/app.stdout.txt" 2>"$OUT/app.stderr.txt" &
  APPPID=$!
  log "app started pid $APPPID"
}

ocr_dbg() { import -window root /tmp/o.png 2>/dev/null; convert /tmp/o.png -colorspace Gray -resize 200% -normalize /tmp/o2.png 2>/dev/null; tesseract /tmp/o2.png - --psm 11 2>&1 | head -c 300 | tr "\n" " " >> "$OUT/ocr-debug.txt"; echo >> "$OUT/ocr-debug.txt"; }
ocr_has() { # text: true when the screen shows it (OCR on the plain and the inverted screenshot)
  import -window root /tmp/ocr.png 2>/dev/null
  for v in "" "-negate"; do
    convert /tmp/ocr.png -colorspace Gray -resize 200% -normalize $v /tmp/ocr2.png 2>/dev/null
    tesseract /tmp/ocr2.png - --psm 11 2>/dev/null | grep -qi "$1" && return 0
  done
  return 1
}
click_when() { # text x y [timeout s]: waits (at most 25 s) until the text is on screen, then clicks; clicks anyway when OCR cannot read it (light text on red buttons)
  local t=${4:-25}; [ $t -gt 25 ] && t=25; local end=$(( $(date +%s) + t ))
  while [ $(date +%s) -lt $end ]; do ocr_has "$1" && { sleep 0.7; click $2 $3; return 0; }; sleep 1; done
  log "text not read by OCR, clicking anyway: $1"; ocr_dbg; shot "notseen-$(echo $1 | tr -c 'A-Za-z' _)"; click $2 $3; return 0
}
# ocr_click "phrase": find the words on screen (OCR) and click their centre; returns 1 when not found
ocr_click() {
  import -window root /tmp/oc.png 2>/dev/null
  local xy; xy=$(python3 rl/ocrfind.py /tmp/oc.png "$1")
  [ -z "$xy" ] && { log "OCR could not find: $1"; return 1; }
  click $xy; log "OCR click on: $1"; return 0
}
scroll_win() { xdotool mousemove 800 500; for i in $(seq 1 $2); do xdotool click $1; sleep 0.15; done; }
