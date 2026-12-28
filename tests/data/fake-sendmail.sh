#!/bin/sh
# A pretend sendmail for the tests:
#
#   sh tests/data/fake-sendmail.sh <file> <exit code> [sendmail's arguments]
#
# writes its arguments to <file>.args and the message to <file>.mail, says
# why on its error output when it fails, and exits with the code given
# ("kill" ends it with a signal, "sleep" takes longer than any test waits).
out=$1
code=$2
shift 2
printf '%s\n' "$@" > "$out.args"
cat > "$out.mail"
case "$code" in
  kill) kill -9 $$ ;;
  sleep) exec sleep 30 ;;
esac
[ "$code" = 0 ] || echo "sendmail: refused ($code)" >&2
exit "$code"
