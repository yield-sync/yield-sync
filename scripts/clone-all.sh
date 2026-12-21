#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Cloned inside this repo, which ignores them (.gitignore). Each stays its own repo.
REPOS=(
	server
	service-asset
	service-security
	service-cryptocurrency
	service-candle
	service-portfolio
	frontend
)

# Same URL style (SSH or HTTPS) as this repo: git@github.com:yield-sync/yield-sync.git -> git@github.com:yield-sync
origin=$(git -C "$ROOT" remote get-url origin)
base="${origin%/*}"

for repo in "${REPOS[@]}"; do
	if [[ -d "$ROOT/$repo/.git" ]]; then
		echo "==> $repo is already here"
		continue
	fi

	echo "==> Cloning $repo"
	git clone "$base/$repo.git" "$ROOT/$repo"
done
