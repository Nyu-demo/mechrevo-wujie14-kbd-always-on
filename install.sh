#!/usr/bin/env bash
#
# install.sh —— 机械革命无界14 2026 键盘背光常亮 一键安装
#
# 用法:
#   curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/install.sh | sudo bash   # 在线一键安装
#   bash install.sh                              # 下载后在终端运行（非 root 会自动提权）
#   bash install.sh --force                      # 跳过机型检查
#
# 安装内容:
#   1. 确认/安装 acpi_call 内核模块 (DKMS)
#   2. 安装 /usr/local/sbin/kbd-always-on（读档位 -> 写超时0xFF -> 回读验证）
#   3. 安装并启用 systemd 服务 kbd-always-on.service（每次开机执行）
set -euo pipefail

REPO_OWNER='Nyu-demo'
REPO_NAME='mechrevo-wujie14-kbd-always-on'
RAW_BASE="https://raw.githubusercontent.com/${REPO_OWNER}/${REPO_NAME}/main"
FORCE=0

usage() {
  cat <<'EOF'
用法: install.sh [--force] [-h|--help]
  --force   跳过机型检查（非目标机型上强行安装有风险，不建议）
EOF
}

for a in "$@"; do
  case "$a" in
    --force) FORCE=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf '未知参数: %s\n' "$a" >&2; usage >&2; exit 2 ;;
  esac
done

log() { printf '[install] %s\n' "$*"; }
die() { printf '[install] 错误: %s\n' "$*" >&2; exit 1; }

# ---------- 提权（终端用 sudo，图形环境用 pkexec 密码框） ----------
SELF="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"
if [ "$(id -u)" -ne 0 ]; then
  if [ ! -f "$SELF" ]; then
    die "管道方式运行无法自动提权，请改为: curl -fsSL ${RAW_BASE}/install.sh | sudo bash"
  fi
  if [ -t 1 ] || [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    exec sudo bash "$SELF" "$@"
  else
    exec pkexec bash "$SELF" "$@"
  fi
fi

SCRIPT_DIR="$(cd "$(dirname "$SELF")" && pwd)"

# ---------- 取文件：本地仓库优先，否则从 GitHub raw 下载 ----------
fetch() { # $1 = 相对路径；输出本地文件路径
  local rel="$1"
  if [ -f "${SCRIPT_DIR}/${rel}" ]; then
    printf '%s' "${SCRIPT_DIR}/${rel}"
    return 0
  fi
  local tmp
  tmp="$(mktemp)"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "${RAW_BASE}/${rel}" -o "$tmp" || { rm -f "$tmp"; return 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$tmp" "${RAW_BASE}/${rel}" || { rm -f "$tmp"; return 1; }
  else
    rm -f "$tmp"
    return 1
  fi
  printf '%s' "$tmp"
}

# ---------- 1. 机型检查 ----------
VENDOR="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
BOARD="$(cat /sys/class/dmi/id/board_name 2>/dev/null || true)"
log "机型: sys_vendor=${VENDOR:-?}, board_name=${BOARD:-?}"
if [ "$FORCE" -ne 1 ]; then
  if ! printf '%s %s' "$VENDOR" "$BOARD" | grep -qi 'MECHREVO.*WUJIE'; then
    if [ -t 0 ]; then
      printf '⚠ 当前机型不在已验证列表内（已验证: 机械革命无界14 2026 / Lark4-LNL）。\n'
      printf '  本工具通过固件 WMI 方法写 EC，不同固件行为未知，可能无效甚至异常。继续? [y/N] '
      read -r ans
      [ "$ans" = 'y' ] || [ "$ans" = 'Y' ] || die "已取消"
    else
      die "非目标机型（非交互式）。确认要强行安装请加 --force"
    fi
  fi
fi

# ---------- 2. SecureBoot 提醒 ----------
if command -v mokutil >/dev/null 2>&1 && mokutil --sb-state 2>/dev/null | grep -qi 'enabled'; then
  log "⚠ SecureBoot 已启用：acpi_call 是未签名模块，可能无法加载。建议在 BIOS 中关闭 SecureBoot。"
fi

# ---------- 3. acpi_call 模块 ----------
if [ ! -e /proc/acpi/call ]; then
  if ! modprobe acpi_call 2>/dev/null; then
    if command -v apt-get >/dev/null 2>&1; then
      log "acpi_call 未安装，正在安装 acpi-call-dkms ..."
      apt-get install -y acpi-call-dkms || die "apt 安装 acpi-call-dkms 失败（内核头文件缺失？先试 sudo apt update）"
      modprobe acpi_call || die "acpi_call 模块加载失败（SecureBoot 开启？见上方提醒）"
    else
      die "缺少 acpi_call 模块，且本机无 apt-get，请手动安装 acpi-call-dkms"
    fi
  fi
fi
[ -e /proc/acpi/call ] || die "/proc/acpi/call 不存在"
log "acpi_call 就绪 ✓"

# ---------- 4. 安装脚本与服务 ----------
KBD_SRC="$(fetch bin/kbd-always-on)" || die "无法获取 bin/kbd-always-on"
SVC_SRC="$(fetch systemd/kbd-always-on.service)" || die "无法获取 systemd/kbd-always-on.service"
install -m 755 "$KBD_SRC" /usr/local/sbin/kbd-always-on
install -m 644 "$SVC_SRC" /etc/systemd/system/kbd-always-on.service
# fetch 的临时文件（下载模式）用完即删
if [ "$KBD_SRC" != "${SCRIPT_DIR}/bin/kbd-always-on" ]; then rm -f "$KBD_SRC"; fi
if [ "$SVC_SRC" != "${SCRIPT_DIR}/systemd/kbd-always-on.service" ]; then rm -f "$SVC_SRC"; fi
log "已安装 /usr/local/sbin/kbd-always-on 与 kbd-always-on.service ✓"

# ---------- 5. 启用并执行 ----------
systemctl daemon-reload
systemctl enable --now kbd-always-on.service

if systemctl is-active --quiet kbd-always-on.service; then
  log "✅ 安装成功，服务已启用（每次开机自动写入常亮）。"
  log "   手动重跑: sudo systemctl restart kbd-always-on"
  log "   查看状态: systemctl status kbd-always-on"
else
  printf '[install] ❌ 服务执行失败，最近日志:\n' >&2
  journalctl -u kbd-always-on.service -n 20 --no-pager >&2 || true
  exit 1
fi
