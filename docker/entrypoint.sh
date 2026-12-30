#!/bin/sh
# Tinydroid container entrypoint.
#
# Modes:
#   smoke <app.apk> [outdir]   headless: install, launch, wait, screenshot
#   serve [app.apk]            screen at :8080, adb at :5555 (publish both
#                              on 127.0.0.1 only; adb has no auth)
#   console                    Tinydroid device shell
#   <anything else>            passed to tinydroid as-is, e.g. --help
#
# Environment:
#   NET=1            let apps use the network (default: off for smoke,
#                    on for serve)
#   WAIT_MS=10000    smoke: ms to wait before the screenshot
#   APP_PACKAGE=com.example.app
#                    smoke: package to open after install (--app only
#                    installs; without this the screenshot is the
#                    Tinydroid home screen)
#   SCRIPT="..."     smoke: full --script override (release commands:
#                    wait, tap, swipe, key, text, rotate, shot, mem)
#   SIZE=1080x1920 DPI=420 LOCALE=id-ID TV=1
#   TINYDROID_DATA   device storage folder (default /data)
#   TINYDROID_STATS=1  re-enable Tinydroid telemetry (default: --no-stats)
set -eu

BIN="${TINYDROID_HOME:-/opt/tinydroid}/tinydroid"
DATA="${TINYDROID_DATA:-/data}"
mkdir -p "$DATA"

if [ -x /usr/bin/chromium ]; then
  TINYDROID_BROWSER="${TINYDROID_BROWSER:-/usr/bin/chromium}"
  export TINYDROID_BROWSER
fi

# Tinydroid locks the host /dev/full node to enforce one device per
# computer. If this container did not get that node from a real host
# (devtmpfs), it will refuse to start with exit code 3. Say so plainly.
preflight() {
  if ! grep -Eq ' /dev(/full)? .* - devtmpfs ' /proc/self/mountinfo 2>/dev/null; then
    echo "tinydroid: /dev/full here is not the host node; Tinydroid will refuse to start." >&2
    echo "tinydroid: run with:  docker run -v /dev/full:/dev/full ..." >&2
    echo "tinydroid: in GitLab CI, add \"/dev/full:/dev/full\" to the runner's docker volumes." >&2
  fi
}

stats_arg="--no-stats"
[ "${TINYDROID_STATS:-0}" = "1" ] && stats_arg=""

shape_args=""
[ -n "${SIZE:-}" ] && shape_args="$shape_args --size $SIZE"
[ -n "${DPI:-}" ] && shape_args="$shape_args --dpi $DPI"
[ -n "${LOCALE:-}" ] && shape_args="$shape_args --locale $LOCALE"
[ "${TV:-0}" = "1" ] && shape_args="$shape_args --tv"

mode="${1:-serve}"
case "$mode" in
  smoke)
    apk="${2:?usage: smoke <app.apk> [outdir]}"
    out="${3:-/work/out}"
    mkdir -p "$out"
    open_cmd=""
    [ -n "${APP_PACKAGE:-}" ] && open_cmd="wait 1000; app $APP_PACKAGE; "
    script="${SCRIPT:-${open_cmd}wait ${WAIT_MS:-10000}; shot $out/screen.png; mem}"
    net_arg=""
    [ "${NET:-0}" = "1" ] && net_arg="--net"
    preflight
    # shellcheck disable=SC2086
    exec "$BIN" $stats_arg $shape_args $net_arg \
      --data "$DATA" --app "$apk" --script "$script" --log "${LOG:-4}"
    ;;
  serve)
    apk="${2:-}"
    app_arg=""
    [ -n "$apk" ] && app_arg="--app $apk"
    net_arg="--net"
    [ "${NET:-1}" = "0" ] && net_arg=""
    preflight
    echo "tinydroid: screen http://localhost:8080  adb localhost:5555" >&2
    # shellcheck disable=SC2086
    exec "$BIN" $stats_arg $shape_args $net_arg $app_arg \
      --data "$DATA" --serve 8080 --adb 5555 --log "${LOG:-4}"
    ;;
  console)
    preflight
    # shellcheck disable=SC2086
    exec "$BIN" $stats_arg $shape_args --data "$DATA" --console
    ;;
  *)
    # Raw tinydroid arguments, e.g. --help or a custom --script run.
    # Telemetry stays off unless TINYDROID_STATS=1.
    # shellcheck disable=SC2086
    exec "$BIN" $stats_arg "$@"
    ;;
esac
