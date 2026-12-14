#!/usr/bin/env bash
# Run Maven, retrying only when it failed on a transfer error.
#
# Maven Central rate-limits CI. On 2026-12-14 a `workflow/java` build died with
# "Could not transfer artifact org.springframework.boot:spring-boot-starter-parent
# :pom:4.0.8 ... status code: 429, reason phrase: Too Many Requests (429)" and
# took the pull request red with it (job 151796241974).
#
# .mvn/maven.config already sets wagon's socket timeout and retry count, which
# covers a connection that dies mid-download. It does not cover a 429: the server
# answered, so there is nothing to time out, and the build fails immediately.
#
# A blind retry is the wrong shape here: it would also re-run a compile error
# three times and bury the real failure under two extra minutes. So the output is
# checked first, and only a transfer failure is retried.
#
# Usage: mvn-retry.sh <mvn args...>
set -uo pipefail

ATTEMPTS="${MVN_RETRY_ATTEMPTS:-3}"
# Overridable so the tests do not sleep.
BACKOFF="${MVN_RETRY_BACKOFF:-30}"

# Wording taken from the failure above; the 5xx and reset cases are the same
# class of answer from the same host.
TRANSIENT='Too Many Requests|status code: 50[0-9]|Connection reset|Connection timed out|Read timed out|Could not transfer artifact'

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

attempt=1
while :; do
  if mvn "$@" 2>&1 | tee "$log"; then
    exit 0
  fi

  if ! grep -qE "$TRANSIENT" "$log"; then
    echo "::error::mvn failed and the output shows no transfer error; not retrying." >&2
    exit 1
  fi

  if [ "$attempt" -ge "$ATTEMPTS" ]; then
    echo "::error::mvn still failing on a transfer error after $ATTEMPTS attempts." >&2
    exit 1
  fi

  wait=$(( BACKOFF * attempt ))
  echo "::warning::mvn attempt $attempt hit a transfer error; retrying in ${wait}s."
  sleep "$wait"
  attempt=$(( attempt + 1 ))
done
