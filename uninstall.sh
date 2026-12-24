#!/usr/bin/env bash
#
# uninstall.sh —— 卸载键盘背光常亮服务（恢复出厂默认行为）
#
# 用法:
#   bash uninstall.sh              # 终端运行（非 root 自动提权）
#   curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/uninstall.sh | sudo bash
#
# 卸载后: 背光恢复 EC 出厂短超时（按键亮约1秒熄灭）。
# 如只想临时恢复出厂而保留服务: sudo systemctl stop kbd-always-on
#                              然后用 bin/kbd_wmi.sh set 1 00 手动写回
set -euo pipefail

log() { printf '[uninstall] %s\n' "$*"; }
die() { printf '[uninstall] 错误: %s\n' "$*" >&2; exit 1; }

SELF="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"
if [ "$(id -u)" -ne 0 ]; then
  if [ ! -f "$SELF" ]; then
    die "管道方式运行无法自动提权，请改为: curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/uninstall.sh | sudo bash"
  fi
  if [ -t 1 ] || [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    exec sudo bash "$SELF" "$@"
  else
    exec pkexec bash "$SELF" "$@"
  fi
fi

if systemctl list-unit-files kbd-always-on.service >/dev/null 2>&1 \
   && systemctl cat kbd-always-on.service >/dev/null 2>&1; then
  systemctl disable --now kbd-always-on.service 2>/dev/null || true
  log "服务已停止并取消开机自启 ✓"
fi

rm -f /etc/systemd/system/kbd-always-on.service
rm -f /usr/local/sbin/kbd-always-on
systemctl daemon-reload
log "已删除 /etc/systemd/system/kbd-always-on.service 与 /usr/local/sbin/kbd-always-on ✓"
log "完成。背光将恢复出厂短超时（下次冷启动后生效；当前会话如需立即恢复: bin/kbd_wmi.sh set 1 00）"
