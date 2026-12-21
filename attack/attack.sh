#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <vm_public_ip> [attempts]" >&2
  exit 1
fi

target="$1"
attempts="${2:-30}"

if [[ ! "$target" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  echo "The target must be an IPv4 address." >&2
  exit 1
fi

if [[ ! "$attempts" =~ ^[1-9][0-9]?$ ]]; then
  echo "The number of attempts must be between 1 and 99." >&2
  exit 1
fi

read -r -p "Is $target your own lab VM? Type yes to continue: " answer
if [[ "$answer" != "yes" ]]; then
  echo "Cancelled."
  exit 1
fi

echo "Attack started: $(date -u '+%Y-%m-%d %H:%M:%S') UTC"

for ((i = 1; i <= attempts; i++)); do
  ssh -o BatchMode=yes \
    -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=accept-new \
    "faux${i}@${target}" true || true
done

echo "Attack finished: $(date -u '+%Y-%m-%d %H:%M:%S') UTC"
