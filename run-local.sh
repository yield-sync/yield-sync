#!/usr/bin/env bash
set -euo pipefail

SESSION="yield-sync"
SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
# The services are cloned inside this repo (clone-all.sh)
ROOT="${YIELD_SYNC_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
COMMAND="${YIELD_SYNC_COMMAND:-cargo run}"

# The frontend's Vite dev server
FRONTEND_PORT=5173

# Deploy order, with each service's local port
SERVICES=(
	server:8080
	service-asset:8081
	service-security:8082
	service-cryptocurrency:8083
	service-candle:8084
	service-portfolio:8085
)

# The port each service waits on before it starts. server waits on nothing. Portfolio doesn't need candle.
declare -A WAITS_FOR=(
	[service-asset]=8080
	[service-security]=8081
	[service-cryptocurrency]=8082
	[service-candle]=8083
	[service-portfolio]=8083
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

# tmux runs this when the window resizes: health back to one line, the four rows below it the same height
if [[ "${1:-}" == "layout" ]]; then
	tmux resize-pane -t "$2" -y 1

	height=$(tmux display-message -p -t "$2" "#{window_height}")
	row=$(( (height - 5) / 4 ))

	tmux resize-pane -t "$3" -y "$row"
	tmux resize-pane -t "$4" -y "$row"
	tmux resize-pane -t "$5" -y "$row"
	exit 0
fi

# One line, refreshed every 10 seconds: "22:14:05  server UP  service-asset UP  service-security DOWN ...". The names
# drop "service-" only when the full line won't fit the pane.
if [[ "${1:-}" == "health" ]]; then
	while true; do
		line="$(date +%H:%M:%S) "
		short_line="$line"
		plain_length=${#line}

		for service in "${SERVICES[@]}" "frontend:$FRONTEND_PORT"; do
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
			echo "Missing $ROOT/$name. Run: ./clone-all.sh" >&2
			exit 1
		fi
	done

	if [[ ! -f "$ROOT/frontend/package.json" ]]; then
		echo "Missing $ROOT/frontend. Run: ./clone-all.sh" >&2
		exit 1
	fi

	for service in "${SERVICES[@]}"; do
		name="${service%%:*}"

		if [[ -f "$ROOT/$name/Cargo.toml" ]]; then
			echo "==> Building $name"
			(cd "$ROOT/$name" && cargo build) || { echo "Build failed: $name" >&2; exit 1; }
		fi
	done

	# --no-save leaves package-lock.json as it is
	echo "==> Installing frontend"
	(cd "$ROOT/frontend" && npm install --no-save) || { echo "Install failed: frontend" >&2; exit 1; }

	# Sends a service's command to its pane, after waiting for the service it depends on
	start_in_pane()
	{
		local pane_id=$1 name=$2
		local wait_port="${WAITS_FOR[$name]:-}"

		tmux select-pane -t "$pane_id" -T "$name"

		if [[ -z "$wait_port" ]]; then
			tmux send-keys -t "$pane_id" "$COMMAND" Enter
		else
			tmux send-keys -t "$pane_id" "'$SCRIPT' wait $wait_port && $COMMAND" Enter
		fi
	}

	# A one-line health strip across the top, then the services in deploy order, left to right, top to bottom:
	# | health                                    |
	# | server           | service-asset          |
	# | service-security | service-cryptocurrency |
	# | service-candle   | service-portfolio      |
	# | frontend                                  |
	# Built at the terminal's real size, so tmux doesn't stretch the panes unevenly on attach.
	columns=$(tput cols 2>/dev/null || echo 160)
	lines=$(tput lines 2>/dev/null || echo 45)

	server=$(tmux new-session -d -s "$SESSION" -n services -x "$columns" -y "$lines" -c "$ROOT/server" -P -F "#{pane_id}")
	tmux set-option -t "$SESSION" pane-border-status top
	tmux set-option -t "$SESSION" pane-border-format " #{pane_title} "

	# Rows first, then each row split in half, so both columns share the row heights
	health=$(tmux split-window -v -b -l 1 -t "$server" -c "$ROOT" -P -F "#{pane_id}")
	security=$(tmux split-window -v -l 75% -t "$server" -c "$ROOT/service-security" -P -F "#{pane_id}")
	candle=$(tmux split-window -v -l 67% -t "$security" -c "$ROOT/service-candle" -P -F "#{pane_id}")
	frontend=$(tmux split-window -v -l 50% -t "$candle" -c "$ROOT/frontend" -P -F "#{pane_id}")
	asset=$(tmux split-window -h -t "$server" -c "$ROOT/service-asset" -P -F "#{pane_id}")
	cryptocurrency=$(tmux split-window -h -t "$security" -c "$ROOT/service-cryptocurrency" -P -F "#{pane_id}")
	portfolio=$(tmux split-window -h -t "$candle" -c "$ROOT/service-portfolio" -P -F "#{pane_id}")

	tmux set-hook -t "$SESSION" window-resized "run-shell \"'$SCRIPT' layout $health $server $security $candle\""

	start_in_pane "$server" server
	start_in_pane "$asset" service-asset
	start_in_pane "$security" service-security
	start_in_pane "$cryptocurrency" service-cryptocurrency
	start_in_pane "$candle" service-candle
	start_in_pane "$portfolio" service-portfolio

	# The frontend waits on nothing
	tmux select-pane -t "$frontend" -T "frontend"
	tmux send-keys -t "$frontend" "npm run dev -- --port $FRONTEND_PORT --strictPort" Enter

	tmux select-pane -t "$health" -T "health"
	tmux send-keys -t "$health" "'$SCRIPT' health" Enter
	tmux select-pane -t "$server"
fi

if [[ -n "${TMUX:-}" ]]; then
	tmux switch-client -t "$SESSION"
else
	tmux attach -t "$SESSION"
fi
