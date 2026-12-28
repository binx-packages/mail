#!/bin/sh
# Makes the test certificates: a certificate authority of the tests' own
# (ca.pem), Mailpit's certificate for "localhost" signed by it (server.pem,
# server.key), and another authority that signed nothing here (other-ca.pem),
# to check a server signed by someone else is refused. Valid for 100 years;
# test keys only, never used anywhere else. Run from this folder.
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 36500 \
  -subj "/CN=binx mail test CA" -keyout "$tmp/ca.key" -out ca.pem 2>/dev/null
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 36500 \
  -subj "/CN=another test CA" -keyout "$tmp/other.key" -out other-ca.pem 2>/dev/null

openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
  -subj "/CN=localhost" -keyout server.key -out "$tmp/server.csr" 2>/dev/null
printf 'subjectAltName=DNS:localhost\nbasicConstraints=CA:FALSE\nkeyUsage=digitalSignature\nextendedKeyUsage=serverAuth\n' > "$tmp/ext"
openssl x509 -req -in "$tmp/server.csr" -CA ca.pem -CAkey "$tmp/ca.key" -CAcreateserial -CAserial "$tmp/ca.srl" \
  -days 36500 -extfile "$tmp/ext" -out server.pem 2>/dev/null
chmod 644 server.key

# A stand-in for Amazon SNS's signing certificate (RSA, as SNS's is): the
# webhook tests sign notifications with its key, as SNS would.
openssl req -x509 -newkey rsa:2048 -nodes -days 36500 \
  -subj "/CN=sns.ca-central-1.amazonaws.com" -keyout sns.key -out sns.pem 2>/dev/null
chmod 644 sns.key
