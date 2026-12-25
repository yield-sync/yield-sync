# yield-sync

Org-wide tooling for Yield Sync repos.

## Scripts

### `protect-default-branch.sh`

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
./protect-default-branch.sh
```

To protect a new repo, add it to `REPOS` and run the script again.

### `clone-all.sh`

Clones the six service repos and the frontend into this repo, each in its own folder. Repos already there are skipped,
so it's safe to run again. It clones with the same URL style (SSH or HTTPS) as this repo.

```sh
./clone-all.sh
```

```
yield-sync/
├── server/
├── service-asset/
├── service-security/
├── service-cryptocurrency/
├── service-candle/
├── service-portfolio/
├── frontend/
├── clone-all.sh
├── protect-default-branch.sh
└── run-local.sh
```

This repo ignores those folders (`.gitignore`), so they never show up in its `git status`. Each one is a normal repo on
its own branch: open it in your editor, branch, push and open PRs there.

Already have clones somewhere else? Move them in instead of cloning again, so their `.env` files come along:
`mv ../server .` and so on.

To add a repo, add it to `REPOS` in `clone-all.sh` and to `.gitignore`.

### `run-local.sh`

Runs all six services and the frontend on your machine in one tmux session:

```
| health: one line, refreshed every 10 seconds         |
| server           | service-asset          |
| service-security | service-cryptocurrency |
| service-candle   | service-portfolio      |
| frontend                                  |
```

Each service needs its own `.env` in its folder. Then:

```sh
./run-local.sh           # build each service one at a time, then open the tmux session
./run-local.sh kill      # stop them all
```

- It starts them in deploy order: server first, then each service waits until the one before it answers. The
  exception is portfolio, which waits for cryptocurrency instead of candle, so those two start together. It works on
  an empty database too.
- It builds the services one at a time before starting anything, because several Rust builds at once can run a laptop
  out of memory. On a weak machine, also cap the cores: `CARGO_BUILD_JOBS=2 ./run-local.sh`.
- The frontend starts right away at http://localhost:5173 and talks to the local server. Its packages are installed
  first (`npm install`).
- The health line shows UP or DOWN for each local port (8080–8085, and 5173 for the frontend). It drops the "service-" from
  the names if the window is too narrow for the full line.
- Running it again while the session is up just reattaches.
- Ctrl-C in a pane stops that one service and leaves a shell; up-arrow + Enter restarts it.
- It runs the services cloned in this repo. To run copies somewhere else, set `YIELD_SYNC_ROOT=/path/to/folder`.
- Needs `tmux`, `curl`, Node.js and `npm`.
