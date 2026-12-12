# yield-sync

Org-wide tooling for Yield Sync repos.

## Scripts

### `scripts/protect-default-branch.sh`

Adds a "Protect default branch" ruleset to every repo listed in the `REPOS` array at the top of the script: changes
must come in through a pull request (no approvals needed, so you can merge your own), force pushes are blocked, and the
default branch can't be deleted. Repos that already have the ruleset are skipped.

Needs the [GitHub CLI](https://cli.github.com/) logged in as an admin of the repos.

```sh
./scripts/protect-default-branch.sh
```

To protect a new repo, add it to `REPOS` and run the script again.
