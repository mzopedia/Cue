#!/usr/bin/env bash
# Cue 只读健康诊断脚本（参考 antigravity-hakimi doctor 思路）
set -euo pipefail

APP="${1:-/Applications/Cue.app}"
DATA_DIR="$HOME/Library/Application Support/Cue"
PROMPTS_FILE="$DATA_DIR/prompts.json"

ok()   { printf '  [OK]   %s\n' "$1"; }
warn() { printf '  [WARN] %s\n' "$1"; }
fail() { printf '  [FAIL] %s\n' "$1"; }

echo "Cue 健康检查"
echo "--------------------------------------------"

# 1. Toolchain
if command -v swift >/dev/null 2>&1; then
  SWIFT_VER="$(swift --version 2>&1 | head -n 1)"
  ok "Swift 工具链可用: $SWIFT_VER"
else
  fail "未找到 swift（请安装 Xcode Command Line Tools: xcode-select --install）"
fi

# 2. Installed App
if [[ -d "$APP" ]]; then
  VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null || echo "unknown")"
  BID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist" 2>/dev/null || echo "unknown")"
  ok "应用已安装: $APP (v$VER, $BID)"
else
  warn "尚未安装到 ${APP}（可运行 bash ./build-cue.sh 一键构建安装）"
fi

# 3. Code signature
if [[ -d "$APP" ]]; then
  if /usr/bin/codesign --verify --strict "$APP" >/dev/null 2>&1; then
    SIGN_INFO="$(/usr/bin/codesign -dvv "$APP" 2>&1 || true)"
    AUTH="$(echo "$SIGN_INFO" | awk -F= '/^Authority=/{print $2; exit}')"
    if [[ -n "$AUTH" ]]; then
      ok "代码签名有效（持久化证书: $AUTH — 升级重建不会丢系统权限）"
    else
      warn "代码签名有效（临时 ad-hoc 签名 — 建议在终端交互运行 bash ./build-cue.sh 启用持久化签名）"
    fi
  else
    fail "代码签名校验未通过，请重新运行 bash ./build-cue.sh"
  fi
fi

# 4. Running status
if pgrep -x "Cue" >/dev/null 2>&1; then
  PID="$(pgrep -x "Cue" | head -n 1)"
  ok "Cue 正在运行 (PID $PID)"
else
  warn "Cue 当前未运行（可运行 open \"$APP\" 启动）"
fi

# 5. Local data store
if [[ -f "$PROMPTS_FILE" ]]; then
  COUNT="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(len(d["prompts"]) if isinstance(d,dict) and "prompts" in d else len(d))' "$PROMPTS_FILE" 2>/dev/null || echo "?")"
  ok "本地数据文件正常: ${PROMPTS_FILE}（共 ${COUNT} 条 Prompt）"
else
  warn "尚未生成本地数据文件（首次启动 Cue 时会自动创建于 ${PROMPTS_FILE}）"
fi

# 6. Persistent Keychain cert status
CERT_FOUND="$(/usr/bin/security find-identity -v -p codesigning 2>/dev/null | grep 'Cue Local Codesign' || true)"
if [[ -n "$CERT_FOUND" ]]; then
  ok "钥匙串已存在持久化签名证书: Cue Local Codesign"
else
  warn "尚未配置本机签名证书 Cue Local Codesign（交互运行 bash ./build-cue.sh 时可一键创建）"
fi

echo "--------------------------------------------"
