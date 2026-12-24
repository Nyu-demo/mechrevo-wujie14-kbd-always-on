#!/usr/bin/env bash
# 单元测试：parse_reply 解析逻辑
# 函数体通过 sed 从 bin/kbd-always-on 提取 —— 测的保证是生产代码本身。
set -u
cd "$(dirname "$0")/.."

eval "$(sed -n '/^parse_reply()/,/^}/p' bin/kbd-always-on)"
type parse_reply >/dev/null 2>&1 || { echo "无法提取 parse_reply"; exit 1; }

pass=0; fail=0
check() { # name expected_RTNc expected_KBTL expected_KBTH raw
  local name="$1" er="$2" el="$3" eh="$4" raw="$5"
  RTNC=''; KBTL=''; KBTH=''
  if parse_reply "$raw" && [ "$RTNC" = "$er" ] && [ "$KBTL" = "$el" ] && [ "$KBTH" = "$eh" ]; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL: $name  (期望 $er/$el/$eh, 实际 RTNC='$RTNC' KBTL='$KBTL' KBTH='$KBTH' 解析状态=$?)"
    fail=$((fail + 1))
  fi
}
check_fail() { # name raw —— 必须解析失败
  local name="$1" raw="$2"
  RTNC=''; KBTL=''; KBTH=''
  if ! parse_reply "$raw"; then
    echo "PASS: $name (按预期解析失败)"
    pass=$((pass + 1))
  else
    echo "FAIL: $name (本应失败却成功: RTNC=$RTNC KBTL=$KBTL KBTH=$KBTH)"
    fail=$((fail + 1))
  fi
}

# 1. 标准返回：成功 + 亮度1 + 常亮
check "标准格式 成功/亮度1/常亮" 00 01 ff \
  '[{0x00,0x00,0x00,0x00},{0x00,0x01,0xff,0x00}]'

# 2. acpi_call 可能带反斜杠转义的变体
check "反斜杠转义变体 成功/亮度2/短超时" 00 02 00 \
  '[\{0x00,0x00,0x00,0x00,\},\{0x00,0x02,0x00,\}]'

# 3. 大写十六进制
check "大写十六进制 成功/亮度1/常亮" 00 01 ff \
  '[{0x00,0x00,0x00,0x00},{0x00,0x01,0xFF,0x00}]'

# 4. 逗号后带空格
check "带空格变体 成功/亮度2/常亮" 00 02 ff \
  '[{0x00, 0x00}, {0x00, 0x02, 0xff}]'

# 5. RTNC 非零（EC 竞态）应解析成功但 RTNC=01 —— 由调用方决定重试
check "RTNC非零(EC竞态)" 01 01 ff \
  '[{0x00,0x00,0x00,0x00},{0x01,0x01,0xff,0x00}]'

# 6. 无 buffer（模块报错输出）必须失败
check_fail "无buffer错误输出" '0xffffffffffffffff'

# 7. 返回体不足3字节必须失败
check_fail "返回体过短" '[{0x00},{0x00,0x01}]'

# 8. 空输出必须失败
check_fail "空输出" ''

echo "--------------------------------"
echo "通过 $pass / $((pass + fail))"
[ "$fail" -eq 0 ]
