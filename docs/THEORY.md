# 技术原理：背光超时为什么、以及如何通过 ACPI WMI 控制

> 本文是修复过程的技术深挖，面向想理解或在其他机型上复现思路的读者。
> 对应机型：机械革命无界14 2026（Lark4-LNL，Lunar Lake），BIOS EM_LNL326_V1.0.19。

## 1. 问题本质

键盘背光由 EC（嵌入式控制器）管理，**超时参数存在 EC 里**：

- Windows 上：厂商控制中心软件每次开机把超时字节写成"常亮"。
- Ubuntu 上：没有该软件，EC 沿用默认的短超时（按键亮约 1 秒熄灭）。

因此这不是 Linux 驱动缺失的问题，而是**需要把厂商软件做的事用命令再做一遍**。

## 2. 控制入口：ACPI WMI 方法族

固件暴露了标准 ACPI WMI 设备 `\_SB.EWMI`（PNP0C14，_UID="HWMI"），
其下挂 `WMAA…WMCD` 一组方法，`WMCD` 是大分发器：

- 参数1、2：`0x0 0x0`（占位）
- 参数3（buffer）：`byte0 = MAFD`（主功能组），`byte1 = SUFD`（子功能）

| 子功能 | MAFD | SUFD | 作用 |
|---|---|---|---|
| `GKBT` | 0x03 | 0x0B | 读键盘背光（亮度档 + 超时字节） |
| `SKBT` | 0x03 | 0x0C | 写键盘背光（byte2=亮度档，byte3=超时） |

### 字节含义

- **byte2（KBTL）亮度档**：`0x00`=关 / `0x01`=暗 / `0x02`=亮（对应 Fn+F9）
- **byte3（KBTH）超时**：`0x00`=短超时（出厂默认），`0xFF`=常亮

### 固件内部实现（来自 DSDT 反编译）

- `GKBT`：写命令寄存器 `ZZTT=0xD0, TIZZ=0xD7` → 读 `EC5D`(KBTL)、`TIZT`(KBTH)，
  **双读校验一致才返回 RTNC=0**——这就是实测偶发读取失败的来源（EC 改值瞬间的竞态）。
- `SKBT`：写 `ZZTT=0x10, TIZZ=0x08`，校验通过后写 `EC5F`(KBTL)、`TITT`(KBTH)。
- EC 查询事件 `_QF9` 读 `EC5D` 并映射亮度档——印证 `EC5D` 就是亮度字节。

## 3. 调用语法（acpi-call）

```
读: \_SB_.EWMI.WMCD 0x0 0x0 b030B0000
写: \_SB_.EWMI.WMCD 0x0 0x0 b030C<亮度><超时>    例: b030C01FF = 亮度1 + 常亮
```

- `b` + **十六进制串** = buffer 参数（每 2 字符 1 字节，长度须为偶数）。
  `03 0B 00 00` = {MAFD=03, SUFD=0B, 保留, 保留}；`03 0C 01 FF` = {03, 0C, 亮度, 超时}。
- 方法名与参数**空格分隔**。
- **路径写法**：`\_SB_.EWMI.WMCD`（`EWMI` 已是 4 字符名，不再补下划线；
  误写 `EWMI_` 会报 `AE_BAD_PATHNAME`）。

### 返回格式

```
[{0x00,0x00,0x00,0x00}, {RTNC, KBTL, KBTH, 0x00...}]
```

取**第二个** buffer：`byte0=RTNC`（`0x00`=成功），`byte1=KBTL`（亮度），
`byte2=KBTH`（超时）。注意不要用 sed 错位把第一个 buffer 当结果。

## 4. 为什么必须做成开机服务

EC 参数存在易失存储里，**冷启动（断电）会复位为出厂短超时**。
所以每次开机都要重写一遍——这正是 `kbd-always-on.service` 的作用。

服务脚本策略：**读当前亮度档 → 只改超时字节为 0xFF → 回读验证**，
因此不会覆盖用户 Fn+F9 的档位选择。

## 5. 为什么不直接写 EC 寄存器

排查时曾用 `ec_sys` 采样整个标准 EC 区（0x00–0xFF），**没有任何寄存器与背光同步变化**；
而且上一代机型的经验"EC 0x34=超时"在本机是**温度寄存器**，盲写会干扰温度逻辑。
WMI 方法是固件为 Windows 控制中心预留的正式通道，带互斥锁和双读校验，
比裸写 EC 安全得多。详见 [PITFALLS.md](PITFALLS.md)。

## 6. 相关参考项目

| 项目 | 与本机关系 | 关键信息 |
|---|---|---|
| `xuwd1/mechrevo-wujie14-kmod` | 上一代无界14（IP3 模具） | EC RAM 0x34=超时；**本机不适用** |
| `viewv/mechrevo-wujie14-ec` | 无界14+（ARN39P，AMD） | I2EC/XRAM 协议，XRAM 0x3E1=倒计时 |
| lkml 补丁（Donjuanplatinum） | WUJIE Series-X5SP4NAG | uniwill 平台，只控亮度不管超时 |
