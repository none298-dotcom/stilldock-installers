# source after drive.sh. Helpers for the in-app flow.
vis() { cmd dump | grep -E "WINDOW|hidden=false" | grep -v "NSButtonTextField\|NSImageView\|NSStatusBar\|Item-0" ; }
js() { cmd js "$*" | sed -E 's/SDTEST[A-Z0-9]+/<code>/g; s/[A-Za-z0-9._-]+@[A-Za-z0-9.-]+/<email>/g'; }
walk_tour() {
  for t in $(seq 1 40); do v=$(cmd dump); echo "$v" | grep -q "Keep My Dock Still | " && echo "$v" | grep "PillButton hidden=false" | grep -q "Keep My Dock Still" && break; sleep 3; done
  cmd click "Keep My Dock Still"; sleep 3
  for i in $(seq 1 16); do
    v=$(cmd dump)
    echo "$v" | grep -q 'WINDOW "Welcome to Still Dock"' || { echo "tour closed after $i steps"; return; }
    if echo "$v" | grep -q "ChoiceTile hidden=false"; then cmd mouse "Google"; sleep 1; cmd primary
    elif echo "$v" | grep -q "OutlineButton hidden=false.*Send" ; then cmd click "Maybe Later"
    elif echo "$v" | grep -q "AskPill hidden=false"; then cmd click "Maybe Later"
    else cmd primary; fi
    sleep 3
  done
}
