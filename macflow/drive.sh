# source me. D = driver dir. cmd <verb> [args...] sends one command and prints the answer.
D="${D:-$PWD/drv}"; mkdir -p "$D"; N=0
cmd() {
  local id="$(date +%s%N)$RANDOM"
  printf '%s %s' "$id" "$*" > "$D/cmd.tmp"; mv "$D/cmd.tmp" "$D/cmd.txt"
  for i in $(seq 1 100); do [ -f "$D/res-$id.txt" ] && { cat "$D/res-$id.txt"; echo; return; }; sleep 0.2; done
  echo "(no answer to $*)"
}
shot() { screencapture -x "$OUT/$1.png"; }
