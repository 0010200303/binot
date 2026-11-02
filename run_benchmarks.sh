#!/usr/bin/env bash
# builds (optionally) and runs the Binot GDExtension benchmark suite headlessly.
#
# usage:
#   ./run_benchmarks.sh                              # run all benchmarks
#   ./run_benchmarks.sh --build                      # rebuild the extension first
#   ./run_benchmarks.sh --filter=game_save           # run matching suites
#   ./run_benchmarks.sh --sizes=4,64,1024 --reps=2   # select sizes/repetitions
#   ./run_benchmarks.sh --max-seconds=5              # timeout threshold (default 5s)
#
# The Godot executable is taken from $GODOT_BIN, then from PATH (godot4/godot),
# then from a few possible known local locations.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$ROOT_DIR/godot-project"
GODOT="${GODOT_BIN:-}"
if [[ -z "$GODOT" ]]; then
  for candidate in godot4 godot "$HOME/Desktop/godot" /usr/local/bin/godot /usr/bin/godot; do
    if [[ -x "$candidate" ]] || command -v "$candidate" >/dev/null 2>&1; then
      GODOT="$candidate"; break
    fi
  done
fi
if [[ -z "$GODOT" ]]; then
  echo "error: no Godot executable found. Set GODOT_BIN=/path/to/godot." >&2
  exit 2
fi

build=0
runner_args=()
for argument in "$@"; do
  case "$argument" in
    --build) build=1 ;;
    *) runner_args+=("$argument") ;;
  esac
done
if [[ "$build" -eq 1 ]]; then
  ( cd "$ROOT_DIR" && scons platform=linux target=template_release arch=x86_64 api_version=4.7 -j "$(nproc)" ) || exit 2
fi

output="$(mktemp)"
trap 'rm -f "$output"' EXIT
timeout "${BENCH_TIMEOUT:-1800}" "$GODOT" --headless --path "$PROJECT_DIR" \
  --script res://benchmarks/run_benchmarks.gd -- "${runner_args[@]}" 2>&1 | tee "$output"
status=${PIPESTATUS[0]}
if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:' "$output"; then
  echo "error: GDScript errors were emitted during the run." >&2
  exit 1
fi
exit "$status"
