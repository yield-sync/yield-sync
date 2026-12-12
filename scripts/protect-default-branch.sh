#!/usr/bin/env bash
#
# Adds a "Protect default branch" ruleset to GitHub repos:
#   - changes to the default branch must come in through a pull request (0 approvals needed)
#   - force pushes are blocked
#   - the default branch can't be deleted
#
# Usage:
#   ./scripts/protect-default-branch.sh owner/repo [owner/repo ...]
#   ./scripts/protect-default-branch.sh --owner yield-sync
#
# Requires the GitHub CLI (gh), logged in as someone with admin rights on the repos.

set -euo pipefail

RULESET_JSON='{
	"name": "Protect default branch",
	"target": "branch",
	"enforcement": "active",
	"conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
	"rules": [
		{"type": "deletion"},
		{"type": "non_fast_forward"},
		{
			"type": "pull_request",
			"parameters": {
				"required_approving_review_count": 0,
				"dismiss_stale_reviews_on_push": false,
				"require_code_owner_review": false,
				"require_last_push_approval": false,
				"required_review_thread_resolution": false
			}
		}
	]
}'

if [[ $# -eq 0 ]]; then
	echo "Usage: $0 owner/repo [owner/repo ...]"
	echo "       $0 --owner <user-or-org>"
	exit 1
fi

if [[ "$1" == "--owner" ]]; then
	mapfile -t repos < <(gh repo list "$2" --limit 1000 --no-archived --source --json nameWithOwner --jq '.[].nameWithOwner')
else
	repos=("$@")
fi

for repo in "${repos[@]}"; do
	existing=$(gh api "repos/$repo/rulesets" --jq '.[] | select(.name == "Protect default branch") | .id')

	if [[ -n "$existing" ]]; then
		echo "skip: $repo (ruleset already exists)"
		continue
	fi

	if echo "$RULESET_JSON" | gh api "repos/$repo/rulesets" --method POST --input - > /dev/null; then
		echo "done: $repo"
	else
		echo "FAILED: $repo"
	fi
done
