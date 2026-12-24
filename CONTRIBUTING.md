# 参与贡献 / Contributing

感谢关注本项目！欢迎以下贡献：

- **新机型验证**：在其他机型上测试后提交 Issue，附上 `bug_report` 模板要求的环境信息。
- **Bug 修复**：脚本、安装器、文档错误。
- **文档改进**：翻译、勘误、补充排障经验。

## 流程

1. Fork 本仓库并创建分支（`git checkout -b fix/xxx`）。
2. 修改代码；涉及脚本改动请在目标机器上实际跑通安装/卸载流程。
3. 提交信息用祈使句简述（如 `fix: 读取重试未处理 RTNC 非零`）。
4. 发起 Pull Request，说明改动动机与验证方式。

## 约定

- 脚本兼容 Ubuntu/Debian 系（bash + systemd + acpi-call-dkms）。
- **任何 EC/WMI 写入改动必须先有只读验证过程**——这是本项目的核心安全原则
  （见 [docs/PITFALLS.md](docs/PITFALLS.md) 坑 1）。
