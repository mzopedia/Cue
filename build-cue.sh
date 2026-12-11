#!/usr/bin/env bash
# Cue.app 一键构建、持久签名与原子安装脚本（参考 antigravity-hakimi 安装体验）
#
# 用法:
#   bash ./build-cue.sh                          # 一步到位：编译 + 持久签名 + 原子安装 /Applications/Cue.app + 启动
#   bash ./build-cue.sh --icon ~/Pictures/a.png  # 指定自定义应用图标（自动加 macOS 圆角留白遮罩）
#   bash ./build-cue.sh --stage-only             # 仅在 /tmp 沙盒试构建并验签，不动 /Applications
#   bash ./build-cue.sh --doctor                 # 只读健康诊断
#   bash ./build-cue.sh --uninstall              # 卸载 /Applications/Cue.app（保留本地 Prompt 数据）
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="/Applications/Cue.app"
APP_NAME="Cue"
BUNDLE_ID="com.cue.app"
VERSION="0.3.0"

STAGE_ONLY=0
AUTO_OPEN=1
ICON_PATH=""
RAW_ICON=0
FORCE_DEFAULT_ICON=0
FORCE_ADHOC=0
SIGN_IDENTITY_OPT=""
RUN_DOCTOR=0
DO_UNINSTALL=0

usage() {
  cat <<'EOF'
用法: bash ./build-cue.sh [选项]

默认行为（直接运行 bash ./build-cue.sh 即可）：
  - 使用本机原生 Swift 工具链以 Release 模式编译 Cue（零 Electron / 零外部依赖）
  - 首次在交互终端运行时自动创建本机持久化签名证书 "Cue Local Codesign"（保留辅助功能权限；非交互自动回退 ad-hoc）
  - 沙盒验签通过后，原子替换 /Applications/Cue.app（失败自动回滚）并自动启动/重启 Cue

选项:
  --app <path>              指定输出 .app 路径（默认: /Applications/Cue.app）
  --version <ver>           可选：覆写 Info.plist 版本号（默认: 0.1.0，CI 发版用）
  -i, --icon <path>         可选：指定本地图片 (PNG/JPG/WebP/HEIC/ICNS) 作为应用图标（升级时自动沿用旧自定义图标）
  --raw-icon                可选：配合 --icon 使用，不添加 macOS 圆角留白遮罩
  --default-icon            可选：恢复为内置默认极简图标
  --stage-only              仅在 /tmp 沙盒试构建并验签，不写入 /Applications、不重启应用
  --no-open, --no-restart   安装完成后不自动启动 Cue
  --sign-identity <id>      可选：指定代码签名证书名称或 40 位 SHA-1（也支持 CUE_CODESIGN_IDENTITY 环境变量）
  --adhoc                   可选：强制使用临时 ad-hoc 签名
  --doctor                  运行只读健康诊断并退出
  --uninstall               卸载目标 Cue.app（保留 ~/Library/Application Support/Cue 数据）
  -h, --help                显示帮助信息
EOF
}

require_arg() {
  if [[ $# -lt 2 || -z "${2:-}" ]]; then
    echo "选项 $1 需要提供参数值" >&2
    exit 2
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --app)
      require_arg "$@"
      APP="$2"
      shift 2
      ;;
    --version)
      require_arg "$@"
      VERSION="${2#v}"
      shift 2
      ;;
    -i|--icon)
      require_arg "$@"
      ICON_PATH="$2"
      shift 2
      ;;
    --raw-icon)
      RAW_ICON=1
      shift
      ;;
    --default-icon)
      FORCE_DEFAULT_ICON=1
      shift
      ;;
    --stage-only)
      STAGE_ONLY=1
      shift
      ;;
    --no-open|--no-restart)
      AUTO_OPEN=0
      shift
      ;;
    --sign-identity)
      require_arg "$@"
      SIGN_IDENTITY_OPT="$2"
      shift 2
      ;;
    --adhoc)
      FORCE_ADHOC=1
      shift
      ;;
    --doctor)
      RUN_DOCTOR=1
      shift
      ;;
    --uninstall)
      DO_UNINSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "未知选项: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "$RUN_DOCTOR" -eq 1 ]]; then
  exec bash "$SCRIPT_DIR/scripts/doctor.sh" "$APP"
fi

