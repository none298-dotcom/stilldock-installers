#!/bin/bash
# Chrome only: loads the live checkout with a throwaway install id, with and without the code; NEVER submits.
source rl/common.sh
setup_x
cd rl && npm i --silent playwright@1.49.1 2>&1 | tail -2; cd ..
ID=$(cat /proc/sys/kernel/random/uuid)
NODE_PATH=$PWD/rl/node_modules node rl/pw.js "https://stilldock.com/checkout?plan=annual_now&currency=usd&install=$ID&app=1&p=linux" "$OUT" 0
shot z-root-end
exit 0
