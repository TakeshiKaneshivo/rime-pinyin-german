# Rime 输入法跨平台配置包（macOS 鼠须管 + Windows 小狼毫）

本仓库整合了 **macOS 鼠须管（Squirrel）** 与 **Windows 小狼毫（Weasel）** 全套即用配置，包含 **雾凇拼音词库与扩展专业词库 + 9 套液态玻璃双端皮肤 + 万象智能长句模型 + 德语特殊字符键**，并自带一键下载安装包与一键同步工具。

## 新电脑 3 步快速上手

### 第一步：双击打开配置助手
- **macOS**：直接双击主目录里的 **`START-MAC.command`**。
  > 首次双击若提示「无法验证开发者」，**右键该文件 → 打开**即可；若通过网盘下载导致提示「没有访问权限」，打开「终端」输入 `chmod +x `（注意末尾有空格），把 `START-MAC.command` 拖进窗口按回车，之后就能正常双击。
- **Windows**：直接双击主目录里的 **`START-WINDOWS.cmd`**（系统隐藏扩展名时显示为 **`START-WINDOWS`**）。

### 第二步：下载并安装输入法本体（如已安装可跳过）
1. 在菜单中输入 **`1`** 回车，脚本会自动识别当前电脑系统，从国内加速镜像下载最新版官方安装包到**主目录**（下载过程会实时显示下载渠道与地址）：
   - macOS：`Squirrel-x.x.x.pkg`
   - Windows：`weasel-x.x.x.x-installer.exe`
2. 下载完成后可按提示直接打开，或双击主目录里的安装包按向导装好输入法。
   - **macOS 小提示**：若装完后右上角菜单栏未出现「鼠须管」，打开「系统设置 → 键盘 → 输入法」点 `+` 添加「鼠须管」（少数情况需注销重新登录一次）。

### 第三步：一键同步配置并生效
1. 安装好输入法后，再次双击 `START-MAC.command` 或 `START-WINDOWS.cmd`，在菜单中输入 **`2`** 回车。
2. 脚本会自动同步 `config/` 内的全部词库、皮肤、快捷键及智能长句模型，并刷新输入法使其立即生效（**不会清除你原有的个人打字词频**）。

---

## 目录结构

```text
rime/
├── START-MAC.command          # macOS 双击启动入口（自动拉起终端交互菜单）
├── START-WINDOWS.cmd          # Windows 双击启动入口（自动拉起中文交互菜单）
├── README.md                  # 使用说明
├── config/                    # Rime 全套双端配置与词库目录（双端共享 + 各自皮肤）
│   ├── default.custom.yaml    # 默认雾凇拼音、每页 8 候选、翻页键与简繁快捷键
│   ├── rime_ice.custom.yaml   # 德语键插件 + 万象智能长句模型接入
│   ├── squirrel.custom.yaml   # macOS 鼠须管 9 套液态玻璃皮肤（自动跟随浅/深色）
│   ├── weasel.custom.yaml     # Windows 小狼毫同源 9 套液态玻璃皮肤
│   ├── cn_dicts/              # 雾凇基础词库 + 萌娘百科 + 现代 IT/AI 术语
│   ├── en_dicts/              # 英文词库 + 现代编程/AI 专名
│   ├── lua/                   # 德语字符键及增强插件
│   ├── opencc/                # 简繁与 Emoji 转换词典
│   └── win_osd/               # Windows 轻量纯文字状态提示条源码 (RimeStatusOSD.cs)
└── scripts/                   # 底层核心脚本目录（由主目录 START-* 调用）
    ├── build                  # macOS / Git Bash 核心脚本
    └── build.cmd              # Windows 核心脚本
```

> 本地下载的安装包（`Squirrel-*.pkg`、`weasel-*-installer.exe`）与智能长句模型（`config/wanxiang-lts-zh-hans.gram`，约 366 MB）均已写入 `.gitignore`，不会提交进 Git。

---

## Windows 后台小工具 `RimeStatusOSD.exe` 说明

Windows 端执行同步时，脚本会自动使用系统内置组件编译并启动 `RimeStatusOSD.exe`（已设置开机自启）：
- **它是做什么的**：替代小狼毫自带带大图标的旧状态气泡，在你切换中/英/繁/德文时，在光标附近显示干净的纯文字小标签（`简` / `繁` / `en` / `EN` / `de` / `DE`）。
- **资源占用极低**：纯本地离线运行、不联网无广告，内存占用极低（仅约数 MB），几乎不消耗电脑性能。
- **如果关闭它会怎样**：在任务管理器里结束它，或从开机自启中删掉它，**完全不影响正常打字和所有快捷键**，只是切换语言时屏幕上不再弹出状态小标签；如果想恢复，再运行一次脚本选 `2` 即可。

---

## 常用快捷键与德语字符键（ÄÖÜß）

- **切换中 / 英文**：按一下 **`Shift`**（切回中文直接显示当前 **`简`** 或 **`繁`**）
- **切换简 / 繁体**：**`Control + ,`**（OpenCC `s2t.json` 标准繁体，跨应用全局保持；英文/德文态按下后台静默切换不弹窗）
- **德语字符键开关**：快速连按两下 **`Control`**（左/右均可，间隔 `350ms` 内，已防 `Ctrl+C` 等组合键误触）
  - 非德文态双击 `Control` → 进入德文态，弹出 **`de`** / **`DE`**
  - 德文态下双击 `Control` → 关闭德语映射并保持英文态，弹出 **`en`** / **`EN`**
  - 映射键位：`[`→`ü/Ü`、`'`→`ä/Ä`、`;`→`ö/Ö`、`-`→`ß/ẞ`（`Caps Lock XOR Shift` 控制大小写，修饰键透传）

---

## 进阶命令行用法

主目录 `START-*` 入口支持完整参数透传，也可以直接调用 `scripts/` 下的核心脚本：

```bash
# macOS / Git Bash
./START-MAC.command download          # 仅从国内镜像下载最新安装包到主目录
./scripts/build sync                  # 直接同步配置并刷新生效（兼容 ./scripts/build macos）
./scripts/build sync --dry-run        # 仅预览将同步的文件，不写入磁盘
./scripts/build sync --skip-gram      # 跳过约 366 MB 的智能长句模型（无网快速同步）

# Windows PowerShell / CMD
.\START-WINDOWS download              # 仅从国内镜像下载最新小狼毫安装包到主目录
.\scripts\build sync                  # 直接同步配置并部署（兼容 .\scripts\build window）
.\scripts\build sync --dry-run        # 仅预览将同步的文件
.\scripts\build sync --skip-gram      # 跳过智能长句模型
```

### 下载源与代理说明
- **安装包**：默认按顺序尝试国内加速镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`），均失败时自动回退 GitHub 官方源；下载后自动校验文件体积与二进制头（`.pkg` 验 `xar!`，`.exe` 验 `MZ`）。
- **智能长句模型（`wanxiang-lts-zh-hans.gram`）**：优先走 **CNB 国内官方镜像（`cnb.cool`）**，失败后自动回退国内加速镜像与 GitHub 官方源，支持断点续传并默认同卷硬链接节省空间。
- **自定义代理前缀**：如需指定自己的 GitHub 加速前缀，可设置环境变量 `GITHUB_PROXY`：
  - macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
  - Windows CMD：`set GITHUB_PROXY=https://gh-proxy.com/ && .\scripts\build download`
