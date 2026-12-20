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

### `scripts/run-local.sh`

Runs the Yield Sync services on your machine in one tmux session: one labeled pane per service, plus a health pane.

Clone this repo and the service repos into one folder, side by side:

```
yield-sync/
├── yield-sync/
├── server/
├── service-asset/
├── service-security/
├── service-cryptocurrency/
├── service-candle/
└── service-portfolio/
```

Each service needs its own `.env`. Start `server` yourself first (it creates the database), then:

```sh
./scripts/run-local.sh           # build each service one at a time, then open the tmux session
./scripts/run-local.sh kill      # stop them all
```

- It starts service-asset, service-security, service-cryptocurrency, service-candle and service-portfolio, in deploy
  order. It doesn't start `server`.
- It builds the repos one at a time before starting anything, because several Rust builds at once can run a laptop out
  of memory. On a weak machine, also cap the cores: `CARGO_BUILD_JOBS=2 ./scripts/run-local.sh`.
- The top-left pane shows whether each service (server included) answers on its local port (8080–8085), refreshed
  every 10 seconds.
- Running it again while the session is up just reattaches.
- Ctrl-C in a pane stops that one service and leaves a shell; up-arrow + Enter restarts it.
- If your repos live somewhere else, set `YIELD_SYNC_ROOT=/path/to/folder`.
- Needs `tmux` and `curl`.
