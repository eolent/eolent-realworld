#!/usr/bin/env bash
# Sourced by verify.sh (and tested by agent/test/harness.test.sh). nuget.org times out now and then on a first restore, so a verification tries it a second time and says so: restore_retries is 1 when the
# second attempt was needed (also when it failed too), and the report shows such a verification as "restore retried", not as a clean one.
restore_retries=0
# restore_with_retry <solution>
restore_with_retry() {
  dotnet restore "$1" && return 0
  restore_retries=1
  echo "The restore failed; trying once more."
  dotnet restore "$1"
}
