#!/bin/bash
# FULL real run on one Ubuntu image. RL_SUBMIT=1 submits the $0 order (once); 0 stops before the button.
source rl/common.sh
export RL_REPO=$PWD; export RL_PROMO=$SD_REFERRAL RL_EMAIL=$SD_BUYER_EMAIL RL_OUT=$OUT RL_SUBMIT=${RL_SUBMIT:-0}
export HOME=$RUNNER_TEMP/home; mkdir -p $HOME/.config $HOME/.local/share/applications; export RL_HOME=$HOME
chmod +x rl/sdbrowser.sh
cat > $HOME/.local/share/applications/sdbrowser.desktop <<EOT
[Desktop Entry]
Type=Application
Name=SD Browser
Exec=$PWD/rl/sdbrowser.sh %u
MimeType=x-scheme-handler/http;x-scheme-handler/https;text/html;
EOT
cat > $HOME/.config/mimeapps.list <<EOT
[Default Applications]
x-scheme-handler/http=sdbrowser.desktop
x-scheme-handler/https=sdbrowser.desktop
EOT
export BROWSER=$PWD/rl/sdbrowser.sh
(cd rl && npm i --silent playwright@1.49.1 2>&1 | tail -1)
cd $SRC/Desktop/checkout-helper/linux && make 2>&1 | tail -3 | tee $OUT/compile.log; cd $RL_REPO
cp "$SRC"/Desktop/packaging/resources/linux/checkout/digicert-high-assurance-ev-root.pem "$SRC"/Desktop/checkout-helper/linux/ 2>/dev/null || echo "no digicert pem in this source" >> "$OUT/run-log.txt"
export REAL_HELPER=$SRC/Desktop/checkout-helper/linux/stilldock-checkout; export HELPER=$RL_REPO/rl/refshim.sh; [ "${RL_BROWSER_PATH:-0}" = 1 ] && export HELPER=$REAL_HELPER
lsb_release -d | tee $OUT/os.txt
winfo() { { echo "== $1 $(el)s"; xprop -root _NET_ACTIVE_WINDOW; for w in $(xdotool search --onlyvisible --name "" 2>/dev/null); do n=$(xdotool getwindowname $w 2>/dev/null); [ -n "$n" ] && echo "$w $n"; done; echo "stacking:"; xprop -root _NET_CLIENT_LIST_STACKING; } >> $OUT/windows.txt 2>&1; }
setup_x; start_stats
if [ -n "$RL_RESCUE" ]; then mkdir -p $HOME/.config/StillDock; printf 'install=%s\n' "$RL_RESCUE" > $HOME/.config/StillDock/settings.properties; RL_SUBMIT=0; log "RESCUE: install id of the paid run seeded, submit forced to 0"; fi
start_app
sleep 45; click_when "Keep My Dock Still" 594 682 25; sleep 3.5; shot a0-welcome
click_when "Pick Dock Locks" 594 682 30; sleep 3; shot a0b-locks
click_when "Set Up Key Guards" 594 682 30; sleep 3; shot a0c-keys
click_when "See The Results" 594 682 30; sleep 3; shot a1-alerts
click_when "Maybe Later" 863 523 30; sleep 3
click_when "Stay In Sync" 594 682 30; sleep 3; shot a2-links
click_when "Maybe Later" 593 741 30; sleep 3
click_when "How did you hear" 225 357 30; sleep 1.5; shot a3-last-question-google
click 594 682; sleep 3
for t in $(seq 1 6); do ocr_has "Save" && break; sleep 1; done; sleep 3; shot a4-upgrade-spot
log "CLICK Save 25% Now (reveals the prices), then the Annual card, then the Start 3 Day Trial button"
click 928 401; sleep 3; shot a4a-prices
click 805 432; sleep 1.5; shot a4b-annual-selected
for try in 1 2 3 4; do
  click 928 515; sleep 7
  xdotool search --name "Still Dock Checkout" >/dev/null 2>&1 && break
  log "no checkout window yet (try $try)"; shot a4c-try-$try
