#!/usr/bin/env bash
#
# Adds a "Protect default branch" ruleset to every repo in REPOS below:
#   - changes to the default branch must come in through a pull request (0 approvals needed)
#   - force pushes are blocked
#   - the default branch can't be deleted
#
# Repos that already have the ruleset are skipped, so it's safe to run again after adding repos to the list.
#
# Usage:
#   ./scripts/protect-default-branch.sh
#
# Requires the GitHub CLI (gh), logged in as someone with admin rights on the repos.

set -euo pipefail

REPOS=(
	yield-sync/amp
	yield-sync/candle-generator
	yield-sync/database-initializer
	yield-sync/database-security-synchronizer
	yield-sync/erc20-eth-value-provider
	yield-sync/erc20-handler
	yield-sync/frontend
	yield-sync/fsp-audit-killers
	yield-sync/governance
	yield-sync/sdk
	yield-sync/server
	yield-sync/server-v2
	yield-sync/specifications
	yield-sync/utility
	yield-sync/v1-emp
	yield-sync/v1-emp-frontend
	yield-sync/v1-vaults
	yield-sync/v1-vaults-frontend
	yield-sync/yield-sync
)

RULESET_NAME="Protect default branch"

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

for repo in "${REPOS[@]}"; do
	if ! existing=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$RULESET_NAME\") | .id" 2> /dev/null); then
		echo "FAILED: $repo (couldn't read rulesets)"
		continue
	fi

	if [[ -n "$existing" ]]; then
		echo "skip:   $repo (ruleset already exists)"
		continue
	fi

	if echo "$RULESET_JSON" | gh api "repos/$repo/rulesets" --method POST --input - > /dev/null; then
		echo "done:   $repo"
	else
		echo "FAILED: $repo"
	fi
done
