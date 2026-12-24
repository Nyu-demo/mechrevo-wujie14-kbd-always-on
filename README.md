# mechrevo-wujie14-kbd-always-on

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-Linux%20(ACPI%20%2B%20WMI)-blue)
![Verified](https://img.shields.io/badge/verified-MECHREVO%20WUJIE%202026-green)

让**机械革命无界14 2026** 的键盘背光在 Linux 上恢复"常亮"（替代 Windows 厂商控制中心的行为），一条命令安装，开机自动生效。

> **English**: Restore the always-on keyboard backlight on the MECHREVO WUJIE 14 (2026, Lark4-LNL) under Linux. The fix re-programs the EC timeout byte (0xFF) through the firmware's ACPI WMI method `\_SB.EWMI.WMCD` (`SKBT` sub-function) at every boot via a systemd service. One-line install. Full English documentation below.

---

## 目录

- [问题描述](#问题描述)
- [适用范围与已验证环境](#适用范围与已验证环境)
- [快速安装](#快速安装)
- [卸载](#卸载)
- [工作原理（简述）](#工作原理简述)
- [手动调试](#手动调试)
- [常见问题](#常见问题)
- [踩坑记录](#踩坑记录)
- [仓库结构](#仓库结构)
- [English](#english)

---

## 问题描述

- 出厂预装 Windows 时，键盘背光**常亮**（厂商控制中心软件每次开机把 EC 超时字节写成"常亮"）。
- 换装 Linux 后，没有该软件，EC 沿用出厂默认：**按键才亮，约 1 秒后自动熄灭**。
- 本项目把厂商软件做的事用脚本再做一遍，并固化为开机服务。

## 适用范围与已验证环境

**已验证机型**（唯一实测通过的配置）：

| 项目 | 值 |
|---|---|
| 机器 | 机械革命无界14 2026（`MECHREVO WUJIE Series-Lark4-LNL`，Lunar Lake） |
| BIOS | `EM_LNL326_V1.0.19`（2026-03-14） |
| 系统 | Ubuntu 26.04 LTS |
| 内核 | `7.0.0-43-generic` |
| acpi_call | 1.2.2（DKMS 方式安装） |
| SecureBoot | **disabled**（见常见问题） |
| 验证日期 | 2026-11-12（安装后实测按键背光不再熄灭，服务 `active (exited)`） |

⚠️ **其他机型/模具未验证**。本方案依赖固件 WMI 方法 `WMCD/GKBT/SKBT`，不同固件行为未知：
- 安装器会自动做机型检查，非目标机型会要求确认（`--force` 可跳过）。
- 欢迎在其他机型上测试并提交 Issue（附环境信息），成功的话我们会更新此表。

## 快速安装

### 方式一：一键安装（推荐）

```bash
curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/install.sh | sudo bash
```

### 方式二：下载后运行

1. 点击右侧 **Code → Download ZIP**，解压；
2. 在解压目录打开终端（或右键 → "在终端中打开"），运行：

```bash
bash install.sh
```

> 非 root 运行时会自动提权：在终端里走 `sudo` 密码提示；从图形环境启动则弹出图形密码框（pkexec）。

### 安装器做了什么

1. 机型检查（非已验证机型会警告并要求确认）；
2. 确认/安装 `acpi_call` 内核模块（缺失时自动 `apt install acpi-call-dkms`，DKMS 会随内核升级自动重建）；
3. 安装 `/usr/local/sbin/kbd-always-on`（读当前亮度档 → 写超时 0xFF → 回读验证）；
4. 安装并启用 `kbd-always-on.service`，立即执行一次并校验结果。

安装成功输出 `✅`，失败会打印服务日志并以非零码退出。

## 卸载

```bash
curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/uninstall.sh | sudo bash
# 或在解压目录: bash uninstall.sh
```

卸载后恢复出厂短超时行为（背光按键亮约 1 秒熄灭）。

## 工作原理（简述）

背光超时存在 EC（嵌入式控制器）里。固件暴露了 ACPI WMI 方法族 `\_SB.EWMI.WMCD`：

| 子功能 | MAFD | SUFD | 作用 |
|---|---|---|---|
| `GKBT` | 0x03 | 0x0B | 读背光（byte1=亮度档，byte2=超时字节） |
| `SKBT` | 0x03 | 0x0C | 写背光（byte2=亮度档，byte3=超时） |

- **超时字节 `0x00` = 出厂短超时，`0xFF` = 常亮**
- 调用：`\_SB_.EWMI.WMCD 0x0 0x0 b030C<亮度><超时>`（acpi-call 语法）
- EC 参数冷启动会复位，所以**每次开机都要重写**——这就是开机服务存在的意义。
- 脚本**先读当前亮度档再写**，只改超时字节，不会覆盖你 Fn+F9 的档位选择。

完整技术细节（DSDT 反编译、GKBT/SKBT 固件实现、字节布局）见 **[docs/THEORY.md](docs/THEORY.md)**。

## 手动调试

仓库附带读写工具 `bin/kbd_wmi.sh`：

```bash
sudo ./bin/kbd_wmi.sh get              # 读取: 亮度档 + 超时字节
sudo ./bin/kbd_wmi.sh set 1 ff         # 写入: 亮度1 + 常亮
sudo ./bin/kbd_wmi.sh set 1 00         # 恢复出厂短超时
```

常用服务操作：

```bash
sudo systemctl restart kbd-always-on   # 手动重跑（写入常亮）
systemctl status kbd-always-on         # 查看状态
sudo systemctl disable --now kbd-always-on  # 停用服务（EC 值保持到下次冷启动）
```

## 常见问题

**Q: 重启后又变回短超时了？**
EC 参数断电（冷启动）会复位，这正是服务每次开机执行的原因。检查 `systemctl status kbd-always-on` 是否为 `active (exited)`；被禁用后可用 `sudo systemctl enable --now kbd-always-on` 恢复。

**Q: SecureBoot 开着能用吗？**
不行。`acpi_call` 是未签名内核模块，SecureBoot 开启时无法加载。本项目验证环境为 SecureBoot disabled；请在 BIOS 中关闭，安装器检测到开启时也会提醒。

**Q: 升级内核后还能用吗？**
能，前提是通过 `acpi-call-dkms`（DKMS）安装——它会自动为新内核重新编译。安装器在模块缺失时会自动走这条路。

**Q: 会覆盖我设置的亮度档吗？**
不会。脚本先 `GKBT` 读当前档位，写入时只替换超时字节，档位保持不变。

**Q: 想恢复出厂行为？**
运行 `uninstall.sh`（见上方"卸载"），或仅写回 `sudo ./bin/kbd_wmi.sh set 1 00`。

## 踩坑记录

排障过程中踩的 7 个坑（EC 寄存器跨机型不可照抄、标准 EC 区无解时转 WMI、acpi_call 语法三连、GKBT 双读竞态、sudo 凭据超时、按键触发采样时序、内核自带驱动不可用），全部整理在 **[docs/PITFALLS.md](docs/PITFALLS.md)**——如果你也要在别的机器上做类似的事，建议先读它。

## 仓库结构

```
.
├── install.sh                  # 一键安装器（机型检查/装模块/装服务/验证）
├── uninstall.sh                # 一键卸载（恢复出厂行为）
├── bin/
│   ├── kbd-always-on           # 核心脚本：读档位 → 写超时0xFF → 回读验证
│   └── kbd_wmi.sh              # 手动读写调试工具 (get / set)
├── systemd/
│   └── kbd-always-on.service   # 开机服务（EC 冷启动复位后重新写入）
├── tests/
│   └── test_parse.sh           # 返回解析逻辑的单元测试（bash，8 用例）
├── docs/
│   ├── THEORY.md               # 技术原理：ACPI WMI、字节布局、固件实现
│   └── PITFALLS.md             # 踩坑记录
├── .github/ISSUE_TEMPLATE/     # Bug 反馈模板（含环境信息收集）
├── CONTRIBUTING.md             # 贡献指南
└── LICENSE                     # MIT
```

## 致谢与参考

- [xuwd1/mechrevo-wujie14-kmod](https://github.com/xuwd1/mechrevo-wujie14-kmod) — 上一代无界14 的 EC 背光研究
- [viewv/mechrevo-wujie14-ec](https://github.com/viewv/mechrevo-wujie14-ec) — 无界14+ 的 I2EC/XRAM 协议实现
- [acpi_call](https://github.com/acpica/acpi_call) — 内核模块，本方案的调用通道

## License

[MIT](LICENSE)

---
---

# English

**Restore the always-on keyboard backlight on the MECHREVO WUJIE 14 (2026) under Linux.**

## The problem

- On the factory Windows install, the keyboard backlight stays **on forever** (the vendor control center writes an "always-on" timeout byte to the EC on every boot).
- On Linux, without that software, the EC keeps its default short timeout: **the backlight turns on for a keypress and goes off after ~1 second**.
- This project re-programs that byte itself and persists it as a boot service.

## Supported device & verified environment

| Item | Value |
|---|---|
| Machine | MECHREVO WUJIE 14 2026 (`MECHREVO WUJIE Series-Lark4-LNL`, Lunar Lake) |
| BIOS | `EM_LNL326_V1.0.19` (2026-03-14) |
| OS | Ubuntu 26.04 LTS |
| Kernel | `7.0.0-43-generic` |
| acpi_call | 1.2.2 (installed via DKMS) |
| SecureBoot | **disabled** (see FAQ) |
| Verified | 2026-11-12 — backlight no longer times out; service `active (exited)` |

⚠️ **Other models/molds are NOT verified.** The fix depends on the firmware ACPI WMI method `WMCD/GKBT/SKBT`, which may not exist or may behave differently elsewhere. The installer performs a DMI model check and asks for confirmation on unknown machines (`--force` skips it). Reports from other machines via Issues are welcome.

## Install

### One-liner (recommended)

```bash
curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/install.sh | sudo bash
```

### Manual

Download the ZIP (**Code → Download ZIP**), extract, then run `bash install.sh` from the extracted directory. When not root, the script re-escalates itself (`sudo` in a terminal, `pkexec` dialog from a GUI session).

### What the installer does

1. Checks the DMI model (warns + asks for confirmation on unknown machines);
2. Ensures the `acpi_call` kernel module is present (auto-installs `acpi-call-dkms` via apt; DKMS rebuilds it on kernel upgrades);
3. Installs `/usr/local/sbin/kbd-always-on` (reads the current brightness level → writes timeout `0xFF` → reads back to verify);
4. Installs and enables `kbd-always-on.service`, runs it once immediately and checks the result.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/Nyu-demo/mechrevo-wujie14-kbd-always-on/main/uninstall.sh | sudo bash
```

Restores the factory short-timeout behavior.

## How it works (short version)

The backlight timeout lives in the embedded controller (EC). The firmware exposes the ACPI WMI method `\_SB.EWMI.WMCD`; sub-functions `GKBT` (MAFD=0x03, SUFD=0x0B) read and `SKBT` (MAFD=0x03, SUFD=0x0C) write the backlight state.

- **Timeout byte: `0x00` = factory short timeout, `0xFF` = always on**
- Call syntax (acpi-call): `\_SB_.EWMI.WMCD 0x0 0x0 b030C<level><timeout>`
- EC parameters reset on cold boot, hence the boot service.
- The script **reads the current brightness level first** and only replaces the timeout byte — your Fn+F9 level is preserved.

Full technical detail (DSDT decompilation, firmware implementation of GKBT/SKBT, byte layout) is in [docs/THEORY.md](docs/THEORY.md) *(currently Chinese)*.

## Manual debugging

```bash
sudo ./bin/kbd_wmi.sh get              # read level + timeout byte
sudo ./bin/kbd_wmi.sh set 1 ff         # level 1 + always-on
sudo ./bin/kbd_wmi.sh set 1 00         # back to factory short timeout
```

## FAQ

**It reverts to short timeout after reboot?**
EC parameters reset on power loss — that's exactly why the service runs at every boot. Check `systemctl status kbd-always-on` shows `active (exited)`.

**Does it work with SecureBoot enabled?**
No. `acpi_call` is an unsigned kernel module. Disable SecureBoot in BIOS (the installer warns if it detects it enabled).

**Does it survive kernel upgrades?**
Yes when installed through `acpi-call-dkms` (DKMS), which rebuilds the module automatically.

**Will it overwrite my brightness level?**
No — the script reads the current level first and only rewrites the timeout byte.

## Pitfalls

Seven lessons from the original debugging session (EC registers are not portable across models, WMI beats raw EC writes, acpi_call syntax quirks, GKBT double-read races, sudo credential expiry, event-triggered sampling timing, unusable in-kernel driver) — see [docs/PITFALLS.md](docs/PITFALLS.md) *(currently Chinese)*.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Testing on other machines and filing Issues with the environment info from the bug template is the most valuable contribution right now.

## License

[MIT](LICENSE)
