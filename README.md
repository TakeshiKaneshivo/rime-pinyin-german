# rime-pinyin-german

面向中文用户的 **中英拼音 + 德语优化** Rime 跨平台配置包（支持 **macOS 鼠须管 Squirrel** / **Windows 小狼毫 Weasel**）：保留美式/中文 QWERTY 键位习惯，双击 `Control` 直接输入德语 `ä / ö / ü / ß`，附带双击一键装机与同步助手。

> **快速跳转**：[快速使用](#快速使用) · [助手操作](#助手操作) · [打字操作](#打字操作) · [双端区别](#windows-与-macos-区别) · [内置配置](#内置配置) · [自定义修改](#自定义修改) · [分支说明](#分支说明) · [目录与命令](#目录与命令)

> [!NOTE]
> **个人偏好提示**：快捷键（仅左 `Shift` 切中英、`-`/`=` 翻页）、每页 8 候选、扩展词库、状态弹窗与默认皮肤均按作者个人习惯调校，可按「[自定义修改](#自定义修改)」自由调整。

---

## 快速使用

1. **获取仓库**：在 GitHub 点击 `Code → Download ZIP` 解压，或 `git clone` 到本地。
2. **双击启动助手**：
   - **macOS**：双击 `START-MAC.command`（首次遇拦截请**右键 → 打开**；提示无权限则在终端输入 `chmod +x ` 后拖入该文件回车）。
   - **Windows**：双击 `START-WINDOWS.cmd`（隐藏扩展名时显示为 `START-WINDOWS`）。
3. **按菜单操作**：未装本体先选 **`1`** 下载并安装；装好本体后选 **`2`** 一键同步并生效。

---

## 助手操作

| 选项 | 会做什么 | 系统影响 |
| :--- | :--- | :--- |
| **`[1]` 下载安装包** | 自动识别系统，从国内镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`，失败回退 GitHub）下载最新官方安装包到**主目录**（`.pkg` / `.exe`），显示来源并校验文件头，下载后询问是否打开。 | 仅下载文件，不静默安装、不改配置。 |
| **`[2]` 同步配置** | 复制 `config/` 到系统 Rime 目录；自动下载或复用万象长句模型（优先 CNB 镜像，约 366 MB，同盘硬链接）；自动部署生效；**Windows 端**额外编译并启动轻量状态提示条 `RimeStatusOSD.exe`（开机自启）。 | 完整保留你原有的个人打字词频（`*.userdb` / `sync/`）。 |
| **`[0]` 退出** | 直接关闭助手窗口。 | 无任何改动。 |

---

## 打字操作

全平台状态弹窗已统一精简为 **`简` / `繁` / `en` / `EN` / `de` / `DE`**（不再显示旧版「中」）：

| 操作 | 状态 | 执行行为 |
| :--- | :--- | :--- |
| **轻按左 `Shift`**（右 `Shift` 禁用防误触） | 中文态 | 保留未上屏拼音直接上屏 → 切英文态（弹 `en`/`EN`） |
| **轻按左 `Shift`** | 英文 / 德文态 | 切回中文态并关闭德语映射 → 弹 `简` 或 `繁` |
| **按 `Caps Lock`** | 中文态 | 清空未上屏拼音 → 进大写英文（弹 `EN`）；再按一次退回中文 |
| **按 `Caps Lock`** | 英文 / 德文态 | 保持当前语言，切换 `en`↔`EN` 或 `de`↔`DE`（德文态不退回中文） |
| **双击 `Control`**（左右均可，`≤350ms`） | 非德文态 | 保留未上屏拼音 → 进入德文态（弹 `de`/`DE`）；组合键不误触 |
| **双击 `Control`** | 德文态 | 关闭德语映射并保持英文态（弹 `en`/`EN`） |
| **德语 4 键**（`[` `'` `;` `-`） | 仅德文态 | 输出 **`ü / ä / ö / ß`**；配合 `Shift` 或 `Caps Lock` 输出 **`Ü / Ä / Ö / ẞ`**；修饰组合键原样透传 |
| **`Control + ,`**（或 `Ctrl+Shift+4`） | 任意状态 | 中文态即时切简↔繁并弹窗；英/德文态后台静默切换；**跨应用全局同步** |
| **`Control + Shift + 3`** | 任意状态 | 切换中 / 英文标点 |
| **翻页 / 选词 / 移动** | 候选展开时 | `-`/`=` 翻页（不占 `,`/`.`）、`1–8` 选词、`空格`上屏、`回车`留拼音、`Tab`/`Alt(Option)+←/→` 移音节 |
| **快捷输入**（雾凇内置） | 中文态 | `rq` 日期、`sj` 时间、`xq` 星期、`uU`+部件拆字、`R`+数字大写金额、`cC`+算式计算、`v`+字母符号 |

---

## Windows 与 macOS 区别

词库、长句模型、9 套皮肤配色与所有打字快捷键**双端完全一致**，差异仅来自系统机制：

| 对比项 | macOS 端 | Windows 端 |
| :--- | :--- | :--- |
| 本体与入口 | 鼠须管 Squirrel（`.pkg`）/ `START-MAC.command` | 小狼毫 Weasel（`.exe`）/ `START-WINDOWS.cmd` |
| 配置目录 | `~/Library/Rime/`（`squirrel.custom.yaml`） | `%APPDATA%\Rime\`（`weasel.custom.yaml`） |
| 首次启用 | 装完需在「系统设置 → 键盘 → 输入法」添加鼠须管（偶发需重登）；手动部署 `Ctrl+Option+\`` | 安装后自动注册，脚本自动静默部署；也可右键托盘图标部署 |
| 状态弹窗 | 使用鼠须管**原生气泡**，无后台进程 | 关闭原生大图标气泡，由脚本本地编译并运行轻量提示条 **`RimeStatusOSD.exe`** |
| 液态玻璃渲染 | 原生桌面毛玻璃模糊（`PingFang SC` 16/12pt） | 98% 丝绒磨砂 + 1px 描边 + grayscale 抗锯齿（`Noto Sans SC` 11/8pt 等比） |

> **关于 `RimeStatusOSD.exe`（仅 Windows）**：由本地源码 `config/win_osd/RimeStatusOSD.cs` 编译，纯离线运行、内存仅约数 MB，负责光标旁显示 `简/繁/en/de` 标签。结束进程或取消开机自启**完全不影响打字与快捷键**（只是不弹状态标签），重跑选项 **`2`** 即可恢复。

---

## 内置配置

配置全部位于 `config/` 目录：

- **拼音与词库**：默认启用 **雾凇拼音（全拼简体 `rime_ice`）+ 英文混输（`melt_eng`）**，额外挂载 **IT/AI 专业词库**（`it_tech`、`en_it`）与 **萌娘百科词库**（`moegirl`），内置 Emoji / 拆字 / 计算器等插件。
- **长句模型**：已接入 **万象中文 N-gram 模型**（`wanxiang-lts-zh-hans.gram`），缺文件时自动安全回退。
- **德语插件**：`config/lua/german_keys.lua` 实现双击 `Control` 切换德语键、大小写联动与跨应用简繁同步。
- **默认皮肤（复刻 macOS 26 液态玻璃）**：双端内置同源 **9 套浅/深色自动切换方案**，默认启用极净无高亮风格 `liquid_glass_default_light` / `liquid_glass_default_dark`。

---

## 自定义修改

> 直接编辑本仓库 `config/` 中对应文件，改完后重新运行 `START-*` 选 **`[2]`** 同步部署即生效。

| 想改什么 | 修改文件 | 改哪里 |
| :--- | :--- | :--- |
| 切换皮肤 / 字体字号 / 横竖排 | `config/squirrel.custom.yaml`（macOS）<br>`config/weasel.custom.yaml`（Windows） | `style/+` 下的 `color_scheme` / `color_scheme_dark` 及字体布局项 |
| 候选词数 / 翻页键 / 快捷键 / 双拼 | `config/default.custom.yaml` | `menu/page_size`、`key_binder/bindings`、`schema_list` |
| 右 `Shift` 或 `Caps Lock` 行为 | `config/default.yaml`（或补丁写入 `default.custom.yaml`） | `ascii_composer/switch_key` |
| 德语双击间隔 / 关闭德语或长句模型 | `config/rime_ice.custom.yaml` | `german_keys/double_tap_interval_ms`（默认 `350`）或删除 `grammar` 段 |
| 德语 4 个映射键位 | `config/lua/german_keys.lua` | 文件顶部的 `KEY_MAP` |
| 增删词库 / 固定短语 | `config/rime_ice.dict.yaml` / `melt_eng.dict.yaml` / `custom_phrase.txt` | 注释不需要的 `import_tables` 项或增补短语 |
| 恢复 Windows 原生气泡 | `config/weasel.custom.yaml` | `show_notifications: false` 改为 `true` 并移除 OSD 自启 |

**切换 9 套液态玻璃皮肤示例**（将 `default` 替换为 `crystal` / `clear` / `prism` / `obsidian` / `amethyst` / `mint` / `amber` / `sakura` 之一）：

```yaml
color_scheme: liquid_glass_crystal_light
color_scheme_dark: liquid_glass_crystal_dark
```

**参考文档**：[Rime 官方定制指南](https://github.com/rime/home/wiki/CustomizationGuide) · [雾凇拼音 rime-ice](https://github.com/iDvel/rime-ice) · [万象语法模型](https://github.com/amzxyz/rime_wanxiang) · [鼠须管 Squirrel](https://github.com/rime/squirrel) · [小狼毫 Weasel](https://github.com/rime/weasel)

---

## 分支说明

- **`squirrel-weasel`（默认主分支）**：正式维护的 **macOS 鼠须管 + Windows 小狼毫** 双端完整版。
- **`fcitx5-legacy`（已停止维护）**：早期支持 **macOS Fcitx5 + 鼠须管 + 小狼毫** 的归档分支（需自行安装 [fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos) 后跑 `./build`）。因 Fcitx5 状态弹窗体验缺陷较多、还需额外常驻后台进程与辅助功能权限（Windows 小狼毫虽也需进程但适配完善，macOS 鼠须管原生气泡已够好用），不再继续维护；有兴趣者可拉取后对照主分支或交给 AI Agent 自行对齐。

---

## 目录与命令

```text
rime-pinyin-german/
├── START-MAC.command / START-WINDOWS.cmd   # 双端双击启动入口
├── config/                                 # 双端共享配置、词库、插件、皮肤与 Windows OSD 源码
├── scripts/                                # 底层脚本（build / build.cmd）
└── README.md                               # 说明文档
```

<details>
<summary>展开查看进阶命令行参数与自定义下载代理（GITHUB_PROXY）</summary>

```bash
# macOS / Git Bash
./START-MAC.command download          # 仅下载最新安装包到主目录
./scripts/build sync                  # 直接同步配置并部署（支持 --dry-run / --skip-gram）

# Windows PowerShell / CMD
.\START-WINDOWS download              # 仅下载最新小狼毫安装包到主目录
.\scripts\build sync                  # 直接同步配置并部署（支持 --dry-run / --skip-gram）
```

自定义 GitHub 代理前缀：
- macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
- Windows CMD：`set "GITHUB_PROXY=https://gh-proxy.com/" && .\scripts\build download`

</details>
