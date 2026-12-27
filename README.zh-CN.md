# Dayleaf

以纯 Markdown 文件按天组织的笔记本：今天的页面、日记、待办与笔记。支持 Windows、iPhone/iPad 与网页端，并可选配部署在 Cloudflare Workers 上的同步服务器与 MCP 工具。

“今天”顶部的周历可以展开成月历，下方依次显示随手记和日记。待办单独显示在“待办”页。要按日期查找旧日记，在“笔记”里打开 “日記” 文件夹即可，阅读后可以直接返回原文件夹。

[English](README.md)

## 构建

- **Windows 桌面端**：`cargo build --release -p dayleaf`
- **CLI**：`cargo build --release -p dayleaf-cli`
- **iOS**：在 Windows 上运行 `bash scripts/ios-mac.sh`（Mac 环境见 `AGENTS.md`）
- **网页端与同步服务器**：`cloud/dayleaf-sync-worker/`（静态网页位于 `cloud/dayleaf-sync-worker/public/`）

## 致谢

Dayleaf 是基于 Apache License 2.0 发布的独立衍生项目，源自 [Plinth](https://github.com/DEEIX-AI/plinth)（Copyright 2026 Loosand and Plinth contributors）与 [Winc](https://github.com/DEEIX-AI/Winc)（Copyright 2026 Chenyme and DEEIX AI）。完整署名与第三方许可请见 [NOTICE](NOTICE)。
