#!/usr/bin/env bash
# Lists claimed tasks: open issues labelled `task` and `claimed`, one line per owned path.
# Stay out of these paths. Usage: scripts/claims.sh
set -euo pipefail

owned_paths() { # issue body on stdin -> first word of each line in the "Owned paths" block
  awk '/^### Owned paths/{f=1; next} f && /^```/{ if (b) exit; b=1; next } f && b && NF && $1 != "none" {print $1}'
}

for n in $(gh issue list --state open --label task --label claimed --limit 100 --json number --jq '.[].number'); do
  who=$(gh issue view "$n" --json assignees --jq '[.assignees[].login] | join(",")')
  gh issue view "$n" --json body --jq .body | owned_paths | while read -r p; do
    printf '#%s\t%s\t%s\n' "$n" "${who:-?}" "$p"
  done
done
