#!/bin/bash
# encrypt every file of $1 into $2 with AES256 (passphrase in env SD_ARTIFACT_PASS); plaintext never leaves the runner
mkdir -p "$2"
for f in "$1"/*; do [ -f "$f" ] && gpg --batch --yes --pinentry-mode loopback --symmetric --cipher-algo AES256 --passphrase "$SD_ARTIFACT_PASS" -o "$2/$(basename "$f").gpg" "$f" >/dev/null 2>&1; done
ls "$2" | wc -l
