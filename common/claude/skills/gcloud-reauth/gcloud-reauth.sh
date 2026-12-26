#!/usr/bin/env bash
# gcloud-reauth.sh - run gcloud's browserless login in a detached tmux session
# so that a Claude Code session can relay the URL and the pasted code.
#
#   gcloud-reauth.sh start [--adc]   start the login and print the URL;
#                                    exit 3 if a login is already running
#   gcloud-reauth.sh code            read the code from stdin, send it to the
#                                    waiting gcloud, print OK or the error
#   gcloud-reauth.sh wait [seconds]  wait for a running login to end
#                                    (default 900 s); exit 4 on timeout
#   gcloud-reauth.sh status          print running or idle
#
# One tmux session, gcloud-auth, serves every Claude session on the host, so
# several sessions expiring at once lead to one URL and one code.

set -u

SESSION=gcloud-auth

running() { tmux has-session -t "=$SESSION" 2>/dev/null; }
pane() { tmux capture-pane -p -J -t "=$SESSION:" 2>/dev/null; }

start() {
  local cmd="gcloud auth login --no-launch-browser"
  [ "${1:-}" = "--adc" ] && cmd="gcloud auth application-default login --no-launch-browser"
  if running; then
    echo "A gcloud login is already running in tmux session $SESSION."
    echo "Do not post another URL. Run: $0 wait"
    exit 3
  fi
  # The echo and sleep keep the pane, and its exit code, readable after
  # gcloud ends; `code` kills the session once it has read the result.
  tmux new-session -d -s "$SESSION" -x 250 -y 50 "$cmd; echo \"EXIT=\$?\"; sleep 300"
  local i
  for i in $(seq 1 30); do
    if pane | grep -q "verification code"; then
      pane | grep -o 'https://accounts\.google\.com/[^[:space:]]*'
      return 0
    fi
    if pane | grep -q '^EXIT='; then
      pane | grep -E 'ERROR' >&2
      tmux kill-session -t "=$SESSION" 2>/dev/null
      exit 1
    fi
    sleep 1
  done
  echo "gcloud showed no login URL within 30 s; see: tmux attach -t $SESSION" >&2
  exit 1
}

code() {
  local c i result
  running || { echo "No gcloud login is running; start one first." >&2; exit 1; }
  IFS= read -r c
  c="${c//[[:space:]]/}"
  [ -n "$c" ] || { echo "Empty code." >&2; exit 1; }
  tmux send-keys -t "=$SESSION:" -l -- "$c"
  tmux send-keys -t "=$SESSION:" Enter
  unset c
  for i in $(seq 1 60); do
    result=$(pane | grep -E '^EXIT=' | tail -1)
    [ -n "$result" ] && break
    sleep 1
  done
  # The pane echoes the code after the prompt, so only the error lines and
  # the exit code are printed, never the whole pane.
  if [ "$result" = "EXIT=0" ]; then
    tmux kill-session -t "=$SESSION" 2>/dev/null
    echo "OK: gcloud login finished."
  elif [ -n "$result" ]; then
    pane | grep -E '^ERROR' >&2
    tmux kill-session -t "=$SESSION" 2>/dev/null
    echo "FAILED: start a new login and ask for a new code." >&2
    exit 1
  else
    echo "gcloud did not finish within 60 s; the session $SESSION is left running." >&2
    exit 1
  fi
}

wait_done() {
  local limit="${1:-900}" i
  for i in $(seq 1 "$limit"); do
    running || { echo "The gcloud login has ended. Rerun the failed command."; return 0; }
    sleep 1
  done
  echo "The gcloud login is still waiting after $limit s." >&2
  exit 4
}

case "${1:-}" in
  start) shift; start "$@" ;;
  code) code ;;
  wait) shift; wait_done "$@" ;;
  status) running && echo running || echo idle ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
