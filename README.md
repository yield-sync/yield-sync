# yield-sync

Org-wide tooling for Yield Sync repos.

## Scripts

### `scripts/protect-default-branch.sh`

Adds a "Protect default branch" ruleset to every repo listed in the `REPOS` array at the top of the script:

- Nobody can push directly to the default branch, admins included.
- Changes must come in through a pull request (no approvals needed).
- Only repo admins can merge pull requests into the default branch.
- Force pushes are blocked, and the default branch can't be deleted.

Repos that already have the ruleset get it updated to match the script.

Repos in the `UNPROTECTED_REPOS` array get the ruleset removed if they have it, so anyone with write access can push and
merge into their default branch. The list is empty right now, so every repo, this one included, is protected.

Needs the [GitHub CLI](https://cli.github.com/) logged in as an admin of the repos.

```sh
./scripts/protect-default-branch.sh
```

To protect a new repo, add it to `REPOS` and run the script again.
