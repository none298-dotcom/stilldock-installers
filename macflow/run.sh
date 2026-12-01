#!/bin/bash
# Real Mac flow. Everything goes to $OUT (encrypted afterwards). Env: SD_REFERRAL SD_BUYER_EMAIL SUBMIT HARN OUTD
export OUT="$PWD/shots"; mkdir -p "$OUT"; export D="$PWD/drv"; source macflow/drive.sh; source macflow/steps.sh
APP="$OUTD/Still Dock.app/Contents/MacOS/Still Dock"
STILLDOCK_FLOWDRIVE="$D" STILLDOCK_TEST_REFERRAL="$SD_REFERRAL" "$APP" > "$OUT/app.out" 2>&1 &
sleep 5
walk_tour
shot 00-after-tour; vis > "$OUT/00-after-tour.txt"
cmd purchase; sleep 3
shot 01-upgrade-spot; vis > "$OUT/01-upgrade-spot.txt"
cmd mouse "Annual, \$44.99"; sleep 1; shot 02-annual-selected
cmd mouse "Start 3 Day Trial"
for k in 1 2 3 4 5 6; do screencapture -x "$OUT/03-loading-$k.png"; done
for t in $(seq 1 60); do r=$(js "!!document.getElementById('checkout-form') && !document.getElementById('checkout-form').hidden"); [ "$r" = "true" ] && break; sleep 1; done
echo "form ready after ~${t}s: $r"; cmd webinfo
sleep 3; shot 04-checkout-loaded
js "document.body.innerText.slice(0,1200)" > "$OUT/04-page-text.txt"
js "Array.from(document.querySelectorAll('input,button,select,iframe')).filter(function(e){return e.offsetParent}).map(function(e){return e.tagName+'#'+e.id+':'+(e.type||'')+':'+(e.innerText||e.value||'').slice(0,30)}).join(' ; ')" > "$OUT/04-page-fields.txt"
if [ "$SUBMIT" = "true" ]; then echo "submit stage not written yet"; fi
cp "$TMPDIR/stilldock.log" "$OUT/app.log" 2>/dev/null || true
pkill -f "Still Dock.app/Contents/MacOS" || true
