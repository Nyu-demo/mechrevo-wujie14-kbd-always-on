#!/usr/bin/env bash
#
# kbd_wmi.sh —— 手动读写键盘背光 WMI 接口（调试工具）
#
# 用法:
#   sudo ./kbd_wmi.sh get              # 读取: 亮度档 + 超时字节
#   sudo ./kbd_wmi.sh set <亮度> <超时>  # 写入，例: set 1 ff （亮度1 + 常亮）
#   亮度: 0=关 1=暗 2=亮（对应 Fn+F9 档位）
#   超时: 00=出厂短超时  ff=常亮
set -euo pipefail

METHOD='\_SB_.EWMI.WMCD'
PROC_ACPI_CALL='/proc/acpi/call'

die() { printf '错误: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "需要 root 权限"
[ -e "$PROC_ACPI_CALL" ] || modprobe acpi_call 2>/dev/null || die "acpi_call 未加载 (sudo apt install acpi-call-dkms)"

wmi_call() {
  printf '%s 0x0 0x0 %s\n' "$METHOD" "$1" > "$PROC_ACPI_CALL"
  cat "$PROC_ACPI_CALL"
}

parse_reply() {
  local body clean
  body=$(printf '%s' "$1" | grep -o '{[^}]*}' | tail -n1 || true)
  [ -n "$body" ] || return 1
  clean=$(printf '%s' "$body" | tr -d '{}\\ ')
  [ -n "$clean" ] || return 1
  local -a bytes
  IFS=',' read -ra bytes <<< "$clean"
  [ "${#bytes[@]}" -ge 3 ] || return 1
  RTNC=$(printf '%02x' "$((16#${bytes[0]#0x}))" 2>/dev/null) || return 1
  KBTL=$(printf '%02x' "$((16#${bytes[1]#0x}))" 2>/dev/null) || return 1
  KBTH=$(printf '%02x' "$((16#${bytes[2]#0x}))" 2>/dev/null) || return 1
  return 0
}

do_get() {
  local raw
  raw=$(wmi_call 'b030B0000')
  printf '原始返回: %s\n' "$raw"
  parse_reply "$raw" || die "解析失败"
  [ "$RTNC" = "00" ] || die "RTNC=0x$RTNC（EC 返回错误）"
  printf '亮度档 (KBTL) = 0x%s   超时 (KBTH) = 0x%s%s\n' \
    "$KBTL" "$KBTH" "$([ "$KBTH" = 'ff' ] && printf '  <- 常亮' || printf '  <- 短超时')"
}

do_set() {
  local level="$1" timeout="$2"
  [[ "$level" =~ ^[0-2]$ ]] || die "亮度档须为 0/1/2（当前: $level）"
  [[ "$timeout" =~ ^[0-9a-fA-F]{2}$ ]] || die "超时须为两位十六进制（00=短超时, ff=常亮）"
  local buf="b030C$(printf '%02x' "$((16#$level))")${timeout,,}"
  wmi_call "$buf" > /dev/null
  printf '已写入: %s (亮度=%s, 超时=0x%s)\n' "$buf" "$level" "${timeout,,}"
  do_get
}

case "${1:-}" in
  get) do_get ;;
  set) [ $# -eq 3 ] || die "用法: $0 set <亮度0-2> <超时hex>"; do_set "$2" "$3" ;;
  *)   die "用法: $0 get | $0 set <亮度0-2> <超时hex>" ;;
esac
