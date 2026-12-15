#!/usr/bin/env bash
# Run textlint with a @mizchi/textlint-rule-preset-human preset, from a pinned
# toolchain kept in a cache directory. Nothing is installed into the project
# being linted, and its own .textlintrc is not read.
#
#   textlint.sh [--preset NAME] [textlint options] FILE...
set -euo pipefail

presets="ja-cleanup ja-diagnostics ja-mizchi ja-pulp en-cleanup en-diagnostics"
preset=ja-cleanup

usage() {
    cat >&2 <<USAGE
usage: textlint.sh [--preset NAME] [textlint options] FILE...
presets: $presets (default: ja-cleanup)
textlint options pass through, e.g. --fix, --format json
USAGE
    exit 2
}

case "${1:-}" in
    --preset) [ $# -ge 2 ] || usage; preset=$2; shift 2 ;;
    --preset=*) preset=${1#--preset=}; shift ;;
    -h|--help) usage ;;
esac
[ $# -ge 1 ] || usage
case " $presets " in
    *" $preset "*) ;;
    *) echo "textlint.sh: unknown preset '$preset' (one of: $presets)" >&2; exit 2 ;;
esac

if ! command -v node >/dev/null || ! command -v npm >/dev/null; then
    echo "textlint.sh: node and npm are required" >&2
    exit 2
fi

skill_dir=$(cd -P "$(dirname "$0")/.." && pwd)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/agent-skills/textlint"

# Reinstall only when the pinned versions change. The stamp is written after a
# successful install, so an interrupted one is retried on the next run.
stamp="$cache/.installed-lock.json"
if ! cmp -s "$skill_dir/package-lock.json" "$stamp" ||
    [ ! -x "$cache/node_modules/.bin/textlint" ]; then
    mkdir -p "$cache"
    rm -f "$stamp"
    cp "$skill_dir/package.json" "$skill_dir/package-lock.json" "$cache/"
    (cd "$cache" && npm ci --ignore-scripts --no-audit --no-fund --loglevel=error >&2) || {
        echo "textlint.sh: installing textlint into $cache failed" >&2
        exit 2
    }
    cp "$skill_dir/package-lock.json" "$stamp"
fi

rc="$cache/textlintrc.$preset.json"
printf '{"rules":{"@mizchi/textlint-rule-preset-human/%s":true}}\n' "$preset" >"$rc"

exec "$cache/node_modules/.bin/textlint" \
    --config "$rc" \
    --rules-base-directory "$cache/node_modules" \
    "$@"
