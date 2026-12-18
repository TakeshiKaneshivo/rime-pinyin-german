> [!WARNING]
> **本分支（`fcitx5-legacy`）已停止维护，仅作历史归档保留。**
>
> - **适用范围**：早期同时适配 **macOS Fcitx5 + 鼠须管（Squirrel）+ Windows 小狼毫（Weasel）** 的版本，皮肤风格与核心词库思路同源，但**不包含**主分支 `squirrel-weasel` 的新版目录整理、双击启动入口、国内镜像一键下载安装包、万象长句模型与扩展词库（需先自行从 [fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos) / [安装包发布页](https://github.com/fcitx-contrib/fcitx5-macos-installer/releases) 等官方渠道装好输入法本体，再在终端执行 `./build`）。
> - **停更原因**：Fcitx5 在状态提示弹窗上的交互不够智能、缺陷较多，且必须额外创建并常驻独立后台进程（`RimeStatusOSD.app`）配合辅助功能权限才能勉强兜底；虽然 Windows 端的小狼毫（Weasel）同样需要独立的后台状态提示进程（`RimeStatusOSD.exe`），但 Windows 端系统适配很完善、无额外权限摩擦，而 macOS 上鼠须管（Squirrel）原生状态气泡就已足够顺手，因此作者不打算继续适配维护 Fcitx5。
> - **推荐使用方式**：
>   - 日常使用 macOS 鼠须管或 Windows 小狼毫，请直接切换到默认主分支 **`squirrel-weasel`**；
>   - 如果你对 macOS Fcitx5 感兴趣，欢迎自行拉取本分支，结合 `squirrel-weasel` 分支的最新结构与配置（或直接让 AI Coding Agent 对齐 `squirrel-weasel`）继续完善。

# Rime 全套跨平台备份（macOS 鼠须管 + macOS Fcitx5-Rime + Windows 小狼毫）

本目录是可直接迁移/托管 Git 的完整 Rime 用户配置包，已包含 **雾凇拼音（`rime-ice`）词库与方案 + 9 套液态玻璃三端同源皮肤 + 德语字符键 `librime-lua` 插件**，不包含 `build/`、`*.userdb/`、`user.yaml`、`installation.yaml` 等本机缓存文件。

## 包含内容
- **全局与方案自定义（三端共用）**：
  - `default.custom.yaml`：默认雾凇拼音 `rime_ice`、每页 `10` 个候选词、翻页键仅保留 `-` / `=`
  - `rime_ice.custom.yaml` + `lua/german_keys.lua`：德语字符键插件（快速按两下 `Control` 切换）
- **液态玻璃皮肤（三端各自读取、共存不冲突）**：
  - `squirrel.custom.yaml`：macOS 鼠须管 9 套（18 组浅/深自动切换）液态玻璃皮肤，默认 `default`（极净无高亮：无高亮块、编号与文字完全统一，`10/8`）
  - `fcitx5_macos/` + `mac_osd/`：macOS Fcitx5 WebPanel 同源 9 套液态玻璃主题（`fcitx5_macos/theme/liquid_glass_*.conf`）、默认 `webpanel.conf`（`macOS 26` 毛玻璃、默认 `liquid_glass_default` 极净无高亮，自动备份原 `webpanel.conf.bak`）、防冲突全局配置 `fcitx5_macos/config`（清空默认 `AltTriggerKeys=Shift_L` 劫持并关闭原生错乱提示）与 `fcitx5_macos/conf/rime.conf`；搭配零依赖原生 macOS 毛玻璃状态胶囊 `mac_osd/RimeStatusOSD.swift`（`./build` 自动打包为可双击启动的 `~/Applications/RimeStatusOSD.app`，仅 Fcitx5-Rime 启用，鼠须管零影响），100% 复刻鼠须管 `中 / en / EN / de / DE` 状态胶囊（未授权时脚本会自动弹出访达选中它，双击完成一次辅助功能授权即可紧贴光标显示）
  - `weasel.custom.yaml` + `win_osd/`：Windows 小狼毫同源 9 套（18 组浅/深自动切换）液态玻璃皮肤，默认 `default`（极净无高亮、隐藏翻页箭头、无脏边阴影、98% 丝绒磨砂背板、`Noto Sans SC` 11/8pt 纤薄字号）；关闭小狼毫原生带 48px 大图标的状态气泡，改由 Windows 轻量纯文字居中胶囊 `win_osd/RimeStatusOSD.cs`（`build.cmd` 部署时自动零依赖编译，仅 Windows 启用，macOS 零改动）渲染 `中 / en / EN / de / DE`
- **雾凇拼音基础文件**：`default.yaml`、`rime_ice.*`、`melt_eng.*`、`radical_pinyin.*`、`custom_phrase.txt`、`symbols*.yaml`、`cn_dicts/`、`en_dicts/`、`opencc/`、`lua/`

## 德语字符键（ÄÖÜß）与状态弹窗规则
- **切换方式**：快速按两下 **`Control`**（左/右均可，间隔 `350ms` 内，已防 `Ctrl+C` 等组合键误触）
  - 非德文态（中文/英文）双击 `Control` → 保留当前原始拼音（同 `Shift`）并切入德文态，按大小写弹出 **`de`** / **`DE`**
  - 德文态下双击 `Control` → 关闭德语四键映射并**保留英文态**，按大小写弹出 **`en`** / **`EN`**
- **状态弹窗统一显示**：
  - 切回中文（`Shift` 或从中文 `Caps Lock` 进大写后再按 `Caps Lock` 退回）→ **`中`**
  - 小写英文 / 大写英文 → **`en`** / **`EN`**
  - 小写德文 / 大写德文（德文态内按 `Caps Lock` 保持德文态切大小写）→ **`de`** / **`DE`**
- **四键映射**：`[`→`ü/Ü`、`'`→`ä/Ä`、`;`→`ö/Ö`、`-`→`ß/ẞ`（`Caps Lock XOR Shift` 反转大小写，`Ctrl`/`Alt`/`Option`/`Cmd`/`Win` 修饰键透传）

## 换设备一键恢复（推荐直接跑脚本）
1. 安装 **macOS 鼠须管（Squirrel 1.0+）**、**macOS Fcitx5（`fcitx5-macos`）**，或 **Windows 小狼毫（Weasel 0.16+）**。
2. 在本目录打开终端执行：
   - **macOS（自动识别双端）**：`./build` 或 `./build macos`（检测到鼠须管同步鼠须管、检测到 Fcitx5 同步 Fcitx5，都有则依次全部同步并输出逐项成功/失败汇总报告）
   - **macOS 仅鼠须管**：`./build squirrel`
   - **macOS 仅 Fcitx5**：`./build fcitx5`（自动检测/安装 `fcitx5-rime` 插件、同步防冲突全局配置与 `rime.conf`、同步 9 套液态玻璃主题并切为默认 `liquid_glass_default`、保留原 `pinyin` 并将 `rime` 设为默认输入法、编译打包可双击启动的 `~/Applications/RimeStatusOSD.app` 状态胶囊、同步雾凇与德文插件到独立目录 `~/.local/share/fcitx5/rime/`、自动触发部署）
   - **Windows（PowerShell / CMD）**：`.\build window` 或 `.\build windows`（或直接 `.\build`）
   - **Windows（Git Bash）**：`./build window`
   - 加 `--dry-run` 可先预览检测结果与待同步项而不写入磁盘。
   - 若首次下载 `fcitx5-rime` 插件访问 GitHub 较慢，可加环境变量：`GITHUB_PROXY=https://ghfast.top/ ./build fcitx5`

脚本会自动保留各端本机词频 `*.userdb/` 和 `user.yaml`（且鼠须管 `~/Library/Rime` 与 Fcitx5 `~/.local/share/fcitx5/rime` 独立存放，互不软链接以防 LevelDB 损坏）。