if [[ "$DO_UNINSTALL" -eq 1 ]]; then
  echo "==> 停止运行中的 Cue（如有）"
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
  sleep 0.3
  if [[ -d "$APP" ]]; then
    rm -rf "$APP"
    echo "==> 已移除 $APP"
  else
    echo "==> 未找到 $APP"
  fi
  echo "    本地 Prompt 数据已保留在: $HOME/Library/Application Support/Cue"
  exit 0
fi

# 1. Dependency checks
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Cue 仅支持 macOS。" >&2
  exit 1
fi
command -v swift >/dev/null 2>&1 || { echo "缺少 swift，请先运行: xcode-select --install" >&2; exit 1; }
command -v codesign >/dev/null 2>&1 || { echo "缺少 codesign (macOS Command Line Tools)" >&2; exit 1; }

# 2. Build Release executable via SwiftPM
echo "==> [1/4] 编译原生 Release 二进制 (swift build -c release)"
cd "$SCRIPT_DIR"
swift build -c release --product Cue
BIN_DIR="$(swift build -c release --show-bin-path)"
BUILT_BIN="$BIN_DIR/Cue"
if [[ ! -x "$BUILT_BIN" ]]; then
  echo "未找到编译产物: $BUILT_BIN" >&2
  exit 1
fi

# 3. Assemble isolated staging bundle in /tmp
WORK="$(mktemp -d "${TMPDIR:-/tmp}/cue-stage.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/${APP_NAME}.app"
mkdir -p "$STAGE/Contents/MacOS" "$STAGE/Contents/Resources"

# Copy binary with fresh inode (prevents Apple Silicon cs_blob kernel cache issues)
cp "$BUILT_BIN" "$STAGE/Contents/MacOS/$APP_NAME"
chmod 755 "$STAGE/Contents/MacOS/$APP_NAME"

# Bundle author's curated prompts snapshot for offline first-launch seeding
if [[ -f "$SCRIPT_DIR/prompts/curated.json" ]]; then
  cp "$SCRIPT_DIR/prompts/curated.json" "$STAGE/Contents/Resources/curated-prompts.json"
fi

# Info.plist
cat > "$STAGE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${APP_NAME}</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSAppleEventsUsageDescription</key>
  <string>Cue 需要读取浏览器当前标签页的标题和链接，以便收存 Prompt 时自动记录出处。</string>
</dict>
</plist>
EOF

# Icon generation / custom icon preservation
echo "==> [2/4] 生成应用图标 (AppIcon.icns)"
CUSTOM_ICON_FLAG="false"
ICON_DST="$STAGE/Contents/Resources/AppIcon.icns"

if [[ -n "$ICON_PATH" ]]; then
  ICON_ARGS=("$ICON_DST" --image "$ICON_PATH")
  [[ "$RAW_ICON" -eq 1 ]] && ICON_ARGS+=(--raw)
  swift "$SCRIPT_DIR/scripts/make-icon.swift" "${ICON_ARGS[@]}"
  CUSTOM_ICON_FLAG="true"
elif [[ "$FORCE_DEFAULT_ICON" -eq 0 && -f "$APP/Contents/Resources/cue-build-meta.json" && -f "$APP/Contents/Resources/AppIcon.icns" ]] && grep -q '"customIcon": true' "$APP/Contents/Resources/cue-build-meta.json" 2>/dev/null; then
  cp "$APP/Contents/Resources/AppIcon.icns" "$ICON_DST"
  CUSTOM_ICON_FLAG="true"
  echo "    已沿用旧版自定义图标（如需还原默认图标请加 --default-icon）"
else
  swift "$SCRIPT_DIR/scripts/make-icon.swift" "$ICON_DST"
fi

# 4. Resolve signing identity & sign staged bundle
echo "==> [3/4] 代码签名与严格验签"
SIGN_ARGS=()
[[ "$FORCE_ADHOC" -eq 1 ]] && SIGN_ARGS+=(--adhoc)
[[ -n "$SIGN_IDENTITY_OPT" ]] && SIGN_ARGS+=(--identity "$SIGN_IDENTITY_OPT")

# Protect already persistently-signed installation from accidental silent downgrade to ad-hoc
EXISTING_PERSISTENT=0
if [[ "$STAGE_ONLY" -eq 0 && "$FORCE_ADHOC" -eq 0 && -d "$APP" ]]; then
  if /usr/bin/codesign -dvv "$APP" 2>&1 | grep -q '^Authority='; then
    EXISTING_PERSISTENT=1
  fi
