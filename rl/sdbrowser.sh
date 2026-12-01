#!/bin/bash
# stands in for the system's default browser: the app (Desktop.browse / xdg-open) calls this with the checkout address.
# It starts real Chrome through Playwright, exactly once (the lock makes a second call do nothing, so a payment can never be submitted twice).
mkdir "$RL_HOME/browser.lock" 2>/dev/null || exit 0
echo "$1" > "$RL_HOME/browser-url"
echo "$(date +%s.%N) called" >> "$RL_OUT/browser-calls.txt"
cd "$RL_REPO"
NODE_PATH=$RL_REPO/rl/node_modules nohup node rl/pw.js "$1" "$RL_OUT" "${RL_SUBMIT:-0}" >> "$RL_OUT/pw.stdout.txt" 2>&1 &
