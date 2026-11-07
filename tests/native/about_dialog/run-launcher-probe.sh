#!/bin/sh
# Isolated FreeBSD native acceptance for Guiyom About -> Clair -> real xdg-open.
set -eu
umask 077

if [ "$#" -ne 1 ] || [ ! -x "$1" ]; then
  echo "usage: $0 /absolute/path/to/guiyom-unit-tests" >&2
  exit 64
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$script_dir/../../.." && pwd)
browser="$script_dir/xdg-browser-fixture.sh"
test_binary=$1

if [ ! -x /usr/local/bin/xdg-open ]; then
  echo "AD-11c native probe requires FreeBSD /usr/local/bin/xdg-open" >&2
  exit 69
fi

# Probe artifacts are private and retained under the repository build root.
# Do not alter the operator's browser preference or graphical desktop.
mkdir -p "$repo/build/tmp/ad11c-native"
dir=$(mktemp -d "$repo/build/tmp/ad11c-native/run-XXXXXXXX")
trace="$dir/browser-trace.log"
slow_release="$dir/release-slow"
timeout_release="$dir/release-timeout"
multi_a="$dir/release-multi-a"
multi_b="$dir/release-multi-b"
multi_c="$dir/release-multi-c"
multi_d="$dir/release-multi-d"

# On failure or an external timeout, let every fake browser eventually exit.
trap 'touch "$slow_release" "$timeout_release" "$multi_a" "$multi_b" "$multi_c" "$multi_d"' EXIT

# Without DISPLAY/Wayland, xdg-open selects the generic BROWSER path and
# cannot prefer an actual GUI registered URL handler before this fake one.
env -u DISPLAY -u WAYLAND_DISPLAY -u PCDM_SESSION \
    -u XDG_RUNTIME_DIR -u KDE_FULL_SESSION -u GNOME_DESKTOP_SESSION_ID \
    XDG_CURRENT_DESKTOP=X-Generic \
    BROWSER="$browser" \
    GUIYOM_AD11C_TRACE="$trace" \
    GUIYOM_AD11C_RELEASE_SLOW="$slow_release" \
    GUIYOM_AD11C_RELEASE_TIMEOUT="$timeout_release" \
    GUIYOM_AD11C_RELEASE_MULTI_A="$multi_a" \
    GUIYOM_AD11C_RELEASE_MULTI_B="$multi_b" \
    GUIYOM_AD11C_RELEASE_MULTI_C="$multi_c" \
    GUIYOM_AD11C_RELEASE_MULTI_D="$multi_d" \
    timeout 90 "$test_binary" --ad11c-launcher-probe

echo "AD-11c controlled native trace: $trace"
