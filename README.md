# rime-pinyin-german

> 面向中文用户的 **中英拼音 + 德语优化** Rime 输入法跨平台配置包（支持 **macOS 鼠须管 Squirrel** 与 **Windows 小狼毫 Weasel**）。  
> *Out-of-the-box Chinese/English Rime Pinyin config with effortless German (`ä/ö/ü/ß`) support on macOS & Windows.*

## 这个项目是什么、能做什么？

如果你日常主打**中文拼音 + 英文混输**，同时需要经常输入**德语特殊字符（`ä / ö / ü / ß` 及大写 `Ä / Ö / Ü / ẞ`）**，但又不想为了打几个德语字母去适应德语 QWERTZ 键盘布局、也不想在多个系统输入法之间反复切换——这个项目就是为此准备的：

- **保留美式/中文 QWERTY 习惯**：双击 `Control` 即可进入/退出德语字符模式，用右手顺手键位直接打出 `ä/ö/ü/ß`。
- **双端一套配置**：macOS 与 Windows 共用同一份词库、快捷键和同源视觉皮肤。
- **小白也能一键装机**：内置双击交互助手，自动从国内加速镜像下载官方安装包，并一键同步配置与长句模型。

> [!NOTE]
> **个人偏好提示**：本仓库的快捷键（例如仅左 `Shift` 切中英、`-`/`=` 翻页）、每页 8 候选、扩展词库、纯文字状态提示以及默认皮肤均按作者个人习惯调校，并非所有人的最优解。如需改成双拼、逗号句号翻页或换皮肤，请直接查看文末「[如何自定义修改配置](#如何自定义修改配置)」。

---

## 快速使用（新电脑 3 步上手）

1. **下载本项目**：在 GitHub 点击 `Code → Download ZIP` 解压，或 `git clone` 到本地。
2. **双击打开配置助手**：
   - **macOS**：双击主目录的 **`START-MAC.command`**（首次若提示「无法验证开发者」，**右键该文件 → 打开**；若提示无权限，在终端输入 `chmod +x ` 后把文件拖入回车）。
   - **Windows**：双击主目录的 **`START-WINDOWS.cmd`**（系统隐藏扩展名时显示为 **`START-WINDOWS`**）。
3. **按菜单依次执行**：
   - 未安装输入法本体 → 先选 **`1`** 下载安装包并双击安装；
   - 安装完成后（或已有 Rime） → 再选 **`2`** 同步配置并立即生效。

---

## 助手菜单每一项操作会做什么？

| 选项 | 执行的具体行为 | 对系统的影响 / 说明 |
| :--- | :--- | :--- |
| **`[1]` 下载最新安装包** | 自动识别当前系统，按顺序从国内加速镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`，失败自动回退 GitHub 官方源）下载最新官方安装包到**主目录**（macOS：`Squirrel-*.pkg`；Windows：`weasel-*-installer.exe`）；全程显示下载来源与地址，下载完成后校验文件体积与二进制头（`.pkg` 验 `xar!`，`.exe` 验 `MZ`），并询问是否立即打开安装。 | **只下载文件，不静默安装、不改动任何系统配置。** |
| **`[2]` 同步配置并启用** | ① 将 `config/` 内的配置、词库、Lua 插件与皮肤复制到系统 Rime 用户目录；<br>② 自动检查并下载（优先 CNB 国内镜像）或复用本地缓存的万象长句模型 `wanxiang-lts-zh-hans.gram`（约 366 MB，同盘采用硬链接节省空间）；<br>③ 自动触发输入法重新部署使配置立即生效；<br>④ **仅 Windows**：使用系统自带组件编译并后台启动轻量状态提示条 `RimeStatusOSD.exe`，同时加入当前用户开机自启。 | **不会清除你原有的个人打字词频**（`*.userdb` / `sync/` 会完整保留）。 |
| **`[0]` 退出** | 关闭配置助手窗口。 | 不做任何修改。 |

---

## 主要打字操作与对应行为

本配置将所有语言状态提示统一精简为 **`简` / `繁` / `en` / `EN` / `de` / `DE`**（去掉了旧版「中」气泡），各项主要操作的行为如下：

| 操作 / 按键 | 当前状态 | 执行的具体行为与提示 |
| :--- | :--- | :--- |
| **轻按左 `Shift`**<br>（右 `Shift` 默认不切换，防误触） | 中文态 | 若有未上屏拼音，**先将原始拼音上屏保留**，再切入英文态，弹 `en`（大写锁开启时弹 `EN`）。 |
| **轻按左 `Shift`** | 英文态 / 德文态（含大写 `EN`/`DE`） | 切回中文态并自动关闭德语映射（防止之后误复活德文态），直接弹出当前简繁状态 `简` 或 `繁`。 |
| **按 `Caps Lock`** | 中文态 | 清空未上屏拼音并进入大写英文，弹 `EN`；**再按一次**原生退回中文态，弹 `简` / `繁`。 |
| **按 `Caps Lock`** | 英文态 / 德文态 | 保持当前语言不变，在 `en` ↔ `EN` 或 `de` ↔ `DE` 间切换（德文态按 Caps Lock 不会退回中文）。 |
| **快速连按两下 `Control`**<br>（左/右均可，间隔 `≤350ms`） | 中文态 / 英文态 | 若正在打中文，先把原始拼音上屏保留；随后进入**德文态**并弹 `de` / `DE`。（长按或 `Ctrl+C` 等组合键不会误触） |
| **快速连按两下 `Control`** | 德文态 | 退出德语字符映射并**保持英文态**，弹 `en` / `EN`。 |
| **按 `[` / `'` / `;` / `-`** | 德文态 | 直接输出 **`ü` / `ä` / `ö` / `ß`**；按住 `Shift` 或开启 `Caps Lock` 输出 **`Ü` / `Ä` / `Ö` / `ẞ`**（两者同时生效时反转为小写）；带 `Command` / `Ctrl` / `Alt` 组合键时原样透传。<br>*切回中文态后映射自动失效，不影响 `-` 翻页或正常打字。* |
| **`Control + ,`**<br>（亦支持 `Control + Shift + 4`） | 中文态 | 立即切换简体 ↔ 繁体（OpenCC 标准繁体），弹 `繁` / `简`，并**跨应用全局保持**。 |
| **`Control + ,`** | 英文态 / 德文态 | **后台静默切换**简繁（不弹窗、不打断输入），下次切回中文时直接生效并显示最新状态。 |
| **`Control + Shift + 3`** | 任意状态 | 切换中文全角标点 ↔ 英文半角标点。 |
| **翻页与选词** | 候选窗展开时 | **`-` 上一页、`=` 下一页**（未启用 `,`/`.` 和 `[`/`]` 翻页）；数字 **`1–8`** 选词；**`空格`** 上屏首选项；**`回车`** 上屏原始拼音；`Tab` / `Shift+Tab` 或 `Option(Alt)+←/→` 按音节移动光标。 |
| **常用快捷输入**（雾凇内置） | 中文态 | `rq` 日期、`sj` 时间、`xq` 星期、`uU`+部件拼音拆字反查生僻字、`R`+数字转中文大写金额、`cC`+算式简易计算、`v`+字母输入特殊符号。 |

---

## Windows 与 macOS 端的主要区别

双端的**词库、长句模型、9 套液态玻璃配色方案及上述所有打字/德语快捷键均 100% 一致**；因系统机制不同，主要区别集中在以下 6 项：

| 对比维度 | macOS 端 | Windows 端 |
| :--- | :--- | :--- |
| **输入法本体** | 鼠须管（Squirrel，`.pkg`） | 小狼毫（Weasel，`.exe`） |
| **双击启动入口** | `START-MAC.command`（底层 `scripts/build`） | `START-WINDOWS.cmd`（底层 `scripts/build.cmd`） |
| **系统配置目录** | `~/Library/Rime/`（皮肤：`squirrel.custom.yaml`） | `%APPDATA%\Rime\`（皮肤：`weasel.custom.yaml`） |
| **首次安装与启用** | 装完若右上角菜单栏未出现「鼠须管」，需在「系统设置 → 键盘 → 输入法」点 `+` 添加（少数情况需注销重登）；手动重新部署可用 `Control+Option+\``。 | 安装程序自动注册输入法，同步脚本会自动静默重新部署；也可右键托盘图标选「重新部署」。 |
| **状态提示弹窗** | 直接使用鼠须管**原生气泡**，无需后台进程。 | 关闭小狼毫旧版大图标气泡，改由同步脚本自动编译并启动轻量纯文字提示条 **`RimeStatusOSD.exe`**（详见下方说明）。 |
| **液态玻璃皮肤渲染** | 启用 macOS 原生 `NSVisualEffectView` **真实桌面毛玻璃透视模糊**；字体为 `PingFang SC` / `SF Pro Text`（16pt / 12pt）。 | 小狼毫不支持桌面高斯模糊，背板校准为 **98% 丝绒磨砂质感** + 1px 细描边 + `grayscale` 抗锯齿；字体回退链为 `Noto Sans SC` → `Microsoft YaHei UI`（11pt / 8pt 视觉等比）。 |

### 关于 Windows 后台小工具 `RimeStatusOSD.exe`

- **用途**：在光标附近显示干净的纯文字语言小标签（`简` / `繁` / `en` / `EN` / `de` / `DE`），替代小狼毫自带带大图标的旧提示框。
- **占用与安全**：由本地源码 `config/win_osd/RimeStatusOSD.cs` 现场编译，纯本地离线运行、不联网，内存占用仅约数 MB，默认加入当前用户开机自启。
- **关闭后的影响**：在任务管理器结束进程或移除开机自启**完全不影响正常打字和所有快捷键**，只是切换语言时不再弹出状态小标签；想恢复时重新执行一次助手选项 **`2`** 即可。

---

## 内置了哪些配置？

所有配置均集中在 `config/` 目录下：

1. **输入方案与词库**
   - 默认仅启用 **雾凇拼音（全拼简体 `rime_ice`）** + **英文混输（`melt_eng`）**，每页 8 个候选词。
   - 在雾凇基础词库之上，额外挂载了精校的 **现代 IT / AI 专业词库**（`cn_dicts/it_tech`、`en_dicts/en_it`）与 **萌娘百科词库**（`cn_dicts/moegirl`），并保留 Emoji、拆字反查、日期/计算器等 Lua 增强插件。
2. **智能长句语法模型**
   - 在 `config/rime_ice.custom.yaml` 中挂载了 **万象中文 N-gram 语法模型**（`wanxiang-lts-zh-hans.gram`），提升长句整句准确率（缺少模型文件时会自动安全回退，不影响正常使用）。
3. **德语字符键与状态同步插件**
   - `config/lua/german_keys.lua` 负责双击 `Control` 切换德语字符、大小写联动、跨应用简繁同步及双端状态提示协调。
4. **默认皮肤：复刻 macOS 26「液态玻璃（Liquid Glass）」**
   - 双端内置同源的 **9 套液态玻璃皮肤**（`default` + A–H，每套均含浅色与深色并自动跟随系统浅/深色切换）。
   - **当前默认启用**：`liquid_glass_default_light` / `liquid_glass_default_dark`（极净无高亮风格、单行横排浮动胶囊、行内拼音预编辑）。

---

## 如何自定义修改配置？

> **修改原则**：直接修改本仓库 `config/` 中对应的配置文件，改完后**重新运行 `START-*` 选 `[2]` 同步部署**即可生效（这样你的改动也能随仓库一起备份）。

### 常见修改速查表

| 你想改什么 | 修改哪个文件 | 怎么改（要点） |
| :--- | :--- | :--- |
| **切换皮肤 / 改字体与字号 / 改横竖排** | macOS：`config/squirrel.custom.yaml`<br>Windows：`config/weasel.custom.yaml` | 改 `style/+` 里的 `color_scheme` 与 `color_scheme_dark`（见下方示例）；字体、字号与布局也在同一节下。 |
| **改候选词数 / 翻页键 / 快捷键 / 启用双拼** | `config/default.custom.yaml` | 改 `menu/page_size`、`key_binder/bindings`，或在 `schema_list` 中改用雾凇双拼方案。 |
| **开启右 `Shift` 切中英 / 改 `Shift` 行为** | `config/default.yaml`（或在 `default.custom.yaml` 写 `patch`） | 调整 `ascii_composer/switch_key` 下的 `Shift_L` / `Shift_R` / `Caps_Lock`。 |
| **调整德语双击手感 / 关闭德语插件或长句模型** | `config/rime_ice.custom.yaml` | 调 `german_keys/double_tap_interval_ms`（默认 `350`，可调 `300~450`）；不需长句模型可删掉末尾 `grammar` 段。 |
| **修改德语 4 个映射键位（`[` `'` `;` `-`）** | `config/lua/german_keys.lua` | 修改文件前部的 `KEY_MAP` 键值表。 |
| **增删词库 / 加个人固定短语** | `config/rime_ice.dict.yaml`<br>`config/melt_eng.dict.yaml`<br>`config/custom_phrase.txt` | 在 `import_tables` 中注释不需要的词库（如 `moegirl`、`it_tech`），或在 `custom_phrase.txt` 添加自定义短语。 |
| **恢复 Windows 原生气泡（不用 OSD）** | `config/weasel.custom.yaml` | 将 `show_notifications: false` 改为 `true`，并在启动项中移除 `RimeStatusOSD.exe`。 |

### 示例：切换内置的 9 套液态玻璃皮肤

打开 `config/squirrel.custom.yaml`（macOS）或 `config/weasel.custom.yaml`（Windows），将 `color_scheme` 和 `color_scheme_dark` 中的 `default` 替换为任意一套名称后重新同步即可：

```yaml
# 可选名称：
#   default（默认·极净无高亮） | crystal（冰晶原色） | clear（极光冰透）
#   prism（霓虹棱镜）         | obsidian（黑曜液镜）| amethyst（暮光紫晶）
#   mint（晨雾翡翠）          | amber（琥珀流金）   | sakura（樱绯琉璃）
color_scheme: liquid_glass_crystal_light
color_scheme_dark: liquid_glass_crystal_dark
```

### 官方与上游参考文档

如果需要更深度的定制（例如改用小鹤/自然码双拼、配置模糊音、自定义高级配色与候选窗样式），请直接参考对应上游文档：

- **Rime 官方定制指南**（`patch` 补丁语法、快捷键、`ascii_composer` 等基础规则）：<https://github.com/rime/home/wiki/CustomizationGuide>
- **雾凇拼音（`rime-ice`）文档**（双拼方案启用、词库开关、内置 Lua 插件用法）：<https://github.com/iDvel/rime-ice>
- **万象语法模型（`rime-wanxiang`）文档**（N-gram 语法模型与参数说明）：<https://github.com/amzxyz/rime_wanxiang>
- **双端前端皮肤文档**：
  - macOS 鼠须管（Squirrel）：<https://github.com/rime/squirrel>
  - Windows 小狼毫（Weasel）：<https://github.com/rime/weasel>

---

## 分支说明

- **`squirrel-weasel`（默认主分支，推荐）**：正式维护的 **macOS 鼠须管（Squirrel）+ Windows 小狼毫（Weasel）** 双端完整版，包含一键下载安装包、双击启动入口与全部最新配置。
- **`fcitx5-legacy`（已停止维护）**：早期探索支持 **macOS Fcitx5 + 鼠须管 + 小狼毫** 的历史分支（内置同源 9 套液态玻璃主题与基础配置，需先自行安装 [fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos) 等输入法本体后在终端运行 `./build`）。由于 Fcitx5 的状态提示弹窗不够智能、缺陷较多，还必须额外常驻独立后台进程并依赖辅助功能权限（虽然 Windows 小狼毫同样需要状态提示进程，但 Windows 端系统适配得非常顺滑稳定，而 macOS 鼠须管原生气泡已足够好用），作者不再继续维护该分支；有兴趣的朋友可自行切出 `fcitx5-legacy`，参考 `squirrel-weasel` 主分支（或交给 AI Agent）自行对齐最新目录与配置。

---

## 目录结构与进阶命令行

```text
rime-pinyin-german/
├── START-MAC.command          # macOS 双击启动入口
├── START-WINDOWS.cmd          # Windows 双击启动入口
├── README.md                  # 本说明文档
├── config/                    # 双端共享配置、词库、Lua 插件、皮肤与 Windows OSD 源码
└── scripts/                   # 底层核心脚本（build / build.cmd）
```

> 下载的安装包（`Squirrel-*.pkg`、`weasel-*.exe`）与长句模型（`config/wanxiang-lts-zh-hans.gram`）已写入 `.gitignore`，不会提交到 Git。

<details>
<summary>展开查看进阶命令行参数与自定义下载代理</summary>

```bash
# macOS / Git Bash
./START-MAC.command download          # 仅下载最新安装包到主目录
./scripts/build sync                  # 直接同步配置并部署（兼容 macos）
./scripts/build sync --dry-run        # 仅预览将同步的文件，不写入磁盘
./scripts/build sync --skip-gram      # 跳过约 366 MB 的长句模型（无网快速同步）

# Windows PowerShell / CMD
.\START-WINDOWS download              # 仅下载最新小狼毫安装包到主目录
.\scripts\build sync                  # 直接同步配置并部署（兼容 window）
.\scripts\build sync --dry-run        # 仅预览将同步的文件
.\scripts\build sync --skip-gram      # 跳过长句模型
```

如需自定义 GitHub 加速前缀，可设置环境变量 `GITHUB_PROXY`：
- macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
- Windows CMD：`set "GITHUB_PROXY=https://gh-proxy.com/" && .\scripts\build download`

</details>
