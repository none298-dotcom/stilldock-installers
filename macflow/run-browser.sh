#!/bin/bash
# Real Mac flow, forced browser: the checkout window is made to fail, the real fallback opens the real checkout in Safari (in front),
# the order is paid there, and the app (watching) must show the thank-you and unlock. Env: SD_REFERRAL SD_BUYER_EMAIL OUTD
export OUT="$PWD/shots"; mkdir -p "$OUT"; export D="$PWD/drv"; source macflow/drive.sh; source macflow/steps.sh
APP="$OUTD/Still Dock.app/Contents/MacOS/Still Dock"
jsclick() { cmd js "(function(){var l=[].slice.call(document.querySelectorAll('$1')).filter(function(e){return e.offsetParent!==null});if(!l.length)return 'none';l[0].click();return 'clicked'})()"; }
front() { osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true' 2>&1; }
sf() { osascript -e "tell application \"Safari\" to do JavaScript \"$1\" in current tab of front window" 2>&1; }
defaults write com.apple.Safari AllowJavaScriptFromAppleEvents -bool true 2>/dev/null
STILLDOCK_FLOWDRIVE="$D" STILLDOCK_TEST_REFERRAL="$SD_REFERRAL" "$APP" > "$OUT/app.out" 2>&1 &
sleep 5
walk_tour
cmd purchase; sleep 3
cmd mouse "Annual, \$44.99"; sleep 1
cmd buy
for t in $(seq 1 60); do u=$(cmd webinfo); echo "$u" | grep -q "^url=" && break; sleep 1; done
sleep 10; shot b01-checkout-loaded-in-app
echo "front before: $(front)" > "$OUT/b02-front.txt"
cmd failnav > "$OUT/b02-failnav.txt"; sleep 5
shot b02-fallback-opened
echo "front after fallback: $(front)" >> "$OUT/b02-front.txt"
osascript -e 'tell application "Safari" to get URL of current tab of front window' 2>&1 | sed -E 's/referral=[^&]*/referral=<code>/' > "$OUT/b03-safari-url.txt"
for t in $(seq 1 40); do r=$(sf "document.body.innerText.length"); [ "${r:-0}" -gt 100 ] 2>/dev/null && break; sleep 2; done
sleep 4; shot b03-safari-checkout
sf "document.body.innerText.slice(0,400)" | sed -E 's/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g' > "$OUT/b03-safari-text.txt"
sf "(function(){var e=document.getElementById('email');if(!e)return 'no email field';var s=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;e.focus();s.call(e,'$SD_BUYER_EMAIL');e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('blur',{bubbles:true}));return 'typed'})()" > "$OUT/b04-email.txt"
sleep 2; shot b04-safari-email
sf "(function(){var b=document.querySelector('button[type=submit],.SubmitButton');if(!b)return 'no button';b.click();return 'clicked'})()" > "$OUT/b05-submit.txt"
for i in $(seq 1 30); do sleep 3; [ $i -le 5 ] && shot b05-after-submit-$i; r=$(cmd js "!!document.getElementById('tkEmailIn')"); [ "$r" = true ] && break; done
sf "location.host+location.pathname" > "$OUT/b06-safari-where.txt"
shot b06-app-thanks; sleep 6; shot b07-app-thanks-settled
cmd js "document.body.innerText.replace(/\\s+/g,' ').slice(0,400)" | sed -E 's/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g' > "$OUT/b07-thanks-text.txt"
echo "front on thanks: $(front)" >> "$OUT/b02-front.txt"
cmd dump | grep WINDOW > "$OUT/b08-windows.txt"
jsclick '#tkClose' > /dev/null; sleep 3; shot b08-close-1
for n in 2 3 4; do [ "$(cmd webinfo)" = "no web view" ] && break; jsclick '[data-act=later]' >/dev/null; sleep 2.5; shot b08-close-$n; done
sleep 4; shot b09-app-after; cmd purchase > "$OUT/b09-purchase.txt"; sleep 4; shot b10-app-after-purchase-menu
cmd dump | grep -E "WINDOW|hidden=false" | grep -v NSStatusBar | head -40 > "$OUT/b10-dump.txt"
pkill -f "Still Dock.app/Contents/MacOS" || true
