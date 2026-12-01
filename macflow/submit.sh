# THE one real submission. Sourced from run.sh only when SUBMIT=true. Never retried inside the script.
st() { js "location.host+location.pathname+' | '+document.body.innerText.replace(/\\s+/g,' ').slice(0,300)"; }
jsclick() { js "(function(){var l=[].slice.call(document.querySelectorAll('$1')).filter(function(e){return e.offsetParent!==null});if(!l.length)return 'none';l[0].scrollIntoView({block:'center'});l[0].click();return 'clicked'})()"; }
v=$(js "(function(){var e=document.querySelector('input[type=email],input[name=email],input[autocomplete=email]');return e?String(e.value.length):'-1'})()")
echo "email length in field: $v" > "$OUT/06-guard.txt"
case "$v" in -1|0|1|2) echo "NO SUBMIT: the email is not in the field" >> "$OUT/06-guard.txt"; return 0 2>/dev/null || exit 0;; esac
shot 06-before-submit
js "(function(){var b=Array.from(document.querySelectorAll('button')).filter(function(x){return /^\\s*subscribe\\s*\$/i.test(x.innerText)&&!x.disabled})[0];if(!b)return 'no subscribe button';b.click();return 'clicked subscribe'})()" > "$OUT/06-submit-click.txt"
cat "$OUT/06-submit-click.txt" | grep -q "no subscribe" && { echo "NO SUBMIT: no button" >> "$OUT/06-guard.txt"; return 0 2>/dev/null || exit 0; }
for i in $(seq 1 30); do sleep 2; [ $i -le 6 ] && shot 07-after-submit-$(printf %02d $i); st >> "$OUT/07-states.txt"; r=$(js "!!document.getElementById('tkEmailIn')"); [ "$r" = true ] && break; done
shot 08-thanks-first-look; sleep 6; shot 09-thanks-after-wait; st > "$OUT/09-thanks-text.txt"
cmd dump | grep -E "WINDOW" > "$OUT/09-windows.txt"
js "Array.from(document.querySelectorAll('a,button,input')).filter(function(e){return e.offsetParent}).map(function(e){return e.tagName+'#'+e.id+'.'+(e.getAttribute('data-act')||'')+':'+(e.innerText||'').slice(0,30)}).join(' ; ')" > "$OUT/09-thanks-controls.txt"
# email sent state (one real email)
js "(function(){var e=document.getElementById('tkEmailIn');if(!e)return 'no field';e.focus();var s=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;s.call(e,'$SD_BUYER_EMAIL');e.dispatchEvent(new Event('input',{bubbles:true}));return 'typed'})()" > "$OUT/10-email-typed.txt"; sleep 1; shot 10-thanks-email-typed
jsclick '#tkSend' > "$OUT/11-send.txt"; sleep 1.5; shot 11-thanks-email-sending; sleep 5; shot 12-thanks-email-sent; st > "$OUT/12-state.txt"
# review stars: same window goes to the review page, then Back
jsclick 'a[data-act=stars]' > "$OUT/13-stars.txt"; sleep 5; shot 13-review-page; st > "$OUT/13-state.txt"
js "Array.from(document.querySelectorAll('a,button')).filter(function(e){return e.offsetParent}).map(function(e){return (e.innerText||'').trim().slice(0,30)+'|'+(e.getAttribute('href')||'').slice(0,60)}).join(' ; ')" > "$OUT/13-review-controls.txt"
b=$(jsclick '.tkback, #tkBack, [data-act=back]'); [ "$b" = none ] && js "history.back()"; sleep 5; shot 14-after-back; st > "$OUT/14-state.txt"
# Close flow
jsclick '#tkClose' > "$OUT/15-close.txt"; sleep 2.5; shot 15-close-1; st > "$OUT/15-state.txt"
for n in 2 3 4 5; do
  [ "$(cmd webinfo)" = "no web view" ] && break
  jsclick '[data-act=later]' > /dev/null; sleep 2.5; shot 15-close-$n; st > "$OUT/15-state-$n.txt"
done
sleep 4; shot 16-window-closed-app-behind
cmd dump | grep -E "WINDOW" > "$OUT/16-windows.txt"
# the app afterwards: menu bar state and the upgrade window state
cmd dump | grep -E "StatusBar|Item-0|hidden=false" | head -30 > "$OUT/17-app-dump.txt"
cmd purchase > "$OUT/17-purchase-after.txt"; sleep 4; shot 17-app-after-close-purchase-menu
cmd dump | grep -E "WINDOW|hidden=false" | grep -v "NSStatusBar" | head -60 > "$OUT/17-after-window-dump.txt"
for i in 18 19 20; do sleep 3; shot $i-app-step; done
