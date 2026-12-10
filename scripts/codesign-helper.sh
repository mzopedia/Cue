#!/usr/bin/env bash
# Cue persistent local code-signing helper (inspired by antigravity-hakimi):
# - Resolves or auto-creates a per-machine 10-year self-signed code-signing
#   certificate ("Cue Local Codesign") in the user's login keychain so macOS
#   Accessibility / Automation TCC grants survive rebuilds and upgrades.
# - Uses macOS built-in /usr/bin/openssl & /usr/bin/security (zero Homebrew / sudo).
# - Gracefully falls back to ad-hoc ("-") in non-interactive sessions or if cancelled.
set -euo pipefail

CERT_NAME="${CUE_CODESIGN_CERT_NAME:-Cue Local Codesign}"
VALIDITY_DAYS=3650
FORCE_ADHOC=0
EXPLICIT_IDENTITY="${CUE_CODESIGN_IDENTITY:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --adhoc)
      FORCE_ADHOC=1
      shift
      ;;
    --identity)
      EXPLICIT_IDENTITY="${2:-}"
      shift 2
      ;;
    --cert-name)
      CERT_NAME="${2:-$CERT_NAME}"
      shift 2
      ;;
    *)
      shift
      ;;
  esac
done

get_login_keychain() {
  local db="$HOME/Library/Keychains/login.keychain-db"
  local legacy="$HOME/Library/Keychains/login.keychain"
  if [[ -f "$db" ]]; then
    echo "$db"
  elif [[ -f "$legacy" ]]; then
    echo "$legacy"
  else
    echo "$db"
  fi
}

find_valid_identity_hash() {
  local query="$1"
  /usr/bin/security find-identity -v -p codesigning 2>/dev/null | awk -v q="$query" '
    /^[[:space:]]*[0-9]+\)/ {
      hash = $2
      match($0, /"([^"]+)"/)
      if (RSTART > 0) {
        name = substr($0, RSTART + 1, RLENGTH - 2)
        if (toupper(hash) == toupper(q) || name == q) {
          print toupper(hash)
          exit 0
        }
      }
    }
  ' || true
}

cleanup_untrusted_by_name() {
  local name="$1"
  local kc="$2"
  local hashes
  hashes="$(/usr/bin/security find-identity -p codesigning "$kc" 2>/dev/null | awk -v q="$name" '
    /CSSMERR_/ {
      hash = $2
      match($0, /"([^"]+)"/)
      if (RSTART > 0) {
        cname = substr($0, RSTART + 1, RLENGTH - 2)
        if (cname == q) print toupper(hash)
      }
    }
  ' || true)"
  while IFS= read -r h; do
    [[ -n "$h" ]] || continue
    /usr/bin/security delete-identity -Z "$h" -t "$kc" >/dev/null 2>&1 || true
  done <<< "$hashes"
}

is_interactive_desktop() {
  [[ -z "${CI:-}" && -z "${GITHUB_ACTIONS:-}" && -z "${NONINTERACTIVE:-}" ]] || return 1
  [[ -z "${SSH_CONNECTION:-}" && -z "${SSH_TTY:-}" && -z "${SSH_CLIENT:-}" ]] || return 1
  [[ -t 0 ]] || return 1
  return 0
}

if [[ "$FORCE_ADHOC" -eq 1 ]]; then
  echo "adhoc|-"
  exit 0
fi

# 1. Explicit identity passed via --identity or CUE_CODESIGN_IDENTITY
if [[ -n "$EXPLICIT_IDENTITY" ]]; then
  found="$(find_valid_identity_hash "$EXPLICIT_IDENTITY")"
  if [[ -n "$found" ]]; then
    echo "persistent|$found|$EXPLICIT_IDENTITY"
    exit 0
  else
    echo "指定的签名证书未找到或无效: $EXPLICIT_IDENTITY" >&2
    exit 1
  fi
fi

# 2. Reuse existing valid "Cue Local Codesign" cert silently
existing="$(find_valid_identity_hash "$CERT_NAME")"
if [[ -n "$existing" ]]; then
  echo "persistent|$existing|$CERT_NAME"
  exit 0
fi

# 3. Non-interactive fallback -> ad-hoc
if ! is_interactive_desktop; then
  echo "adhoc|-"
  exit 0
fi

# 4. Interactive desktop first run: create & trust self-signed codeSigning cert in login keychain
KC="$(get_login_keychain)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/cue-codesign-cert.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

cleanup_untrusted_by_name "$CERT_NAME" "$KC"

CFG="$TMP_DIR/cert.cnf"
KEY="$TMP_DIR/key.pem"
CRT="$TMP_DIR/cert.pem"
P12="$TMP_DIR/identity.p12"
P12_PASS="$(/usr/bin/openssl rand -hex 24)"

cat > "$CFG" <<EOF
[ req ]
default_bits       = 2048
distinguished_name = dn
prompt             = no
x509_extensions    = codesign_ext

[ dn ]
CN = $CERT_NAME

[ codesign_ext ]
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints       = critical, CA:FALSE
keyUsage               = critical, digitalSignature
extendedKeyUsage       = critical, codeSigning
EOF

/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$KEY" -out "$CRT" -days "$VALIDITY_DAYS" -config "$CFG" -sha256 >/dev/null 2>&1

SHA1_FP="$(/usr/bin/openssl x509 -in "$CRT" -noout -fingerprint -sha1 2>/dev/null | sed -E 's/^.*=//; s/://g' | tr '[:lower:]' '[:upper:]' || true)"

PKCS12_FLAGS=()
if /usr/bin/openssl version 2>/dev/null | grep -qiE '^OpenSSL[[:space:]]+3\.'; then
  PKCS12_FLAGS+=(-legacy)
fi
/usr/bin/openssl pkcs12 -export ${PKCS12_FLAGS[@]+"${PKCS12_FLAGS[@]}"} -inkey "$KEY" -in "$CRT" -out "$P12" -passout "pass:$P12_PASS" >/dev/null 2>&1

/usr/bin/security import "$P12" -k "$KC" -P "$P12_PASS" -T /usr/bin/codesign -T /usr/bin/security >/dev/null 2>&1

echo "==> 首次构建：正在配置本机持久化代码签名证书 \"$CERT_NAME\"" >&2
echo "    请通过 Touch ID 或登录密码批准一次，之后重新构建不会丢失辅助功能权限。" >&2

TRUST_OK=0
if /usr/bin/security add-trusted-cert -r trustRoot -p codeSign -k "$KC" "$CRT" >/dev/null 2>&1; then
  TRUST_OK=1
elif /usr/bin/security add-trusted-cert -r trustAsRoot -p codeSign -k "$KC" "$CRT" >/dev/null 2>&1; then
  TRUST_OK=1
fi

if [[ "$TRUST_OK" -eq 1 ]]; then
  verified="$(find_valid_identity_hash "${SHA1_FP:-$CERT_NAME}")"
  [[ -n "$verified" ]] || verified="$(find_valid_identity_hash "$CERT_NAME")"
  if [[ -n "$verified" ]]; then
    echo "persistent|$verified|$CERT_NAME"
    exit 0
  fi
fi

# User cancelled or trust failed: clean up untrusted identity and fall back gracefully
if [[ -n "$SHA1_FP" ]]; then
  /usr/bin/security delete-identity -Z "$SHA1_FP" -t "$KC" >/dev/null 2>&1 || true
fi
echo "==> 未批准本机签名证书，本次回退为临时 ad-hoc 签名（重新构建后可能需要重新勾选辅助功能权限）" >&2
echo "adhoc|-"
