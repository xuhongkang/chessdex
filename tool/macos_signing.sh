#!/usr/bin/env bash
# Code signing and notarization for the macOS app.
#
# With a "Developer ID Application" certificate in the keychain, builds are
# signed with it and release DMGs are notarized, so Gatekeeper opens them
# without a warning. Without one, a stable self-signed identity is used
# instead: Gatekeeper still warns, but the keychain keeps trusting rebuilt
# apps (ad-hoc signatures change on every build, so it would ask again).
#
# Usage:
#   tool/macos_signing.sh setup          once per Mac: make Xcode builds sign
#                                        with Developer ID, or create and trust
#                                        a self-signed identity if there is none
#   tool/macos_signing.sh export [P12]   store the signing identity as GitHub
#                                        secrets (a Developer ID .p12 exported
#                                        from Keychain Access, or the
#                                        self-signed one when omitted)
#   tool/macos_signing.sh notary-secrets P8 KEY_ID ISSUER_ID
#                                        store an App Store Connect API key as
#                                        GitHub secrets for notarization
#   tool/macos_signing.sh ci-import      CI: load the identity from secrets
#   tool/macos_signing.sh sign APP       sign an already-built .app
#   tool/macos_signing.sh notarize DMG   sign, notarize and staple a .dmg
set -euo pipefail

NAME="ChessDex Self-Signed"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOME_DIR="${CHESSDEX_SIGNING_DIR:-$HOME/.chessdex-signing}"
P12="$HOME_DIR/chessdex-signing.p12"
PASS_FILE="$HOME_DIR/p12-password"
LOCAL_XCCONFIG="$ROOT/macos/Runner/Configs/Signing.local.xcconfig"
CI_KEYCHAIN="${RUNNER_TEMP:-/tmp}/chessdex-signing.keychain-db"
DEVELOPER_ID_CAS=(DeveloperIDG2CA.cer DeveloperIDCA.cer)

# The system LibreSSL writes PKCS#12 files `security import` can read;
# Homebrew's OpenSSL 3+ defaults to ciphers it can't.
openssl() { /usr/bin/openssl "$@"; }

developer_id() {
  security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/^ *[0-9]*) [0-9A-F]* "\(Developer ID Application: .*\)"$/\1/p' | head -n 1
}

have_identity() {
  grep -q "\"$1\"" <<< "$(security find-identity -v -p codesigning 2>/dev/null)"
}

# MACOS_SIGN_IDENTITY overrides; otherwise Developer ID wins over self-signed.
identity() {
  if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
    echo "$MACOS_SIGN_IDENTITY"
  else
    local id
    id="$(developer_id)"
    echo "${id:-$NAME}"
  fi
}

is_developer_id() { [[ "$1" == "Developer ID Application:"* ]]; }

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

need_gh() {
  command -v gh >/dev/null || { echo "Install the GitHub CLI (gh) first." >&2; exit 1; }
}

cmd="${1:-}"
case "$cmd" in
  setup)
    id="$(developer_id)"
    if [[ -n "$id" ]]; then
      echo "Using \"$id\"."
    else
      id="$NAME"
      if have_identity "$NAME"; then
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
    fi
    cat > "$LOCAL_XCCONFIG" <<EOF
