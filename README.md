# Rime 全套跨平台备份（macOS 鼠须管 + Windows 小狼毫）

本目录是可直接迁移/托管 Git 的完整 Rime 用户配置包，已包含 **雾凇拼音（`rime-ice`）词库与方案 + 9 套液态玻璃双端皮肤 + 德语字符键 `librime-lua` 插件**，不包含 `build/`、`*.userdb/`、`user.yaml`、`installation.yaml` 等本机缓存文件。

## 包含内容
- **全局与方案自定义（双端共用）**：
  - `default.custom.yaml`：默认雾凇拼音 `rime_ice`、每页 `8` 个候选词、翻页键仅保留 `-` / `=`、新增双端统一简繁切换键 `Control + ,`
  - `rime_ice.custom.yaml` + `lua/german_keys.lua`：德语字符键插件（快速按两下 `Control` 切换）+ `Control + ,` 跨应用全局简繁切换与延迟提示协作 + **万象中文 N-gram 语法模型**（`wanxiang-lts-zh-hans.gram`，显著提升长句组句与同音消歧；约 `366 MB`，已写入 `.gitignore` 不进 Git，执行 `./build` / `.\build` 时自动检测缓存或断点续传下载并硬链接同步，无网可加 `--skip-gram` 跳过）
- **液态玻璃皮肤（双端各自读取、共存不冲突）**：
  - `squirrel.custom.yaml`：macOS 鼠须管 9 套（18 组浅/深自动切换）液态玻璃皮肤，默认 `default`（极净无高亮：无高亮块、编号与文字完全统一，`10/8`）
  - `weasel.custom.yaml` + `win_osd/`：Windows 小狼毫同源 9 套（18 组浅/深自动切换）液态玻璃皮肤，默认 `default`（极净无高亮、隐藏翻页箭头、无脏边阴影、98% 丝绒磨砂背板、`Noto Sans SC` 11/8pt 纤薄字号）；关闭小狼毫原生带 48px 大图标的状态气泡，改由 Windows 轻量纯文字居中胶囊 `win_osd/RimeStatusOSD.cs`（`build.cmd` 部署时自动零依赖编译，仅 Windows 启用，macOS 零改动）渲染 `简 / 繁 / en / EN / de / DE`
- **雾凇拼音基础与扩展词库**：`default.yaml`、`rime_ice.*`、`melt_eng.*`、`radical_pinyin.*`、`custom_phrase.txt`、`symbols*.yaml`、`cn_dicts/`（在雾凇基础之上新增 3 字及以上去重精校的 **萌娘百科 `moegirl`**、**现代 IT/编程/AI 术语 `it_tech`**）、`en_dicts/`（新增现代 AI/编程专名 **`en_it`**）、`opencc/`、`lua/`

## 德语字符键（ÄÖÜß）与状态弹窗规则
- **切换方式**：快速按两下 **`Control`**（左/右均可，间隔 `350ms` 内，已防 `Ctrl+C` 等组合键误触）
  - 非德文态（中文/英文）双击 `Control` → 保留当前原始拼音（同 `Shift`）并切入德文态，按大小写弹出 **`de`** / **`DE`**
  - 德文态下双击 `Control` → 关闭德语四键映射并**保留英文态**，按大小写弹出 **`en`** / **`EN`**
- **状态弹窗统一显示**：
  - 切回中文（`Shift` 或从中文 `Caps Lock` 进大写后再按 `Caps Lock` 退回）→ 直接显示当前 **`简`** 或 **`繁`**（不再显示 `中`）
  - 简繁切换（`Control + ,`，OpenCC `s2t.json` 标准繁体，跨应用全局保持）：
    - 中文态按下 → 立即切换简↔繁并弹出 **`繁`** / **`简`**（组词中实时刷新候选词）
    - 英文（`en`/`EN`）或德文（`de`/`DE`）态按下 → 后台静默切换简↔繁（**不弹窗**，保持当前语言态），待切回中文态时自然显示 **`繁`** / **`简`**
  - 小写英文 / 大写英文 → **`en`** / **`EN`**
  - 小写德文 / 大写德文（德文态内按 `Caps Lock` 保持德文态切大小写）→ **`de`** / **`DE`**
- **四键映射**：`[`→`ü/Ü`、`'`→`ä/Ä`、`;`→`ö/Ö`、`-`→`ß/ẞ`（`Caps Lock XOR Shift` 反转大小写，`Ctrl`/`Alt`/`Option`/`Cmd`/`Win` 修饰键透传）

## 换设备一键恢复（推荐直接跑脚本）
1. 安装 **macOS 鼠须管（Squirrel 1.0+）** 或 **Windows 小狼毫（Weasel 0.16+）**。
2. 在本目录打开终端执行：
   - **macOS**：`./build macos`（或直接 `./build`）
   - **Windows（PowerShell / CMD）**：`.\build window` 或 `.\build windows`（或直接 `.\build`）
   - **Windows（Git Bash）**：`./build window`
   - 加 `--dry-run` 可先预览将同步的文件而不写入磁盘；加 `--skip-gram` 可跳过 N-gram 语法模型下载/同步。
   - 首次拉取 `wanxiang-lts-zh-hans.gram` 默认优先走 **CNB 国内官方镜像**（`cnb.cool`），失败自动回退 GitHub 官方源；若回退 GitHub 时需加速可加镜像前缀：macOS 执行 `GITHUB_PROXY=https://ghfast.top/ ./build`，Windows CMD 执行 `set GITHUB_PROXY=https://ghfast.top/ && .\build`。

脚本会自动检测本机是否已安装鼠须管 / 小狼毫、同步对应平台皮肤与全部雾凇词库/德语插件（**保留本机词频 `*.userdb/` 和 `user.yaml`**），并自动触发重新部署。
