---
name: 问题反馈 / Bug report
about: 安装失败、无效或有副作用时提交此模板
title: "[bug] "
labels: bug
assignees: ''
---

## 环境信息

- 机器型号（`cat /sys/class/dmi/id/board_name`）：
- BIOS 版本（`cat /sys/class/dmi/id/bios_version`）：
- 发行版与内核（`uname -a`）：
- SecureBoot（`mokutil --sb-state`）：
- acpi_call 版本（`modinfo acpi_call | head -3`）：

## 问题描述

- 安装方式（一键 curl / 下载后运行）：
- 现象：
- 期望：

## 日志

```text
# systemctl status kbd-always-on --no-pager -l
# journalctl -u kbd-always-on -n 50 --no-pager
# 手动执行的读写命令及原始返回（如：echo '\_SB_.EWMI.WMCD 0x0 0x0 b030B0000' | sudo tee /proc/acpi/call; sudo cat /proc/acpi/call）
```

## 补充

- 是否修改过本项目以外的 ACPI/EC 相关设置：
- 其他可能相关的信息：
