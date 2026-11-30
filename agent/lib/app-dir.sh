#!/usr/bin/env bash
# Sourced by the agent scripts. resolve_app_dir <root> prints the folder of the application repository:
#   $APP_DIR when it is set; else the sibling folder ../eolent-realworld-example-app when it exists; else <root> itself
#   (the application is still in this repository: the state before the split of docs/plans/split-harness-and-application.md).
resolve_app_dir() {
  local root="$1" sibling
  if [[ -n "${APP_DIR:-}" ]]; then
    [[ -d "$APP_DIR" ]] || { echo "APP_DIR $APP_DIR is not a folder." >&2; return 1; }
    (cd "$APP_DIR" && pwd)
    return
  fi
  sibling="$(cd "$root/.." && pwd)/eolent-realworld-example-app"
  if [[ -d "$sibling" ]]; then echo "$sibling"; else echo "$root"; fi
}
