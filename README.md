# yield-sync

Org-wide tooling for Yield Sync repos.

## Scripts

### `scripts/protect-default-branch.sh`

Adds a "Protect default branch" ruleset to repos: changes must come in through a pull request (no approvals needed, so
you can merge your own), force pushes are blocked, and the default branch can't be deleted. Repos that already have the
ruleset are skipped.

Needs the [GitHub CLI](https://cli.github.com/) logged in as an admin of the repos.

Specific repos:

```sh
./scripts/protect-default-branch.sh yield-sync/database-security-synchronizer aleem-ahmed/linux-config
```

Every non-archived, non-fork repo owned by a user or org:

```sh
./scripts/protect-default-branch.sh --owner yield-sync
```
