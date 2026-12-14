#!/usr/bin/env bash
# Delete the ephemeral project. Runs under `if: always()`, so it must not fail
# the job when setup never got far enough to create anything. It DOES fail when
# a project exists and could not be deleted: that is a leak, not a test result.
set -uo pipefail

PROJECT="${1:-${PROJECT:-}}"

if [ -z "$PROJECT" ]; then
  echo "No project name given and PROJECT is unset; nothing to delete."
  exit 0
fi

if [ -z "${DIAGRID_API_KEY:-}" ]; then
  echo "DIAGRID_API_KEY is unset; cannot authenticate to delete $PROJECT." >&2
  exit 0
fi

diagrid login --api-key "$DIAGRID_API_KEY" || exit 0

# Agent-family suites run their README's documented `diagrid project delete` as
# part of the test, so by the time this runs the project is usually already gone.
# Check first, so a green run does not end with a misleading warning. This script
# still matters: it is the safety net for a suite that died before its teardown.
if ! diagrid project get "$PROJECT" >/dev/null 2>&1; then
  echo "Project $PROJECT no longer exists; nothing to delete."
  exit 0
fi

echo "Deleting project $PROJECT"
# --yes confirmed via `diagrid project delete --help` (CLI 1.36.0 and 1.119.0):
# skips the interactive confirmation prompt. `--approve` is a documented synonym.
#
# The exit code of `diagrid project delete` proves nothing: CLI 1.67.0 and
# 1.119.0 both print "Failed to delete project ...: forbidden request" and still
# exit 0. Trusting it is how every nightly project leaked while this script
# printed "Deleted". So the only evidence of a delete is the project being gone.
out="$(diagrid project delete "$PROJECT" --yes 2>&1)" || true
printf '%s\n' "$out"

# Two outcomes have to be told apart here, and only one of them is a failure.
#
# A refusal is final: "Failed to delete project ...: forbidden request" means
# the key cannot delete projects, so nothing downstream will clean this up
# either. That gets one check and a red step.
#
# An accepted delete that has not finished yet is a platform delay, not a test
# result. Deletion is asynchronous, and a project holding an MCP server has
# outlived even a ten-minute wait (run 48849626881, where the suite itself had
# already passed: 1 test, 1 passed, 0 failed). Failing the job for that reports
# someone else's latency as a broken quickstart, and no wait long enough to be
# safe is short enough to be worth paying for on every leg.
#
# Real leaks are still caught. reap-orphans.sh deletes every qs-ci-* project
# older than six hours on the nightly run and exits 1 if any survives, which is
# the right place for a leak to surface: once, loudly, not once per leg.
refused=0
case "$out" in *"Failed to delete"*) refused=1 ;; esac

tries=24
[ "$refused" -eq 1 ] && tries=1
for _ in $(seq 1 "$tries"); do
  if ! diagrid project get "$PROJECT" >/dev/null 2>&1; then
    echo "Deleted $PROJECT"
    exit 0
  fi
  sleep 5
done

if [ "$refused" -eq 1 ]; then
  echo "::error::Delete of $PROJECT was refused and the project still exists." \
    "The DIAGRID_API_KEY used by CI lacks permission to delete projects, so" \
    "reap-orphans.sh cannot clean it up either." >&2
  exit 1
fi

echo "::warning::Delete of $PROJECT was accepted but the project is still" \
  "present two minutes later. reap-orphans.sh removes it on the nightly run" \
  "if it outlives six hours."
exit 0
