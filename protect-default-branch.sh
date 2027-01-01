#!/usr/bin/env bash
#
# Adds a "Protect default branch" ruleset to every repo in REPOS below:
#   - nobody can push directly to the default branch
#   - changes must come in through a pull request (0 approvals needed)
#   - only repo admins can merge those pull requests; everyone else is blocked by the "update" rule
#   - force pushes are blocked
#   - the default branch can't be deleted
#
# Admins bypass the rules only when merging a pull request ("bypass_mode": "pull_request"), so direct pushes stay
# blocked for admins too.
#
# Repos that already have the ruleset get it updated to match this file, so it's safe to run again after changing the
# rules or adding repos to the list.
#
# Repos in UNPROTECTED_REPOS get the ruleset removed if they have it, leaving the default branch open to anyone with
# write access (including Claude).
#
# Usage:
#   ./protect-default-branch.sh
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
	yield-sync/governance
	yield-sync/sdk
	yield-sync/server
	yield-sync/service-watchlist
	yield-sync/specifications
	yield-sync/utility
	yield-sync/v1-emp
	yield-sync/v1-emp-frontend
	yield-sync/v1-vaults
	yield-sync/v1-vaults-frontend
	yield-sync/yield-sync
)

# Add a repo here to strip the ruleset from it. Empty for now: every repo is protected.
UNPROTECTED_REPOS=()

RULESET_NAME="Protect default branch"

RULESET_JSON='{
	"name": "Protect default branch",
	"target": "branch",
	"enforcement": "active",
	"conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
	"bypass_actors": [
		{"actor_type": "RepositoryRole", "actor_id": 5, "bypass_mode": "pull_request"}
	],
	"rules": [
		{"type": "update"},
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
		if echo "$RULESET_JSON" | gh api "repos/$repo/rulesets/$existing" --method PUT --input - > /dev/null; then
			echo "update: $repo"
		else
			echo "FAILED: $repo (couldn't update existing ruleset)"
		fi

		continue
	fi

	if echo "$RULESET_JSON" | gh api "repos/$repo/rulesets" --method POST --input - > /dev/null; then
		echo "done:   $repo"
	else
		echo "FAILED: $repo"
	fi
done

for repo in ${UNPROTECTED_REPOS[@]+"${UNPROTECTED_REPOS[@]}"}; do
	if ! existing=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$RULESET_NAME\") | .id" 2> /dev/null); then
		echo "FAILED: $repo (couldn't read rulesets)"
		continue
	fi

	if [[ -z "$existing" ]]; then
		echo "open:   $repo (no ruleset)"
		continue
	fi

	if gh api "repos/$repo/rulesets/$existing" --method DELETE > /dev/null; then
		echo "remove: $repo (ruleset removed)"
	else
		echo "FAILED: $repo (couldn't remove ruleset)"
	fi
done
