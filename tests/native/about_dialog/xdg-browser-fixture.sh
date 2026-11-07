#!/bin/sh
# Test-only BROWSER target for AD-11c. Never launches a real browser.
set -eu

: "$GUIYOM_AD11C_TRACE"
: "$GUIYOM_AD11C_RELEASE_SLOW"
: "$GUIYOM_AD11C_RELEASE_TIMEOUT"

case "$1" in
  https://example.com/ad11c-slow)
    marker=slow
    release=$GUIYOM_AD11C_RELEASE_SLOW
    ;;
  https://example.com/ad11c-timeout)
    marker=timeout
    release=$GUIYOM_AD11C_RELEASE_TIMEOUT
    ;;
  https://example.com/ad11c-reject)
    marker=reject
    release=
    ;;
  https://example.com/ad11c-multi-a)
    marker=multi-a
    release=$GUIYOM_AD11C_RELEASE_MULTI_A
    ;;
  https://example.com/ad11c-multi-b)
    marker=multi-b
    release=$GUIYOM_AD11C_RELEASE_MULTI_B
    ;;
  https://example.com/ad11c-multi-c)
    marker=multi-c
    release=$GUIYOM_AD11C_RELEASE_MULTI_C
    ;;
  https://example.com/ad11c-multi-d)
    marker=multi-d
    release=$GUIYOM_AD11C_RELEASE_MULTI_D
    ;;
  *)
    # Do not accept or hand off unexpected URLs.
    exit 78
    ;;
esac

printf '%s-start\n' "$marker" >> "$GUIYOM_AD11C_TRACE"
if [ "$marker" = reject ]; then
  printf '%s-finished\n' "$marker" >> "$GUIYOM_AD11C_TRACE"
  exit 78
fi
# Controlled hang: only the native handoff timer or an explicit test gate
# can make the xdg-open caller progress. The browser itself has no timeout.
while [ ! -f "$release" ]; do
  sleep 0.05
done
printf '%s-finished\n' "$marker" >> "$GUIYOM_AD11C_TRACE"
exit 0
