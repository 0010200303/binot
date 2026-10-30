#!/usr/bin/env bash
# builds (optionally) and runs the Binot GDExtension test suite headlessly.
#
# usage:
#   ./run_tests.sh                 # run all tests
#   ./run_tests.sh --build         # rebuild the extension first
#   ./run_tests.sh --filter=float  # run matching suites
#
# The Godot executable is taken from $GODOT_BIN, then from PATH (godot4/godot),
# then from a few possible known local locations.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$ROOT_DIR/godot-project"

GODOT="${GODOT_BIN:-}"
if [[ -z "$GODOT" ]]; then
  for candidate in godot4 godot; do
    if command -v "$candidate" >/dev/null 2>&1; then
      GODOT="$(command -v "$candidate")"
      break
    fi
  done
fi
if [[ -z "$GODOT" ]]; then
  for candidate in \
    "$HOME/Desktop/godot" \
    "$HOME/godot/godot" \
    /usr/local/bin/godot \
    /usr/bin/godot; do
    if [[ -x "$candidate" ]]; then
      GODOT="$candidate"
      break
    fi
  done
fi
if [[ -z "$GODOT" || ! -x "$GODOT" ]]; then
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
  echo ">> Building GDExtension (template_release, linux x86_64)"
  ( cd "$ROOT_DIR" && scons platform=linux target=template_release arch=x86_64 api_version=4.7 -j "$(nproc)" ) || {
    echo "error: build failed" >&2
    exit 2
  }
fi

output="$(mktemp)"
trap 'rm -f "$output"' EXIT

if command -v flock >/dev/null 2>&1; then
  flock "${TMPDIR:-/tmp}/binot-tests.lock" \
    timeout 300 "$GODOT" --headless --path "$PROJECT_DIR" \
      --script res://tests/run_tests.gd -- "${runner_args[@]}" 2>&1 | tee "$output"
else
  timeout 300 "$GODOT" --headless --path "$PROJECT_DIR" \
    --script res://tests/run_tests.gd -- "${runner_args[@]}" 2>&1 | tee "$output"
fi
status=${PIPESTATUS[0]}

if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:' "$output"; then
  echo "" >&2
  echo "error: GDScript errors were emitted during the test run." >&2
  exit 1
fi

exit "$status"
