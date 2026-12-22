# rime-pinyin-german

面向中文用户的 **中英拼音 + 德语优化** Rime 跨平台配置包（**macOS 鼠须管 Squirrel** / **Windows 小狼毫 Weasel**）：保留 QWERTY 键位习惯，`Control` 组合键直出 `ä / ö / ü / ß`（也可选双击 `Control` 弹窗或德文态），内置双击装机与同步助手。

> **快速跳转**：[核心设计](#核心设计) · [快速使用](#快速使用) · [打字操作](#打字操作) · [双端区别](#双端区别) · [自定义修改](#自定义修改) · [本地皮肤工作台](#本地皮肤工作台) · [分支与目录](#分支与目录)

> [!NOTE]
> **个人偏好提示**：快捷键（仅左 `Shift` 切中英、`Control+,` 切简繁、`-`/`=` 翻页）、每页 9 候选、扩展词库、精简状态弹窗与液态玻璃皮肤均为作者个人习惯，可按「[自定义修改](#自定义修改)」调整。

---

## 核心设计

所有配置位于 `config/`，双端共用同一套词库、模型与交互逻辑：

| 模块 | 设计方案 | 说明 |
| :--- | :--- | :--- |
| **方案与词库** | 雾凇全拼 `rime_ice` + 英文混输 `melt_eng` | 保留基础字表与词库（`8105`/`base`/`ext`/`tencent`/`others` + `en_ext`/`en`）；在**低优先级层**挂载 3 字以上去重词库：IT/AI 专业术语（`it_tech`、`en_it`）与萌娘百科（`moegirl`），不干扰高频日常词；内置 Emoji / 拆字 / 计算器等插件。 |
| **语法模型** | 万象中文 N-gram（`wanxiang-lts-zh-hans.gram`） | 在 `rime_ice.custom.yaml` 启用上下文联想与搭配（`2–5` 字），提升整句准确率；约 366 MB，由同步助手优先走 CNB 镜像下载或同盘硬链接复用，缺失时自动安全回退。 |
| **快捷键** | 少误触 + 跨应用一致 | 仅**左 `Shift`** 切中英（右 `Shift` 禁用）；**`Control+,`**（兼 `Control+Shift+4`）切简繁并全局同步，大/小写锁开启均生效；**`-`/`=`** 翻页（不占 `,`/`.` 与 `[`/`]`）；每页 **9** 候选。详见 [打字操作](#打字操作)。 |
| **德语与弹窗** | `lua/german_keys.lua` | 支持四种模式：默认 **`shortcut`** 组合键直出（`Control + ' / ; / [ / -` 输出 `ä / ö / ü / ß`，加 `Shift` 输出 `Ä / Ö / Ü / ẞ`）、可选 **`popup`** 双击 `Control` 弹出单页 8 项德语候选窗（`1–8` 选字）、可选 **`toggle`** 旧版双击切德文态四键映射、可选 **`off`** 关闭德文；状态弹窗统一精简为 **`简` / `繁` / `en` / `EN`**（`toggle` 模式另含 **`de` / `DE`**）。 |
| **默认皮肤** | 复刻 macOS 26 液态玻璃 | 双端共有 **9 套浅深配对皮肤**，鼠须管另有 **5 套毛玻璃预设**。鼠须管默认使用细描边玻璃，小狼毫默认使用极净无高亮。 |

---

## 快速使用

1. **获取仓库**：GitHub 点击 `Code → Download ZIP` 解压，或 `git clone` 到本地。
2. **双击启动助手**：
   - **macOS**：双击 `START-MAC.command`（首次拦截请**右键 → 打开**；提示无权限则终端输入 `chmod +x ` 后拖入文件回车）。
   - **Windows**：双击 `START-WINDOWS.cmd`（隐藏扩展名时显示为 `START-WINDOWS`）。
3. **按菜单选择**：未装本体先选 **`1`**，装好后选 **`2`** 一键同步生效。

| 选项 | 会做什么 | 系统影响 |
| :--- | :--- | :--- |
| **`[1]` 下载安装包** | 自动识别系统，经国内镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`，失败回退 GitHub）下载官方安装包到主目录并校验文件头，结束后询问是否打开。 | 仅下载，不静默安装、不改配置。 |
| **`[2]` 同步配置** | 同步 `config/` 到系统 Rime 目录；下载/复用万象长句模型并自动部署；**Windows** 额外编译并启动 `RimeStatusOSD.exe`（开机自启）。 | 保留原有个人词频（`*.userdb` / `sync/`）。 |
| **`[3]` 更新中文词库** | 联网下载独立中文词库并部署。需要 Node.js 20 或更新版本。 | 仅更新中文扩展词库。遇到下载失败保留现有版本，部署失败尝试回退。 |
| **`[0]` 退出** | 关闭助手窗口。 | 无改动。 |

---

## 打字操作

| 操作 | 状态 | 行为 |
| :--- | :--- | :--- |
| **轻按左 `Shift`**（右 `Shift` 禁用） | 中文态 | 未上屏拼音直接上屏 → 切英文态（弹 `en`/`EN`） |
| **轻按左 `Shift`** | 英文 / 德文态 | 切回中文态并关闭德语映射 → 弹 `简` / `繁`；若在大写 `EN` 态下切回，中文态按逻辑小写处理（拼音与 `Control+键` 均小写，再按 `Caps Lock` 可静默灭灯） |
| **按 `Caps Lock`** | 中文态 | 清空未上屏拼音 → 大写英文（弹 `EN`）；再按退回中文 |
| **按 `Caps Lock`** | 英文 / 德文态 | 保持语言，切 `en`↔`EN` 或 `de`↔`DE`（不退回中文） |
| **`Control + ' / ; / [ / -`**（加 `Shift` 大写） | 默认直出模式（`mode: shortcut`） | 任意中/英/大写态直出 **`ä / ö / ü / ß`**，加 `Shift` 输出 **`Ä / Ö / Ü / ẞ`**（如 `Control+-` → `ß`、`Control+Shift+-` → `ẞ`）；中文打拼音中触发先保留原拼音拼接上屏（如 `gro` + `Control+-` → `groß`）；大写英文态 `EN` 遵循 `Shift XOR CapsLock`，中文态始终按小写；默认模式下禁用双击 `Control` 弹窗 |
| **双击 `Control`**（左右均可，`≤350ms`） | 可选模式（`popup` / `toggle` / `off`） | 在 `rime_ice.custom.yaml` 将 `german_keys/mode` 改为 `popup` 可切回双击弹出 8 项德语窗（`1 ä 2 ö 3 ü 4 ß 5 Ä 6 Ö 7 Ü 8 ẞ`）；改为 `toggle` 可启用旧版双击进/出德文态（弹 `de`/`DE` + 四键映射）；改为 `off` 可彻底关闭德文功能 |
| **`Control+,`**（或 `Control+Shift+4`） | 任意状态 | 中文态即时切简↔繁并弹窗；英/德文态静默切换；**跨应用全局同步** |
| **`Control+Shift+3`** | 任意状态 | 切换中 / 英文标点 |
| **翻页 / 选词 / 移动** | 候选展开时 | `-`/`=` 翻页、`1–9` 选词、`空格`上屏、`回车`留拼音、`Tab`/`Alt(Option)+←/→` 移音节 |
| **快捷输入**（雾凇内置） | 中文态 | `rq` 日期、`sj` 时间、`xq` 星期、`uU`+部件拆字、`R`+数字大写金额、`cC`+算式、`v`+字母符号 |

### 中文词库与拼写容错

首次选 `[2]` 会部署自带中文扩展词库，覆盖近期热词、人名、作品名和中文 IT / AI 术语。以后选 `[3]`（命令行 `scripts/build words` 或 `scripts\build.cmd words`）可独立下载新版本。下载后的词库支持离线输入，后续全量同步会保留它。普通同步和输入无需 Node.js。

`womne`、`cehngxu`、`xanzai` 等误输包含对应的「我们」「程序」「现在」候选。双向 `zh/z` 模糊音默认开启，例如输入 `zaoshang` 时也能选到「找上」。要关闭，在项目的 `config/rime_ice.custom.yaml` 注释 `speller/algebra/+` 及其下两条 `fuzz` 规则，再用 `[2]` 部署。

首版词表及版本清单位于 [config/word-pack](config/word-pack)。`[3]` 默认从本仓库 `squirrel-weasel` 分支下载这两个文件。维护镜像时，可用环境变量 `RIME_WORD_PACK_MANIFEST` 指定 HTTPS 清单地址，并将同名词库文件放在清单旁。

---

## 双端区别

双端共用词库、模型、9 套基础皮肤和打字快捷键。

| 对比项 | macOS 端 | Windows 端 |
| :--- | :--- | :--- |
| 本体 / 入口 | 鼠须管 Squirrel（`.pkg`）/ `START-MAC.command` | 小狼毫 Weasel（`.exe`）/ `START-WINDOWS.cmd` |
| 配置目录 | `~/Library/Rime/`（`squirrel.custom.yaml`） | `%APPDATA%\Rime\`（`weasel.custom.yaml`） |
| 首次启用 | 需在「系统设置 → 键盘 → 输入法」添加鼠须管（偶发重登）；手动部署 `` Control+Option+` `` | 自动注册并静默部署；也可右键托盘图标部署 |
| 状态弹窗 | **原生气泡**，无后台进程 | 禁用原生大图标气泡，改由 **`RimeStatusOSD.exe`** 渲染 |
| 液态玻璃 | 原生毛玻璃（候选字号 14.5 pt，编号字号 12 pt） | 98% 磨砂 + 1px 描边 + grayscale 抗锯齿（`Noto Sans SC` 11/8pt） |

> **关于 `RimeStatusOSD.exe`（仅 Windows）**：由 `config/win_osd/RimeStatusOSD.cs` 本地编译，纯离线运行、仅占数 MB 内存，用于光标旁显示 `简/繁/en/de`。结束进程或移除自启**不影响打字与快捷键**，重跑选项 **`2`** 即可恢复。

---

## 自定义修改

> 直接编辑 `config/` 对应文件，重新运行 `START-*` 选 **`[2]`** 同步部署即生效。

| 想改什么 | 修改文件 | 位置 / 说明 |
| :--- | :--- | :--- |
| 皮肤 / 字体字号 / 横竖排 | `config/squirrel.custom.yaml`<br>`config/weasel.custom.yaml` | `style/+` 下 `color_scheme` / `color_scheme_dark` 及布局项 |
| 候选数 / 翻页 / 简繁等快捷键 / 双拼 | `config/default.custom.yaml` | `menu/page_size`、`key_binder/bindings`（如 `Control+comma`）、`schema_list` |
| 右 `Shift` / `Caps Lock` 行为 | `config/default.yaml`（或补丁写入 `default.custom.yaml`） | `ascii_composer/switch_key` |
| 德语模式（直出/弹窗/旧版/关闭）、占位符、双击间隔、关闭长句模型 | `config/rime_ice.custom.yaml` | `german_keys/mode`（`shortcut` 默认 / `popup` 弹窗 / `toggle` 旧版四键 / `off` 关闭德文）、`popup_preedit`（仅 `popup` 生效，默认 `"·"`，可选 `"de"` / `"candidate"`）、`double_tap_interval_ms`（仅 `popup`/`toggle` 生效，默认 `350`）或删除 `grammar` 段（`popup` 模式需单页显示时，`menu/page_size` 至少为 8） |
| 德语 4 个映射键位 | `config/lua/german_keys.lua` | 文件顶部 `KEY_MAP` |
| 增删词库 / 固定短语 | `config/rime_ice.dict.yaml` / `melt_eng.dict.yaml` / `custom_phrase.txt` | 注释不需要的 `import_tables` 项或增补短语 |
| 恢复 Windows 原生气泡 | `config/weasel.custom.yaml` | `show_notifications: false` 改为 `true` 并移除 OSD 自启 |

**切换双端共有的 9 套液态玻璃皮肤**（可选 `default` / `crystal` / `clear` / `prism` / `obsidian` / `amethyst` / `mint` / `amber` / `sakura`）：

```yaml
color_scheme: liquid_glass_crystal_light
color_scheme_dark: liquid_glass_crystal_dark
```

鼠须管还可以选择 `thin_mist`（薄雾）、`clear_glass`（清透）、`rounded_glass`（圆润毛玻璃）、`rimmed_glass`（细描边玻璃）和 `near_clear`（近透明）。细描边玻璃的浅色和深色都使用 0% 底色不透明度、5 pt 圆角、0.5 pt 纵向边距、2 pt 横向边距和 14.5 pt 候选字号。

**参考**：[Rime 定制指南](https://github.com/rime/home/wiki/CustomizationGuide) · [雾凇拼音](https://github.com/iDvel/rime-ice) · [万象模型](https://github.com/amzxyz/rime_wanxiang) · [鼠须管](https://github.com/rime/squirrel) · [小狼毫](https://github.com/rime/weasel)

---

## 本地皮肤工作台

安装 Node.js 20 或更新版本。在项目根目录首次运行 `npm --prefix theme-editor ci` 安装依赖，再运行 `npm --prefix theme-editor run theme` 启动服务。双击 [rime-theme-workbench.html](rime-theme-workbench.html)，点「打开工作台」。如果用了自定义端口，直接打开终端显示的地址。macOS 和 Windows 使用相同命令，停止服务时在终端按 `Ctrl+C`。

- **管理皮肤。** 选择鼠须管或小狼毫。工作台优先读取本机配置，也可以导入其他 YAML。可搜索、从空白新建、复制、编辑、删除和导出。预览同时显示浅色和深色，小狼毫的字体与布局设置由该平台的皮肤共用。
- **保存草稿。** 草稿和部署备份保存在 `theme-editor/.workspace/`，重启工作台可继续编辑。首次启动会迁移根目录 `.rime-theme-workspace/` 中的旧数据。
- **部署到本机。** 选择浅深主题后点「部署到本机」。工作台备份并更新本机的皮肤配置，调用对应输入法重载，再核对生成的配置。出错时会尝试还原原文件。macOS 和 Windows 分别部署当前系统上的输入法。
- **同步到项目。** 勾选要写回 `config/squirrel.custom.yaml` 或 `config/weasel.custom.yaml` 的皮肤新增、修改和删除。也可单独同步启用的浅色或深色主题。项目里的主题是以后运行全量部署脚本时采用的版本。

开发验证可在项目根目录运行 `npm --prefix theme-editor run test:themes`。

---

## 分支与目录

- **`squirrel-weasel`（主分支）**：正式维护的 **macOS 鼠须管 + Windows 小狼毫** 双端完整版。
- **`fcitx5-legacy`（已归档）**：早期含 macOS [fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos) 的版本，因弹窗体验缺陷与权限摩擦停止维护；如需参考可拉取后对照主分支自行对齐。

```text
rime-pinyin-german/
├── START-MAC.command / START-WINDOWS.cmd   # 双端双击入口
├── rime-theme-workbench.html               # 皮肤工作台双击入口
├── theme-editor/                          # 皮肤工作台源码、草稿与备份
├── config/                                 # 共享配置、词库、插件、皮肤与 OSD 源码
├── scripts/                                # 底层脚本（build / build.cmd）
└── README.md                               # 说明文档
```

<details>
<summary>进阶命令行参数与自定义代理（GITHUB_PROXY）</summary>

```bash
# macOS / Git Bash
./START-MAC.command download          # 仅下载安装包到主目录
./scripts/build sync                  # 同步配置并部署（支持 --dry-run / --skip-gram）

# Windows PowerShell / CMD
.\START-WINDOWS download              # 仅下载安装包到主目录
.\scripts\build sync                  # 同步配置并部署（支持 --dry-run / --skip-gram）
```

自定义 GitHub 代理前缀：
- macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
- Windows CMD：`set "GITHUB_PROXY=https://gh-proxy.com/" && .\scripts\build download`

</details>
