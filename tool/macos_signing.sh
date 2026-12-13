#!/usr/bin/env bash
# Stable self-signed code signing for the macOS app.
#
# macOS remembers "Always Allow" for keychain items per code signature. Ad-hoc
# signatures change on every build, so without this every rebuild (and every
# release) asks for the keychain password again. A self-signed identity keeps
# the signature's identity the same across builds. Gatekeeper still treats
# the app as from an unidentified developer; nothing changes there.
#
# Usage:
#   tool/macos_signing.sh setup          once per Mac: create the identity in the
#                                        login keychain, trust it for code
#                                        signing, and make Xcode builds use it
#   tool/macos_signing.sh export         print the GitHub secrets for CI
#   tool/macos_signing.sh ci-import      CI: load the identity from secrets
#   tool/macos_signing.sh sign APP       sign an already-built .app with it
set -euo pipefail

NAME="ChessDex Self-Signed"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOME_DIR="${CHESSDEX_SIGNING_DIR:-$HOME/.chessdex-signing}"
P12="$HOME_DIR/chessdex-signing.p12"
PASS_FILE="$HOME_DIR/p12-password"
LOCAL_XCCONFIG="$ROOT/macos/Runner/Configs/Signing.local.xcconfig"
CI_KEYCHAIN="${RUNNER_TEMP:-/tmp}/chessdex-signing.keychain-db"

have_identity() {
  security find-identity -v -p codesigning "$@" 2>/dev/null | grep -q "\"$NAME\""
}

# The system LibreSSL writes PKCS#12 files `security import` can read;
# Homebrew's OpenSSL 3+ defaults to ciphers it can't.
openssl() { /usr/bin/openssl "$@"; }

create_p12() {
  mkdir -p "$HOME_DIR"
  chmod 700 "$HOME_DIR"
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  cat > "$tmp/req.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$tmp/req.cnf" -keyout "$tmp/key.pem" -out "$tmp/cert.pem" >/dev/null 2>&1
  openssl rand -hex 16 > "$PASS_FILE"
  chmod 600 "$PASS_FILE"
  openssl pkcs12 -export -name "$NAME" \
    -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
    -passout "file:$PASS_FILE" -out "$P12"
  chmod 600 "$P12"
}

cert_pem_from_p12() {
  openssl pkcs12 -in "$1" -passin "file:$2" -nokeys -clcerts 2>/dev/null \
    | sed -n '/BEGIN CERTIFICATE/,/END CERTIFICATE/p'
}

cmd="${1:-}"
case "$cmd" in
  setup)
    if have_identity; then
      echo "\"$NAME\" is already in your keychain."
    else
      [[ -f "$P12" ]] || create_p12
      security import "$P12" -k "$HOME/Library/Keychains/login.keychain-db" \
        -P "$(cat "$PASS_FILE")" -T /usr/bin/codesign
      cert="$(mktemp)"
      cert_pem_from_p12 "$P12" "$PASS_FILE" > "$cert"
      echo "macOS will ask for your login password to trust it for code signing."
      security add-trusted-cert -r trustRoot -p codeSign \
        -k "$HOME/Library/Keychains/login.keychain-db" "$cert"
      rm -f "$cert"
    fi
    cat > "$LOCAL_XCCONFIG" <<EOF
// Written by tool/macos_signing.sh; not committed.
CODE_SIGN_IDENTITY = $NAME
EOF
    echo "Xcode builds now sign with \"$NAME\"."
    echo "The next launch asks for the keychain once more; choose Always Allow."
    ;;

  export)
    [[ -f "$P12" ]] || { echo "Run setup first." >&2; exit 1; }
    echo "Add these as GitHub Actions secrets (Settings > Secrets > Actions):"
    echo
    echo "MACOS_SIGNING_P12_PASSWORD:"
    cat "$PASS_FILE"
    echo
    echo "MACOS_SIGNING_P12_BASE64:"
    base64 < "$P12" | tr -d '\n'
    echo
    ;;

  ci-import)
    : "${MACOS_SIGNING_P12_BASE64:?missing}" "${MACOS_SIGNING_P12_PASSWORD:?missing}"
    work="$(mktemp -d)"
    echo "$MACOS_SIGNING_P12_BASE64" | base64 --decode > "$work/id.p12"
    printf '%s' "$MACOS_SIGNING_P12_PASSWORD" > "$work/pass"
    kc_pass="$(openssl rand -hex 16)"
    security create-keychain -p "$kc_pass" "$CI_KEYCHAIN"
    security set-keychain-settings -lut 3600 "$CI_KEYCHAIN"
    security unlock-keychain -p "$kc_pass" "$CI_KEYCHAIN"
    security import "$work/id.p12" -k "$CI_KEYCHAIN" \
      -P "$MACOS_SIGNING_P12_PASSWORD" -T /usr/bin/codesign
    security set-key-partition-list -S apple-tool:,apple:,codesign: \
      -s -k "$kc_pass" "$CI_KEYCHAIN" >/dev/null
    # shellcheck disable=SC2046
    security list-keychains -d user -s "$CI_KEYCHAIN" $(security list-keychains -d user | tr -d '"')
    cert_pem_from_p12 "$work/id.p12" "$work/pass" > "$work/cert.pem"
    # codesign ignores identities that aren't trusted for code signing.
    sudo security add-trusted-cert -d -r trustRoot -p codeSign \
      -k /Library/Keychains/System.keychain "$work/cert.pem"
    rm -rf "$work"
    have_identity || { echo "Identity not found after import" >&2; exit 1; }
    ;;

  sign)
    app="${2:?usage: sign path/to/app}"
    codesign --force --deep --options runtime --timestamp=none \
      --entitlements "$ROOT/macos/Runner/Release.entitlements" \
      --sign "$NAME" "$app"
    codesign --verify --deep --strict "$app"
    codesign -dr - "$app" 2>&1 | sed -n 's/^designated => /Designated requirement: /p'
    ;;

  *)
    sed -n '2,16p' "$0"
    exit 1
    ;;
esac
