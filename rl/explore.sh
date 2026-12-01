#!/bin/bash
source rl/common.sh
setup_x; start_stats; start_app
sleep 42
for i in 1 2 3 4; do click 594 682; sleep 3.5; done
click 863 523; sleep 3.5
click 594 682; sleep 3.5
click 593 741; sleep 3.5
click 225 357; sleep 1.5; shot u0-google
click 594 682; sleep 4; shot u1-offer
xdotool mousemove 594 400; xdotool click 5; xdotool click 5; xdotool click 5; sleep 1; shot u1b-scrolled
pkill -f StillDock-linux.jar; exit 0
