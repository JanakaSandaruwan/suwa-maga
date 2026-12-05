#!/usr/bin/env bash
# Claims a task issue for the logged-in gh user: assigns it and adds the `claimed` label.
# Refuses if the issue is not an open `task`, is `blocked`, is claimed by someone else, or its
# owned paths overlap another open claim. Succeeds again for a task you already claimed, so an
# orchestrated or restarted coder can re-run it. Prints the owned paths on success.
# Usage: scripts/claim.sh <issue-number>
set -euo pipefail
n="${1:?usage: scripts/claim.sh <issue-number>}"
die() { echo "claim.sh: $*" >&2; exit 1; }

owned_paths() {
  awk '/^### Owned paths/{f=1; next} f && /^```/{ if (b) exit; b=1; next } f && b && NF && $1 != "none" {print $1}'
}
overlaps() { [[ "$1" == "$2"* || "$2" == "$1"* ]]; }

me=$(gh api user --jq .login)
IFS=$'\t' read -r state labels assignees < <(gh issue view "$n" --json state,labels,assignees \
  --jq '[.state, ([.labels[].name] | join(",")), ([.assignees[].login] | join(","))] | @tsv')

[[ "$state" == OPEN ]] || die "#$n is $state"
[[ ",$labels," == *,task,* ]] || die "#$n is not labelled task"

mine=$(gh issue view "$n" --json body --jq .body | owned_paths)
[[ -n "$mine" ]] || echo "claim.sh: #$n lists no owned paths" >&2

if [[ ",$labels," == *,claimed,* && "$assignees" == "$me" ]]; then
  echo "#$n is already claimed by you. Owned paths:"
  echo "$mine"
  exit 0
fi
[[ ",$labels," != *,blocked,* ]] || die "#$n is blocked; see its comments"
[[ ",$labels," != *,claimed,* ]] || die "#$n is already claimed by ${assignees:-someone}"
[[ -z "$assignees" || "$assignees" == "$me" ]] || die "#$n is assigned to $assignees"

here=$(cd "$(dirname "$0")" && pwd)
while IFS=$'\t' read -r other who path; do
  [[ "$other" == "#$n" ]] && continue
  for p in $mine; do
    overlaps "$p" "$path" && die "#$n owns $p, which overlaps $path claimed in $other by $who"
  done
done < <("$here/claims.sh")

gh issue edit "$n" --add-assignee "$me" --add-label claimed >/dev/null
now=$(gh issue view "$n" --json assignees --jq '[.assignees[].login] | join(",")')
if [[ "$now" != "$me" ]]; then
  gh issue edit "$n" --remove-assignee "$me" >/dev/null
  left=$(gh issue view "$n" --json assignees --jq '.assignees | length')
  [[ "$left" != 0 ]] || gh issue edit "$n" --remove-label claimed >/dev/null
  die "#$n was claimed by someone else at the same moment ($now); pick another"
fi

echo "Claimed #$n for $me. Owned paths:"
echo "$mine"