done
CT=$(date +%s)
# wait for the window, then type the buyer's email INTO the Stripe form in this window and (RL_SUBMIT=1 only) press Subscribe, before the helper's 20 s browser fallback
for i in $(seq 1 40); do xdotool search --name "Still Dock Checkout" >/dev/null 2>&1 && break; sleep 0.5; done
OT=$(date +%s.%N); log "checkout window present"
for i in $(seq 1 6); do shot b-open-$i; sleep 0.3; done
sleep 1.5; shot e1-form-loaded
if [ -z "$RL_RESCUE" ]; then click 800 611; sleep 0.8; typ "$RL_EMAIL"; sleep 1; shot e2-email-typed; fi
if [ "$RL_SUBMIT" = 1 ]; then
  log "SUBMITTING the \$0 order once (click Subscribe)"; click 800 692
  for i in $(seq 1 12); do sleep 2; shot f-after-submit-$(printf %02d $i); done
  winfo after-submit
  # the thank-you page in the same window: email, review stars and Back, Close with its are-you-sure pages
  for i in $(seq 1 10); do ocr_has "Thank you" && break; sleep 2; done
  shot g1-thanks-first-look; sleep 4
  scroll_win 5 4; sleep 1; shot g2-thanks-scrolled
  if ocr_click "Send me the email"; then :; fi
  # the email field sits just above the button: click it, type, then press the button
  import -window root /tmp/oc2.png; XY=$(python3 rl/ocrfind.py /tmp/oc2.png "Send me the"); if [ -n "$XY" ]; then set -- $XY; click 800 $(( $2 - 68 )); sleep 0.6; typ "$RL_EMAIL"; sleep 0.8; shot g3-thanks-email-typed; click $1 $2; sleep 1.5; shot g4-email-sending; sleep 5; shot g5-email-sent; fi
  scroll_win 4 6; sleep 1; ocr_click "leave a review"; sleep 5; shot g6-review-page
  ocr_click "Back"; sleep 5; shot g7-after-back
  scroll_win 4 8; sleep 1; ocr_click "Close"; sleep 3; shot g8-close-1
  ocr_click "Maybe Later"; sleep 3; shot g9-close-2
  ocr_click "Maybe Later"; sleep 3; shot g10-close-3
  sleep 4; shot g11-window-gone-app-behind; winfo after-close
  sleep 6; shot g12-app-after-close; sleep 6; shot g13-app-after-close-2
fi
if [ -n "$RL_RESCUE" ]; then
  for i in $(seq 1 60); do ocr_has "Thank you" && break; sleep 2; done
  shot r1-thanks; sleep 3; shot r1b-thanks
  click 800 640; sleep 0.8; typ "$RL_EMAIL"; sleep 1; shot r2-email-typed
  log "SENDING the ONE install-link email"; click 800 730; sleep 1.5; shot r3-email-sending; sleep 6; shot r4-email-sent
  click 800 481; sleep 3; shot r5-review-a; sleep 4; shot r5b-review-b
  ocr_click "Back" || { log "no Back by OCR: alt+Left"; key alt+Left; }
  sleep 4; shot r6-after-back
  click 1012 173; sleep 3; shot r7-close-1
  ocr_click "Maybe Later" || click 800 771; sleep 3; shot r8-close-2
  ocr_click "Maybe Later" || true; sleep 3; shot r9-close-3
  sleep 5; shot r10-after; sleep 8; shot r11-app-after-close
  cp $HOME/.config/StillDock/*.json $OUT/ 2>/dev/null; cp $HOME/.config/StillDock/settings.properties $OUT/settings.txt; sed -i 's/^email=.*/email=[hidden]/' $OUT/settings.txt
  pkill -f StillDock-linux.jar; pkill -f stilldock-checkout; pkill -f stats_server; exit 0
fi
# watch: shots every 4 s until the browser was called and the page work is over, at most 170 s
for i in $(seq 1 42); do
  sleep 4; shot c-$(printf %03d $((($(date +%s)-CT)))) 
  if [ -f $RL_HOME/browser-url ] && [ ! -f $OUT/.browser-seen ]; then touch $OUT/.browser-seen; log "BROWSER OPENED BY THE APP"; winfo browser-opened; fi
  if grep -qE "SUBMIT=0|after submit|FATAL|did not reach|no submit" $OUT/chrome-log.txt 2>/dev/null; then ND=${ND:-0}; ND=$((ND+1)); [ $ND -ge 12 ] && break; fi
done
winfo after-watch
shot d-final-before-close
cp $HOME/.config/StillDock/*.json $OUT/ 2>/dev/null; ls -la $HOME/.config/StillDock > $OUT/store-files.txt 2>&1
grep -E "^(pro|email)=" $HOME/.config/StillDock/settings.properties | sed 's/email=.*/email=[hidden]/' > $OUT/store-state.txt 2>&1
bash rl/states.sh 2>&1 | tee -a $OUT/states-log.txt
sleep 15
pkill -f StillDock-linux.jar; pkill -f stilldock-checkout; pkill -f stats_server
cp $OUT/stats-received.jsonl $OUT/stats-received.final.jsonl 2>/dev/null
exit 0
