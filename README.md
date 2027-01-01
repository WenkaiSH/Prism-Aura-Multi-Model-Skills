# Prism Aura

A Codex skill and macOS menu bar app for coordinating local and cloud AI models. See who's working, adjust delegation, and track token usage in real time.

[中文说明见下方](#中文说明)

## Why

As coding agents increasingly delegate subtasks across models, developers lose visibility into who is doing what — and what it costs. Prism Aura gives Codex users a control surface for multi-model workflows: orchestrate up to four assistant models alongside Codex, watch delegation status from the menu bar, and see per-model token usage as it happens.

## Features

- **Multi-model orchestration** — Codex coordinates up to four assistant models (local via Ollama, or cloud via API providers such as Cherry Studio), five models total including Codex itself.
- **Live delegation view** — see which model is working on what, and adjust how much Codex participates with a simple slider.
- **Token tracking** — real-time per-model token usage in the menu bar, so budget goes where you intend.
- **Privacy by design** — only approved public or synthetic content is dispatched to cloud models. Secrets are never pasted into conversations.

## Install

Requires macOS 26 or later, Codex, Python 3, and Xcode Command Line Tools (run `xcode-select --install` if needed). Download the repository ZIP, unzip it, open a terminal in the directory containing `install.sh`, and run:

```bash
bash install.sh
```

The script compiles and signs locally, installs the skill to `~/.agents/skills/collaboration-mode`, and installs the app to `~/Applications/Studio PrismAura.app`. It stops if an existing installation is found. Before upgrading, quit the app and move both items aside as a backup.

## First collaboration

In a new Codex conversation, enter the following. If the skill doesn't appear, restart Codex.

> $collaboration-mode Help me configure the collaboration models. Confirm the connections first, then wait for my task assignments.

Optionally connect a local Ollama instance or a configured Cherry Studio API service. Follow the prompts to choose up to four assistants. Confirm the collaboration level before dispatching — the higher the slider, the more Codex participates. Minimize to the menu bar and click the icon to restore the window. Ordinary tasks don't need the skill enabled.

## Privacy and cost

Only approved public or synthetic content is dispatched to cloud models. Never paste secrets into conversations. Providers may charge by usage. The window excludes cached input by default, and token share does not directly convert to billing or subscription quota.

[Model icon sources](Prism/SOURCES.md)

## License

MIT — see [LICENSE](LICENSE).

---

## 中文说明

Prism Aura 是一个 Codex 技能和 macOS 菜单栏应用，用于协调本地与云端 AI 模型。实时查看谁在工作、调整派单程度、追踪 Token 用量。

### 安装

准备 macOS 26 或更新版本、Codex、Python 3 和 Xcode 命令行工具（如未安装，运行 `xcode-select --install`）。下载仓库 ZIP 并解压，在包含 install.sh 的目录打开终端，运行：

```bash
bash install.sh
```

脚本在本机编译并签名，将技能安装到 `~/.agents/skills/collaboration-mode`，应用安装到 `~/Applications/Studio PrismAura.app`。遇到同名安装会停止。升级前请先退出应用并移走这两项作为备份。

### 第一次协作

在 Codex 新对话中输入以下内容。如果技能未出现，请重启 Codex。

> $collaboration-mode 帮我配置协作模型，先确认连接，再等我分配任务。

可选接入本机 Ollama 或已配置 API 服务的 Cherry Studio。按提示选择最多四个助手，加上 Codex 共五个模型。确认协作程度后再派单，滑块越高，Codex 参与越多。最小化到菜单栏后点击图标可恢复窗口。普通任务无需开启技能。

### 隐私与费用

只向云端派发获准共享的公开或合成内容。不要在对话中粘贴密钥。服务商可能按用量收费。窗口默认排除缓存输入，Token 占比不能直接换算为账单或订阅额度。

[模型图标来源](Prism/SOURCES.md)
