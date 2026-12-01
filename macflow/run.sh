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
for try in 1 2 3; do
  if [ $try = 1 ]; then cmd click "Start 3 Day Trial"; elif [ $try = 2 ]; then cmd mouse "Start 3 Day Trial"; else echo "button did not act; calling the same purchase code directly"; cmd buy; fi
  for k in 1 2 3 4 5 6; do screencapture -x "$OUT/03-loading-t$try-$k.png"; sleep 1; done
  [ "$(cmd webinfo)" != "no web view" ] && break
  echo "no checkout window after try $try"; cmd dump | grep WINDOW
done
for t in $(seq 1 60); do u=$(cmd webinfo); echo "$u" | grep -q "^url=" && break; sleep 1; done
sleep 8; echo "web: $(cmd webinfo | sed -E 's#(https://[^/]+/[^?]*).*#\1#')"
shot 04-checkout-loaded
for t in $(seq 1 40); do r=$(js "document.body.innerText.length>50 ? 'y':'n'"); [ "$r" = y ] && break; sleep 1; done
sleep 4; shot 04b-checkout-settled
js "document.body.innerText.slice(0,1500)" > "$OUT/04-page-text.txt"
js "location.host+location.pathname" > "$OUT/04-page-where.txt"
js "Array.from(document.querySelectorAll('input,button,select,iframe')).filter(function(e){return e.offsetParent}).map(function(e){return e.tagName+'#'+e.id+':'+(e.type||'')+':'+(e.name||'')+':'+(e.placeholder||'')+':'+(e.innerText||e.value||'').slice(0,30)}).join(' ; ')" > "$OUT/04-page-fields.txt"
# type the buyer's email (React field: native setter plus input event)
js "(function(){var e=document.querySelector('input[type=email],input[name=email],input[autocomplete=email]');if(!e)return 'no email field';var s=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;s.call(e,'$SD_BUYER_EMAIL');e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}));e.dispatchEvent(new Event('blur',{bubbles:true}));return 'email set'})()" > "$OUT/04-email-set.txt"
sleep 2; shot 05-email-entered
if [ "$SUBMIT" = "true" ]; then source macflow/submit.sh; fi
cp "$TMPDIR/stilldock.log" "$OUT/app.log" 2>/dev/null || true
pkill -f "Still Dock.app/Contents/MacOS" || true
