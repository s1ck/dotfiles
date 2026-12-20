#!/usr/bin/env bash
# Run every tests/*-test.sh; exit non-zero if any fails.
cd "$(dirname "$0")" || exit
rc=0
for t in ./*-test.sh; do bash "$t" || rc=1; done
exit $rc
