#!/bin/bash
# Test-only stand-in for the checkout helper path: adds the promotion code the website's own way (?referral=CODE, welcome offer dropped) and runs the REAL helper with the same arguments, stdin and stdout.
args=(); while [ $# -gt 0 ]; do
  if [ "$1" = "--url" ]; then u="$2"; u="${u//&offer=1/}"; u="${u}&referral=${SD_REFERRAL}"; args+=("--url" "$u"); shift 2; else args+=("$1"); shift; fi
done
exec "$REAL_HELPER" "${args[@]}"
