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
# fail the page while it is still loading (the fallback only applies before the page has arrived): as soon as the window exists
for t in $(seq 1 100); do r=$(cmd failnav); echo "$r" | grep -q "failnav sent" && break; sleep 0.1; done
echo "$r" > "$OUT/b02-failnav.txt"; sleep 4
shot b02-fallback-opened
echo "front after fallback: $(lsappinfo info -only name "$(lsappinfo front)" 2>&1)" > "$OUT/b02-front.txt"
cmd js "document.body.innerText.slice(0,200)" > "$OUT/b02-app-text.txt" 2>&1
cmd dump | grep -E "WINDOW|hidden=false" | grep -iE "WINDOW|checkout|browser" | head -20 > "$OUT/b02-app-dump.txt"
# pay in a real browser engine (Playwright Chromium) on the exact address the app opened
cmd weburl > "$OUT/b03-weburl.txt"
mkdir -p "$PWD/pw" && cd "$PWD/pw" && npm init -y >/dev/null 2>&1 && npm i playwright >/dev/null 2>&1 && npx playwright install chromium >/dev/null 2>&1; cd ..
cat > pw/pay.mjs <<'JS'
import { chromium } from 'playwright'; import fs from 'fs';
const url = fs.readFileSync(process.env.D + '/url.txt', 'utf8').trim(); const out = process.env.OUT;
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1000, height: 800 } });
await p.goto(url, { waitUntil: 'domcontentloaded' }); await p.waitForTimeout(8000); await p.screenshot({ path: out + '/b03-pw-first.png' }); fs.writeFileSync(out + '/b03-pw-where.txt', new URL(p.url()).host + new URL(p.url()).pathname + ' | ' + (await p.innerText('body')).replace(/\\s+/g, ' ').slice(0, 300)); const em = p.getByPlaceholder('you@example.com').first(); await em.waitFor({ timeout: 30000 });
await p.screenshot({ path: out + '/b03-browser-checkout.png' });
await em.click(); await em.pressSequentially(process.env.SD_BUYER_EMAIL, { delay: 40 }); await p.waitForTimeout(1500);
await p.screenshot({ path: out + '/b04-browser-email.png' });
await p.getByRole('button', { name: /subscribe/i }).first().click(); await p.waitForTimeout(15000);
await p.screenshot({ path: out + '/b05-browser-after-submit.png' });
fs.writeFileSync(out + '/b05-browser-where.txt', new URL(p.url()).host + new URL(p.url()).pathname);
await b.close();
JS
D="$D" OUT="$OUT" SD_BUYER_EMAIL="$SD_BUYER_EMAIL" node pw/pay.mjs > "$OUT/b05-pay.txt" 2>&1 || true
sed -i '' -E 's/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g' "$OUT/b05-pay.txt"
if ! [ -f "$OUT/b05-browser-where.txt" ]; then
  echo "playwright did not pay; trying real clicks and typing in Safari" > "$OUT/b05-fallback.txt"
  osascript -e 'tell application "Safari" to activate' >> "$OUT/b05-fallback.txt" 2>&1; sleep 2
  osascript -e 'tell application "System Events" to click at {781, 194}' >> "$OUT/b05-fallback.txt" 2>&1; sleep 1
  osascript -e "tell application \"System Events\" to keystroke \"$SD_BUYER_EMAIL\"" 2>&1 | sed -E 's/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g' >> "$OUT/b05-fallback.txt"; sleep 2; shot b05-safari-email
  osascript -e 'tell application "System Events" to click at {781, 268}' >> "$OUT/b05-fallback.txt" 2>&1; sleep 10; shot b05-safari-after-submit
fi
for i in $(seq 1 30); do sleep 3; [ $i -le 4 ] && shot b05-app-while-waiting-$i; r=$(cmd js "!!document.getElementById('tkEmailIn')"); [ "$r" = true ] && break; done
shot b06-app-thanks; sleep 6; shot b07-app-thanks-settled
cmd js "document.body.innerText.replace(/\\s+/g,' ').slice(0,400)" | sed -E 's/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g' > "$OUT/b07-thanks-text.txt"
echo "front on thanks: $(lsappinfo info -only name "$(lsappinfo front)")" >> "$OUT/b02-front.txt"
cmd dump | grep WINDOW > "$OUT/b08-windows.txt"
jsclick '#tkClose' > /dev/null; sleep 3; shot b08-close-1
for n in 2 3 4; do [ "$(cmd webinfo)" = "no web view" ] && break; jsclick '[data-act=later]' >/dev/null; sleep 2.5; shot b08-close-$n; done
sleep 4; shot b09-app-after; cmd purchase > "$OUT/b09-purchase.txt"; sleep 4; shot b10-app-after-purchase-menu
cmd dump | grep -E "WINDOW|hidden=false" | grep -v NSStatusBar | head -40 > "$OUT/b10-dump.txt"
pkill -f "Still Dock.app/Contents/MacOS" || true