fi

SIGN_OUT="$(bash "$SCRIPT_DIR/scripts/codesign-helper.sh" ${SIGN_ARGS[@]+"${SIGN_ARGS[@]}"})"
SIGN_MODE="${SIGN_OUT%%|*}"
SIGN_REST="${SIGN_OUT#*|}"
SIGN_ID="${SIGN_REST%%|*}"

if [[ "$EXISTING_PERSISTENT" -eq 1 && "$SIGN_MODE" == "adhoc" ]]; then
  echo "提示：检测到已安装的 $APP 使用持久化签名，当前为非交互模式将回退 ad-hoc；如不想重置辅助功能权限，请在交互终端运行或加 --adhoc 明确确认。" >&2
fi

BUILD_TS="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
cat > "$STAGE/Contents/Resources/cue-build-meta.json" <<EOF
{
  "name": "${APP_NAME}",
  "version": "${VERSION}",
  "builtAt": "${BUILD_TS}",
  "signMode": "${SIGN_MODE}",
  "customIcon": ${CUSTOM_ICON_FLAG}
}
EOF

# Fresh inode right before codesign
cp -p "$STAGE/Contents/MacOS/$APP_NAME" "$STAGE/Contents/MacOS/$APP_NAME.inode"
mv -f "$STAGE/Contents/MacOS/$APP_NAME.inode" "$STAGE/Contents/MacOS/$APP_NAME"

/usr/bin/codesign --force --sign "$SIGN_ID" --identifier "$BUNDLE_ID" "$STAGE"
/usr/bin/codesign --verify --strict "$STAGE"
echo "    签名方式: $SIGN_MODE ($SIGN_ID) · 校验通过"

if [[ "$STAGE_ONLY" -eq 1 ]]; then
  echo "==> [4/4] 沙盒试构建完成（--stage-only，未改动 ${APP}）"
  exit 0
fi

# 5. Atomic install / replace with rollback
echo "==> [4/4] 原子安装到 $APP"
PARENT_DIR="$(dirname "$APP")"
mkdir -p "$PARENT_DIR"

if [[ ! -w "$PARENT_DIR" ]]; then
  echo "目标目录不可写: ${PARENT_DIR}（可使用 --app ~/Applications/Cue.app 安装到用户目录）" >&2
  exit 1
fi

WAS_RUNNING=0
if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
  WAS_RUNNING=1
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x "$APP_NAME" >/dev/null 2>&1 || break
    sleep 0.15
  done
fi

SAME_VOL_STAGE="$PARENT_DIR/.Cue.app.staging.$$"
BACKUP_APP="$PARENT_DIR/.Cue.app.prev.$$"
rm -rf "$SAME_VOL_STAGE" "$BACKUP_APP"

cp -R -p "$STAGE" "$SAME_VOL_STAGE"
/usr/bin/xattr -dr com.apple.quarantine "$SAME_VOL_STAGE" >/dev/null 2>&1 || true

rollback() {
  rm -rf "$SAME_VOL_STAGE"
  if [[ -d "$BACKUP_APP" && ! -d "$APP" ]]; then
    mv "$BACKUP_APP" "$APP"
  fi
}

if [[ -d "$APP" ]]; then
  if ! mv "$APP" "$BACKUP_APP"; then
    rollback
    echo "备份旧版 $APP 失败" >&2
    exit 1
  fi
fi

if ! mv "$SAME_VOL_STAGE" "$APP"; then
  rollback
  echo "替换 $APP 失败，已自动回滚旧版" >&2
  exit 1
fi

rm -rf "$BACKUP_APP"
/usr/bin/codesign --verify --strict "$APP"

echo "==> 安装成功: $APP"
if [[ "$AUTO_OPEN" -eq 1 ]]; then
  open -n "$APP"
  if [[ "$WAS_RUNNING" -eq 1 ]]; then
    echo "    已重启 Cue（按 ⌥⌘P 唤起，按 ⌥⌘S 随手收存）"
  else
    echo "    已启动 Cue（常驻顶部菜单栏 · 按 ⌥⌘P 唤起，按 ⌥⌘S 随手收存）"
  fi
fi
