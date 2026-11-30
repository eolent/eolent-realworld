#!/usr/bin/env bash
# Sourced by the agent scripts. resolve_app_dir <root> prints the folder of the application repository (eolent/eolent-realworld-example-app):
#   $APP_DIR when it is set; else the sibling folder ../eolent-realworld-example-app. There is no other place: the application is not in this repository.
resolve_app_dir() {
  local root="$1" sibling
  if [[ -n "${APP_DIR:-}" ]]; then
    [[ -d "$APP_DIR" ]] || { echo "APP_DIR $APP_DIR is not a folder." >&2; return 1; }
    (cd "$APP_DIR" && pwd)
    return
  fi
  sibling="$(cd "$root/.." && pwd)/eolent-realworld-example-app"
  [[ -d "$sibling" ]] || { echo "No application repository: clone eolent/eolent-realworld-example-app next to this one, or set APP_DIR." >&2; return 1; }
  echo "$sibling"
}
