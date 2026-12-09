#!/bin/sh
# Creates a self-signed code-signing identity for local development, so macOS keeps Spokes'
# Accessibility permission across rebuilds (ad hoc builds change identity on every build).
# It belongs to no Apple team and is only for running Spokes on this Mac; release builds use
# our Developer ID. Then points app/Config/Local.xcconfig at it.
set -eu

NAME="Spokes Local Development"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
LOCAL_XCCONFIG="$(cd "$(dirname "$0")/.." && pwd)/Config/Local.xcconfig"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "\"$NAME\" already exists in your login keychain."
else
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    cat >"$work/cert.conf" <<CONF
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
CONF
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$work/cert.conf" \
        -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null
    pass="$(/usr/bin/openssl rand -hex 16)"
    /usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -name "$NAME" \
        -passout "pass:$pass" -out "$work/identity.p12" 2>/dev/null
    security import "$work/identity.p12" -k "$KEYCHAIN" -P "$pass" -T /usr/bin/codesign >/dev/null
    echo "Created \"$NAME\" in your login keychain."
fi

touch "$LOCAL_XCCONFIG"
if ! grep -q "^SPOKES_LOCAL_IDENTITY" "$LOCAL_XCCONFIG"; then
    printf 'SPOKES_LOCAL_IDENTITY = %s\n' "$NAME" >>"$LOCAL_XCCONFIG"
    echo "Local builds now sign with it (app/Config/Local.xcconfig)."
fi
