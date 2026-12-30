# Prism Aura

A Codex skill and macOS menu bar app for coordinating local and cloud AI models. See who’s working, adjust delegation, and track token usage in real time.

## 安装

准备 macOS 26 或更新版本、Codex、Python 3 和 Xcode 命令行工具（如未安装，运行 `xcode-select --install`）。下载仓库 ZIP 并解压，在包含 install.sh 的目录打开终端，运行

```bash
bash install.sh
```

脚本在本机编译并签名，将技能安装到 `~/.agents/skills/collaboration-mode`，应用安装到 `~/Applications/Studio PrismAura.app`。遇到同名安装会停止。升级前请先退出应用并移走这两项作为备份。

## 第一次协作

在 Codex 新对话中输入以下内容。如果技能未出现，请重启 Codex。

> $collaboration-mode 帮我配置协作模型，先确认连接，再等我分配任务。

可选接入本机 Ollama 或已配置 API 服务的 Cherry Studio。按提示选择最多四个助手，加上 Codex 共五个模型。确认协作程度后再派单，滑块越高，Codex 参与越多。最小化到菜单栏后点击图标可恢复窗口。普通任务无需开启技能。

## 隐私与费用

只向云端派发获准共享的公开或合成内容。不要在对话中粘贴密钥。服务商可能按用量收费。窗口默认排除缓存输入，Token 占比不能直接换算为账单或订阅额度。

[模型图标来源](Prism/SOURCES.md)
