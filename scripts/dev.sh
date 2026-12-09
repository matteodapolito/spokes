#!/bin/sh
# One command for local development: build and open the app, then follow its logs in the
# foreground. Ctrl-C (or closing the terminal) quits the app.
set -eu
cd "$(dirname "$0")/.."

stop() {
    trap - INT TERM EXIT
    echo
    make --no-print-directory stop
}
trap stop INT TERM EXIT

make --no-print-directory run-app
echo "Spokes is running. Its logs follow; Ctrl-C quits it."
/usr/bin/log stream --level info --style compact --predicate 'subsystem == "app.getspokes.mac"'