// Written by tool/macos_signing.sh; not committed.
CODE_SIGN_IDENTITY = $id
EOF
    echo "Xcode builds now sign with \"$id\"."
    echo "The next launch asks for the keychain once more; choose Always Allow."
    ;;

  export)
    need_gh
    if [[ -n "${2:-}" ]]; then
      p12="$2"
      read -rsp "Password for $p12: " pass
      echo
      pass_file="$(mktemp)"
      trap 'rm -f "$pass_file"' EXIT
      printf '%s' "$pass" > "$pass_file"
      grep -q CERTIFICATE <<< "$(cert_pem_from_p12 "$p12" "$pass_file")" \
        || { echo "Can't read $p12 with that password." >&2; exit 1; }
    else
      [[ -f "$P12" ]] || { echo "Run setup first, or pass a .p12." >&2; exit 1; }
      p12="$P12"
      pass="$(cat "$PASS_FILE")"
    fi
    base64 < "$p12" | tr -d '\n' | gh secret set MACOS_SIGNING_P12_BASE64
    printf '%s' "$pass" | gh secret set MACOS_SIGNING_P12_PASSWORD
    echo "Stored MACOS_SIGNING_P12_BASE64 and MACOS_SIGNING_P12_PASSWORD."
    ;;

  notary-secrets)
    need_gh
    p8="${2:?usage: notary-secrets AuthKey_XXXX.p8 KEY_ID ISSUER_ID}"
    key_id="${3:?missing KEY_ID}"
    issuer="${4:?missing ISSUER_ID}"
    grep -q 'BEGIN PRIVATE KEY' "$p8" || { echo "$p8 is not a .p8 key." >&2; exit 1; }
    base64 < "$p8" | tr -d '\n' | gh secret set APPLE_API_KEY_P8_BASE64
    printf '%s' "$key_id" | gh secret set APPLE_API_KEY_ID
    printf '%s' "$issuer" | gh secret set APPLE_API_ISSUER_ID
    echo "Stored APPLE_API_KEY_P8_BASE64, APPLE_API_KEY_ID and APPLE_API_ISSUER_ID."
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
    cert_pem_from_p12 "$work/id.p12" "$work/pass" > "$work/cert.pem"
    if grep -q 'Developer ID Application' <<< "$(openssl x509 -in "$work/cert.pem" -noout -subject)"; then
      # Keychain Access exports only the leaf; codesign needs the chain.
      for ca in "${DEVELOPER_ID_CAS[@]}"; do
        curl -fsSL "https://www.apple.com/certificateauthority/$ca" -o "$work/$ca"
        security import "$work/$ca" -k "$CI_KEYCHAIN" || true
      done
    else
      # codesign ignores self-signed identities that aren't trusted for it.
      sudo security add-trusted-cert -d -r trustRoot -p codeSign \
        -k /Library/Keychains/System.keychain "$work/cert.pem"
    fi
    security set-key-partition-list -S apple-tool:,apple:,codesign: \
      -s -k "$kc_pass" "$CI_KEYCHAIN" >/dev/null
    # shellcheck disable=SC2046
    security list-keychains -d user -s "$CI_KEYCHAIN" $(security list-keychains -d user | tr -d '"')
    rm -rf "$work"
    id="$(identity)"
    have_identity "$id" || { echo "Identity not found after import" >&2; exit 1; }
    echo "Signing with \"$id\"."
    ;;

  sign)
    app="${2:?usage: sign path/to/app}"
    id="$(identity)"
    # Notarization needs a secure timestamp; the self-signed path skips the
    # round trip to Apple.
    if is_developer_id "$id"; then ts=--timestamp; else ts=--timestamp=none; fi
    codesign --force --deep --options runtime "$ts" \
      --entitlements "$ROOT/macos/Runner/Release.entitlements" \
      --sign "$id" "$app"
    codesign --verify --deep --strict "$app"
    codesign -dr - "$app" 2>&1 | sed -n 's/^designated => /Designated requirement: /p'
    ;;

  notarize)
    dmg="${2:?usage: notarize path/to/dmg}"
    id="$(identity)"
    is_developer_id "$id" || { echo "Notarization needs a Developer ID identity." >&2; exit 1; }
    : "${APPLE_API_KEY_P8_BASE64:?missing}" "${APPLE_API_KEY_ID:?missing}" "${APPLE_API_ISSUER_ID:?missing}"
    codesign --force --timestamp --sign "$id" "$dmg"
    key="$(mktemp -d)/AuthKey.p8"
    trap 'rm -rf "$(dirname "$key")"' EXIT
    echo "$APPLE_API_KEY_P8_BASE64" | base64 --decode > "$key"
    auth=(--key "$key" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID")
    result="$(xcrun notarytool submit "$dmg" "${auth[@]}" --wait --timeout 30m --output-format json)"
    echo "$result"
    status="$(plutil -extract status raw - <<< "$result" 2>/dev/null || true)"
    if [[ "$status" != "Accepted" ]]; then
      sub="$(plutil -extract id raw - <<< "$result" 2>/dev/null || true)"
      [[ -n "$sub" ]] && xcrun notarytool log "$sub" "${auth[@]}" || true
      echo "Notarization failed: ${status:-no status}" >&2
      exit 1
    fi
    xcrun stapler staple "$dmg"
    spctl --assess --type open --context context:primary-signature -v "$dmg"
    ;;

  *)
    sed -n '2,23p' "$0"
    exit 1
    ;;
esac
