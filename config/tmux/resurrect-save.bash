#!/usr/bin/env bash
# Wraps tmux-resurrect's save.sh for continuum's auto-save, which reads the
# script from @resurrect-save-script-path (set in tmux.conf).
#
# Two problems with the plain save:
# - Slow. For every pane it runs `ps -ao ppid,args` to find the command in
#   it, and with a hundred Claude Code processes that takes about a second;
#   with ~300 panes one save took eight minutes. Here ps runs once, and a
#   `ps` on PATH hands that output to every pane's lookup.
# - Piling up. continuum's lock covers starting a save, not the save itself,
#   and expires after 100-200 s, so when a save outlives the 15-minute
#   interval the next one starts beside it. Once ~170 were running at once,
#   and they kept the tmux server too busy to answer anything quickly. Here
#   a save does not start while the previous one runs, and one that has run
#   for an hour is taken as stuck and stopped.
state="${XDG_STATE_HOME:-$HOME/.local/state}/tmux"
pidfile="$state/resurrect-save.pid"
save="$HOME/.local/share/tmux/plugins/tmux-resurrect/scripts/save.sh"
mkdir -p "$state"

if pid="$(cat "$pidfile" 2>/dev/null)" && [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    [ -n "$(find "$pidfile" -mmin -60)" ] && exit 0
    pkill -P "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null
fi
echo $$ >"$pidfile"

bin="$(mktemp -d)"
trap 'rm -rf "$bin"; rm -f "$pidfile"' EXIT
/bin/ps -ao "ppid,args" >"$bin/ppid-args"
cat >"$bin/ps" <<EOF
#!/bin/sh
[ "\$*" = "-ao ppid,args" ] && exec cat "$bin/ppid-args"
exec /bin/ps "\$@"
EOF
chmod +x "$bin/ps"

PATH="$bin:$PATH" "$save" "$@"
