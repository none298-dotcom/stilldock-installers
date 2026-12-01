# THE one real submission. Sourced from run.sh only when SUBMIT=true.
js "(function(){var b=Array.from(document.querySelectorAll('button')).filter(function(x){return /subscribe|pay|start|complete/i.test(x.innerText)&&!x.disabled})[0];if(!b)return 'no submit button';b.click();return 'clicked '+b.innerText.slice(0,20)})()" > "$OUT/06-submit-click.txt"
for i in $(seq 1 24); do sleep 2.5; shot 06-after-submit-$(printf %02d $i); cmd webinfo | sed -E 's#(https://[^/]+/[^?]*).*#\1#' >> "$OUT/06-urls.txt"; done
cmd dump | grep -E "WINDOW|hidden=false" | grep -v "NSStatusBar\|Item-0" > "$OUT/06-windows.txt"
js "document.body.innerText.slice(0,1500)" > "$OUT/07-thanks-text.txt"
js "Array.from(document.querySelectorAll('a,button,[role=button],[aria-label]')).filter(function(e){return e.offsetParent}).map(function(e){return e.tagName+':'+(e.getAttribute('aria-label')||e.innerText||'').slice(0,40)}).join(' ; ')" > "$OUT/07-thanks-controls.txt"
