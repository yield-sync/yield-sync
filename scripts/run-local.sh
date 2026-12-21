#!/usr/bin/env bash
set -euo pipefail

SESSION="yield-sync"
SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
# The services are cloned inside this repo (scripts/clone-all.sh)
ROOT="${YIELD_SYNC_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
COMMAND="${YIELD_SYNC_COMMAND:-cargo run}"

# Deploy order, with each service's local port. Each one starts once the one before it answers, since it needs that
# service's tables.
SERVICES=(
	server:8080
	service-asset:8081
	service-security:8082
	service-cryptocurrency:8083
	service-candle:8084
	service-portfolio:8085
)

if [[ "${1:-}" == "kill" ]]; then
	tmux kill-session -t "$SESSION" 2>/dev/null && echo "Killed $SESSION" || echo "$SESSION isn't running"
	exit 0
fi

if [[ "${1:-}" == "wait" ]]; then
	echo "Waiting for :$2"

	until curl -s -o /dev/null "http://localhost:$2/"; do
		sleep 2
	done

	exit 0
fi

# tmux runs this when the window resizes: health back to one line, the three rows of services the same height
if [[ "${1:-}" == "layout" ]]; then
	tmux resize-pane -t "$2" -y 1

	height=$(tmux display-message -p -t "$2" "#{window_height}")
	row=$(( (height - 4) / 3 ))

	tmux resize-pane -t "$3" -y "$row"
	tmux resize-pane -t "$4" -y "$row"
	exit 0
fi

# One line, refreshed every 10 seconds: "22:14:05  server UP  service-asset UP  service-security DOWN ...". The names
# drop "service-" only when the full line won't fit the pane.
if [[ "${1:-}" == "health" ]]; then
	while true; do
		line="$(date +%H:%M:%S) "
		short_line="$line"
		plain_length=${#line}

		for service in "${SERVICES[@]}"; do
			name="${service%%:*}"
			port="${service##*:}"
			code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 2 "http://localhost:$port/" || true)

			if [[ "$code" == "000" ]]; then
				status="\e[31mDOWN\e[0m"
				plain_length=$(( plain_length + ${#name} + 7 ))
			else
				status="\e[32mUP\e[0m"
				plain_length=$(( plain_length + ${#name} + 5 ))
			fi

			line+="  $name $status"
			short_line+="  ${name#service-} $status"
		done

		if (( plain_length > $(tput cols 2>/dev/null || echo 200) )); then
			line="$short_line"
		fi

		printf "\r\e[K%b" "$line"
		sleep 10
	done
fi

if ! tmux has-session -t "$SESSION" 2>/dev/null; then
	for service in "${SERVICES[@]}"; do
		name="${service%%:*}"

		if [[ ! -f "$ROOT/$name/Cargo.toml" ]]; then
			echo "Missing $ROOT/$name. Run: ./scripts/clone-all.sh" >&2
			exit 1
		fi
	done

	for service in "${SERVICES[@]}"; do
		name="${service%%:*}"

		if [[ -f "$ROOT/$name/Cargo.toml" ]]; then
			echo "==> Building $name"
			(cd "$ROOT/$name" && cargo build) || { echo "Build failed: $name" >&2; exit 1; }
		fi
	done

	# Sends a service's command to its pane: the first service starts right away, every other one waits for the one
	# before it
	start_in_pane()
	{
		local pane_id=$1 name=$2 previous_port=""

		for service in "${SERVICES[@]}"; do
			if [[ "${service%%:*}" == "$name" ]]; then
				break
			fi

			previous_port="${service##*:}"
		done

		tmux select-pane -t "$pane_id" -T "$name"

		if [[ -z "$previous_port" ]]; then
			tmux send-keys -t "$pane_id" "$COMMAND" Enter
		else
			tmux send-keys -t "$pane_id" "'$SCRIPT' wait $previous_port && $COMMAND" Enter
		fi
	}

	# A one-line health strip across the top, then the services in deploy order, left to right, top to bottom:
	# | health                                     |
	# | server           | service-asset          |
	# | service-security | service-cryptocurrency |
	# | service-candle   | service-portfolio      |
	# Built at the terminal's real size, so tmux doesn't stretch the panes unevenly on attach.
	columns=$(tput cols 2>/dev/null || echo 160)
	lines=$(tput lines 2>/dev/null || echo 45)

	server=$(tmux new-session -d -s "$SESSION" -n services -x "$columns" -y "$lines" -c "$ROOT/server" -P -F "#{pane_id}")
	tmux set-option -t "$SESSION" pane-border-status top
	tmux set-option -t "$SESSION" pane-border-format " #{pane_title} "

	# Rows first, then each row split in half, so both columns share the row heights
	health=$(tmux split-window -v -b -l 1 -t "$server" -c "$ROOT" -P -F "#{pane_id}")
	security=$(tmux split-window -v -l 67% -t "$server" -c "$ROOT/service-security" -P -F "#{pane_id}")
	candle=$(tmux split-window -v -l 50% -t "$security" -c "$ROOT/service-candle" -P -F "#{pane_id}")
	asset=$(tmux split-window -h -t "$server" -c "$ROOT/service-asset" -P -F "#{pane_id}")
	cryptocurrency=$(tmux split-window -h -t "$security" -c "$ROOT/service-cryptocurrency" -P -F "#{pane_id}")
	portfolio=$(tmux split-window -h -t "$candle" -c "$ROOT/service-portfolio" -P -F "#{pane_id}")

	tmux set-hook -t "$SESSION" window-resized "run-shell \"'$SCRIPT' layout $health $server $security\""

	start_in_pane "$server" server
	start_in_pane "$asset" service-asset
	start_in_pane "$security" service-security
	start_in_pane "$cryptocurrency" service-cryptocurrency
	start_in_pane "$candle" service-candle
	start_in_pane "$portfolio" service-portfolio

	tmux select-pane -t "$health" -T "health"
	tmux send-keys -t "$health" "'$SCRIPT' health" Enter
	tmux select-pane -t "$server"
fi

if [[ -n "${TMUX:-}" ]]; then
	tmux switch-client -t "$SESSION"
else
	tmux attach -t "$SESSION"
fi
