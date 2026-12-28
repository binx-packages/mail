#!/bin/sh
# Runs the package's tests with coverage: ./test.sh [binx test arguments]
#
# Real servers in Docker, all on 127.0.0.1:
#
#   Mailpit, STARTTLS required, logins     SMTP 22001, API 22011
#   Mailpit, TLS from the start, logins    SMTP 22002, API 22012
#   Mailpit, no TLS, any login             SMTP 22003, API 22013
#   PostgreSQL, for queued messages        22020
#
# Mailpit (axllent/mailpit) keeps what it receives and shows it through its
# HTTP API, so the tests read back the exact message that arrived. Its
# certificate (tests/data/server.pem) is signed by the tests' own authority
# (tests/data/ca.pem; tests/data/make-certs.sh makes them). Pretend servers in
# the tests play what real ones rarely do (odd SMTP replies, dropped
# connections, every HTTP provider's API and errors, token servers,
# webhooks' certificates), on ports 22027 to 22199: all below 32768, where
# Linux never picks the local port of an outgoing connection, so none is
# ever taken by chance on CI. MAILPIT_IMAGE and POSTGRES_IMAGE choose other
# versions.
#
# ./test.sh --up starts the servers and leaves them running, to run single
# test files with `binx test`; ./test.sh --down removes them.
set -eu
cd "$(dirname "$0")"

mailpit="${MAILPIT_IMAGE:-axllent/mailpit:v1.33.0}"
postgres="${POSTGRES_IMAGE:-postgres:17-alpine}"
certs="$PWD/tests/data"
names="binx-mail-starttls binx-mail-tls binx-mail-plain binx-mail-postgres"

stop() {
  for n in $names; do
    docker rm -fv "$n" >/dev/null 2>&1 || true
  done
  rm -rf .test-sendmail
}
stop
if [ "${1:-}" = "--down" ]; then
  exit 0
fi

docker run -d --name binx-mail-starttls -p 127.0.0.1:22001:1025 -p 127.0.0.1:22011:8025 \
  -v "$certs:/certs:ro" "$mailpit" --smtp-disable-rdns \
  --smtp-tls-cert /certs/server.pem --smtp-tls-key /certs/server.key \
  --smtp-require-starttls --smtp-auth-file /certs/users.txt >/dev/null
docker run -d --name binx-mail-tls -p 127.0.0.1:22002:1025 -p 127.0.0.1:22012:8025 \
  -v "$certs:/certs:ro" "$mailpit" --smtp-disable-rdns \
  --smtp-tls-cert /certs/server.pem --smtp-tls-key /certs/server.key \
  --smtp-require-tls --smtp-auth-file /certs/users.txt >/dev/null
docker run -d --name binx-mail-plain -p 127.0.0.1:22003:1025 -p 127.0.0.1:22013:8025 \
  "$mailpit" --smtp-disable-rdns --smtp-auth-accept-any --smtp-auth-allow-insecure >/dev/null
docker run -d --name binx-mail-postgres -p 127.0.0.1:22020:5432 \
  --tmpfs /var/lib/postgresql/data \
  -e POSTGRES_USER=mail -e POSTGRES_PASSWORD=montreal -e POSTGRES_DB=mail "$postgres" >/dev/null

# KEEP=1 (or --up) leaves the servers running afterwards.
if [ -z "${KEEP:-}" ] && [ "${1:-}" != "--up" ]; then
  trap stop EXIT
fi

# Ready when each answers.
tries=0
until curl -sf -o /dev/null http://127.0.0.1:22011/api/v1/info \
  && curl -sf -o /dev/null http://127.0.0.1:22012/api/v1/info \
  && curl -sf -o /dev/null http://127.0.0.1:22013/api/v1/info \
  && docker exec binx-mail-postgres pg_isready -h 127.0.0.1 -U mail -d mail >/dev/null 2>&1; do
  tries=$((tries + 1))
  if [ "$tries" -gt 60 ]; then
    echo "test.sh: the servers didn't start" >&2
    for n in $names; do docker logs "$n" >&2; done
    exit 1
  fi
  sleep 1
done

if [ "${1:-}" = "--up" ]; then
  exit 0
fi

binx test --coverage --min 100 "$@"

# The example runs too, against the same Mailpit.
if [ $# -eq 0 ]; then
  (cd examples && binx run receipts.bx)
fi
