#!/bin/bash
# Creates the self-signed "Picky Release" code signing certificate (valid for
# 100 years) and imports it into the login keychain. Run it once.
#
# Why: Picky isn't signed with a paid Developer ID. macOS ties the Screen
# Recording permission to the signature, so every release must be signed with
# the same certificate, or users have to grant the permission again.
#
# Back up the .p12 file it writes (e.g. in a password manager). If the
# certificate is lost, a new one forces every user to re-grant the permission.
#
# Run: scripts/create-release-cert.sh [output dir for the .p12, default: ~]
# KEYCHAIN=<path> imports into another keychain instead (used for testing).

set -euo pipefail

NAME="Picky Release"
OUT_DIR="${1:-$HOME}"
P12="$OUT_DIR/$NAME.p12"
KEYCHAIN="${KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"

if [[ -e "$P12" ]]; then
  echo "$P12 already exists, not overwriting it." >&2
  exit 1
fi

if [[ -z "${P12_PASSWORD:-}" ]]; then
  read -rs -p "Password for the .p12 backup: " P12_PASSWORD
  echo
fi
# OpenSSL reads it from the environment (-passout env:), keeping it out of `ps`.
export P12_PASSWORD

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF

# macOS's own LibreSSL writes a .p12 that `security import` can read.
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 36500 \
  -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$NAME" -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
  -out "$P12" -passout env:P12_PASSWORD

# -T lets codesign use the key without a keychain prompt.
security import "$P12" -k "$KEYCHAIN" -f pkcs12 -P "$P12_PASSWORD" -T /usr/bin/codesign

echo
echo "Created \"$NAME\" (expires $(/usr/bin/openssl x509 -in "$TMP/cert.pem" -noout -enddate | cut -d= -f2))."
echo "Back up $P12 and its password, then delete the file."
