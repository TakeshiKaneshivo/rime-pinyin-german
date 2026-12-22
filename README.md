# rime-pinyin-german

面向中文用户的 **中英拼音 + 德语优化** Rime 跨平台配置包，支持 **macOS 鼠须管 Squirrel** 和 **Windows 小狼毫 Weasel**。内置[本地皮肤工作台](#本地皮肤工作台)，可编辑皮肤、实时预览浅色和深色候选窗，并将修改部署到本机或同步回项目。

保留美式 QWERTY 布局，默认用 `Control+'`、`Control+;`、`Control+[`、`Control+-` 分别输入 `ä`、`ö`、`ü`、`ß`。这四组快捷键沿用[德语 QWERTZ 键盘](https://www.goethe.de/resources/files/pdf352/german-keyboard-v1.pdf#page=1)上对应字母的物理位置，熟悉德语键盘时可以沿用原来的指法。也可设置双击 `Control` 打开德语候选窗或切换德文态。双击配置助手即可下载安装包和同步配置。

> **快速跳转**：[核心设计](#核心设计) · [快速使用](#快速使用) · [本地皮肤工作台](#本地皮肤工作台) · [打字操作](#打字操作) · [双端区别](#双端区别) · [自定义修改](#自定义修改) · [分支与目录](#分支与目录)

> [!NOTE]
> **个人偏好提示**：快捷键（仅左 `Shift` 切中英、`Control+,` 切简繁、`-`/`=` 翻页）、每页 9 候选、扩展词库、精简状态弹窗与液态玻璃皮肤均为作者个人习惯，可按「[自定义修改](#自定义修改)」调整。

---

## 核心设计

所有配置位于 `config/`，双端共用同一套词库、模型与交互逻辑：

| 模块 | 设计方案 | 说明 |
| :--- | :--- | :--- |
| **方案与词库** | 雾凇全拼 `rime_ice` + 英文混输 `melt_eng` | 保留基础字表与词库（`8105`/`base`/`ext`/`tencent`/`others` + `en_ext`/`en`）。中文 IT/AI（`it_tech`）与萌娘百科（`moegirl`）扩展收录去重后的 3 字及以上词条，排在基础词库之后。英文混输另挂载 `en_it`。内置 Emoji、拆字和计算器等功能。 |
| **语法模型** | 万象中文 N-gram（`wanxiang-lts-zh-hans.gram`） | 在 `rime_ice.custom.yaml` 启用上下文联想与搭配（`2–5` 字），提升整句准确率；约 366 MB，由同步助手优先走 CNB 镜像下载或同盘硬链接复用，缺失时自动安全回退。 |
| **快捷键** | 少误触 + 跨应用一致 | 轻按左 `Shift` 切中英，`Control+,`（兼 `Control+Shift+4`）切简繁并跨应用同步，`-`/`=` 翻页，每页 **9** 候选。详见 [打字操作](#打字操作)。 |
| **德语与弹窗** | `lua/german_keys.lua` | 默认 **`shortcut`** 用 `Control` 组合键直出德语字符。可选 **`popup`** 双击 `Control` 打开 8 项德语候选窗，**`toggle`** 双击切换德文态并启用四键映射，**`off`** 关闭德语输入。状态弹窗显示 `简` / `繁` / `en` / `EN`，`toggle` 模式另有 `de` / `DE`。 |
| **默认皮肤** | 复刻 macOS 26 液态玻璃 | 双端共有 **9 套浅深配对皮肤**，鼠须管另有 **5 套毛玻璃预设**。鼠须管默认使用细描边玻璃，小狼毫默认使用极净无高亮。 |

---

## 快速使用

1. 在 GitHub 点击 `Code → Download ZIP` 并解压，或将仓库克隆到本地。
2. 打开配置助手。
   - **macOS**：首次使用时，在仓库根目录运行 `chmod +x START-MAC.command`，再双击该文件。也可以在终端运行 `bash START-MAC.command`。
   - **Windows**：双击 `START-WINDOWS.cmd`（隐藏扩展名时显示为 `START-WINDOWS`）。
3. 未安装鼠须管或小狼毫时，先选 **`[1]`** 下载安装包，打开安装包完成安装。装好后选 **`[2]`** 同步部署配置。

| 选项 | 会做什么 | 系统影响 |
| :--- | :--- | :--- |
| **`[1]` 下载安装包** | 经国内镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`，失败后回退到 GitHub）下载官方安装包到仓库根目录，并校验文件头。交互菜单会询问是否打开安装包。 | 安装由用户在安装向导中完成。 |
| **`[2]` 同步配置** | 将 `config/` 中对应平台的文件同步到 Rime 用户目录，部署随包词库并下载或复用万象长句模型。Windows 在能生成或已有 `RimeStatusOSD.exe` 时启动它并尝试设置开机自启。 | 保留个人词频（`*.userdb` / `sync/`）和已安装的独立中文词库。 |
| **`[3]` 更新中文词库** | 从已发布的在线源下载并部署独立中文词库。先成功执行 `[2]`，并安装 Node.js 20 或更新版本。详见[中文词库与拼写容错](#中文词库与拼写容错)。 | 下载失败时保留现有词库，部署失败时尝试回退。 |
| **`[0]` 退出** | 关闭助手窗口。 | 无改动。 |

---

## 本地皮肤工作台

可调整候选窗的颜色、字号和间距，边编辑边对照浅色和深色预览。满意后可部署到本机，或将选中的修改写回项目配置。

安装 Node.js 20 或更新版本。在项目根目录首次运行 `npm --prefix theme-editor ci` 安装依赖，再运行 `npm --prefix theme-editor run theme` 启动服务。双击 [rime-theme-workbench.html](rime-theme-workbench.html)，点「打开工作台」。如果通过 `RIME_THEME_PORT` 修改了默认端口 `4718`，直接打开终端显示的地址。macOS 和 Windows 使用相同命令，停止服务时在终端按 `Ctrl+C`。

- **管理皮肤。** 选择鼠须管或小狼毫。工作台优先恢复已保存的草稿，其次读取对应的本机配置，最后使用项目配置。可导入 YAML、搜索、新建、复制、编辑、删除和导出皮肤。预览同时显示浅色和深色，小狼毫的字体与布局设置由该平台的皮肤共用。
- **保存草稿。** 草稿和部署备份保存在 `theme-editor/.workspace/`，重启工作台可继续编辑。首次启动会迁移根目录 `.rime-theme-workspace/` 中的旧数据。
- **部署到本机。** 选择浅深主题后点「部署到本机」。工作台备份并更新本机的皮肤配置，调用对应输入法重载，再核对生成的配置。出错时会尝试还原原文件。macOS 和 Windows 分别部署当前系统上的输入法。
- **同步到项目。** 勾选要写回 `config/squirrel.custom.yaml` 或 `config/weasel.custom.yaml` 的皮肤增删改、启用的浅深主题或小狼毫共用布局。项目里的设置是以后运行全量部署脚本时采用的版本。

开发验证可在项目根目录运行 `npm --prefix theme-editor run test:themes`。

---

## 打字操作

| 操作 | 状态 | 行为 |
| :--- | :--- | :--- |
| **轻按左 `Shift`**（右 `Shift` 禁用） | 中文态 | 未上屏拼音直接上屏 → 切英文态（弹 `en`/`EN`） |
| **轻按左 `Shift`** | 英文 / 德文态 | 切回中文态并关闭德语映射，弹 `简` / `繁`。如果 `Caps Lock` 灯仍亮，仍可照常输入拼音，再按 `Caps Lock` 可静默灭灯。 |
| **按 `Caps Lock`** | 中文态 | 清空未上屏拼音 → 大写英文（弹 `EN`）；再按退回中文 |
| **按 `Caps Lock`** | 英文 / 德文态 | 在 `en`↔`EN` 或 `de`↔`DE` 间切换。若刚从中文态按 `Caps Lock` 进入临时大写英文态，再按一次会回到中文态。 |
| **`Control + ' / ; / [ / -`** | 默认直出模式（`mode: shortcut`） | 四键分别对应 `ä / ö / ü / ß`，大写为 `Ä / Ö / Ü / ẞ`。**中文态**忽略 `Caps Lock`，按住 `Shift` 输出大写。**英文态**在 `Shift` 与 `Caps Lock` 恰有一个生效时输出大写。正在输入的拼音原样拼接上屏，例如 `gro` + `Control+-` → `groß`。 |
| **双击 `Control`**（左右均可） | 可选模式（`popup` / `toggle`） | `popup` 打开 8 项德语候选窗（`1 ä 2 ö 3 ü 4 ß 5 Ä 6 Ö 7 Ü 8 ẞ`）。`toggle` 进出旧版德文态并切换四键映射。默认每次按住最多 300 ms，两次松键间隔最多 350 ms。 |
| **`Control+,`**（或 `Control+Shift+4`） | 任意状态 | 中文态即时切简↔繁并弹窗；英/德文态静默切换；**跨应用全局同步** |
| **`Control+Shift+3`** | 任意状态 | 切换中 / 英文标点 |
| **翻页 / 选词 / 移动** | 候选展开时 | `-`/`=` 翻页、`1–9` 选词、`空格`上屏、`回车`留拼音、`Tab`/`Alt(Option)+←/→` 移音节 |
| **快捷输入**（雾凇内置） | 中文态 | `rq` 日期、`sj` 时间、`xq` 星期、`uU`+部件拆字、`R`+数字大写金额、`cC`+算式、`v`+字母符号 |

### 中文词库与拼写容错

首次成功执行 `[2]` 会部署随仓库附带的中文扩展词库，覆盖近期热词、人名、作品名和中文 IT / AI 术语。内置词库支持离线输入，普通同步和输入无需 Node.js。此后可用 Node.js 20+ 运行 `[3]` 更新词库，也可在仓库根目录执行 `./scripts/build words`（macOS）或 `.\scripts\build.cmd words`（Windows）。后续执行 `[2]` 会保留已经安装的词库。

`womne`、`cehngxu`、`xanzai` 等误输包含对应的「我们」「程序」「现在」候选。双向 `zh/z` 模糊音默认开启，例如输入 `zaoshang` 时也能选到「找上」。要关闭，在项目的 `config/rime_ice.custom.yaml` 注释 `speller/algebra/+` 及其下两条 `fuzz` 规则，再用 `[2]` 部署。

`[3]` 默认从公开的 `squirrel-weasel` 分支下载[版本清单](config/word-pack/manifest.json)和[词库文件](config/word-pack/rime_ice_local_words.dict.yaml)。默认源在这两个文件发布后可用。如果尚未发布或下载失败，仍可使用 `[2]` 部署的词库。使用镜像时，将环境变量 `RIME_WORD_PACK_MANIFEST` 设为清单的 HTTPS 地址，并把 `rime_ice_local_words.dict.yaml` 放在清单的同一目录下。

<details>
<summary>词库发布验收</summary>

1. 确认公开分支上[默认清单](https://raw.githubusercontent.com/TakeshiKaneshivo/rime-pinyin-german/squirrel-weasel/config/word-pack/manifest.json)和[词库文件](https://raw.githubusercontent.com/TakeshiKaneshivo/rime-pinyin-german/squirrel-weasel/config/word-pack/rime_ice_local_words.dict.yaml)均返回 HTTP 200。
2. 核对词库头部的 `version` 和文件的 SHA-256 与清单匹配。
3. 在已完成 `[2]` 的测试环境运行 `[3]`，确认能更新词库或报告已是最新版。

</details>

---

## 双端区别

双端共用词库、模型、9 套基础皮肤和打字快捷键。

| 对比项 | macOS 端 | Windows 端 |
| :--- | :--- | :--- |
| 本体 / 入口 | 鼠须管 Squirrel（`.pkg`）/ `START-MAC.command` | 小狼毫 Weasel（`.exe`）/ `START-WINDOWS.cmd` |
| 配置目录 | `~/Library/Rime/`（`squirrel.custom.yaml`） | 默认 `%APPDATA%\Rime\`（`weasel.custom.yaml`）。若注册表 `HKCU\Software\Rime\Weasel` 中设置了 `RimeUserDir`，优先使用该目录。 |
| 首次启用 | 在「系统设置 → 键盘 → 输入法」添加鼠须管。需要手动部署时可用输入法菜单或 `` Control+Option+` ``。 | 完成安装后，选 `[2]` 调用小狼毫部署程序，也可右键托盘图标手动重新部署。 |
| 状态弹窗 | 鼠须管原生气泡 | 默认关闭小狼毫原生气泡，由 `RimeStatusOSD.exe` 显示状态。 |
| 液态玻璃 | 原生毛玻璃，候选 14.5 pt、编号 12 pt | 约 98% 不透明底色、1 px 描边和灰度抗锯齿。候选 11 pt、编号 9 pt、注释 8 pt。 |

> **Windows 状态提示条**由 `config/win_osd/RimeStatusOSD.cs` 使用系统的 .NET Framework C# 编译器在本地生成。它在光标旁显示 `简` / `繁` / `en` / `EN`，`toggle` 模式还会显示 `de` / `DE`。结束进程后，打字与快捷键仍可使用。需要重新启用时选 `[2]`。

---

## 自定义修改

> 直接编辑 `config/` 对应文件，重新运行 `START-*` 选 **`[2]`** 同步部署即生效。

| 想改什么 | 修改文件 | 位置 / 说明 |
| :--- | :--- | :--- |
| 皮肤 / 字体字号 / 横竖排 | `config/squirrel.custom.yaml`<br>`config/weasel.custom.yaml` | `style/+` 下 `color_scheme` / `color_scheme_dark` 及布局项 |
| 候选数 / 翻页 / 简繁等快捷键 | `config/default.custom.yaml` | `menu/page_size`、`key_binder/bindings`（如 `Control+comma`） |
| 启用双拼 | `config/default.custom.yaml` | 先安装对应的双拼方案，再将方案 ID 加到 `schema_list`。项目默认仅启用雾凇全拼。 |
| 右 `Shift` / `Caps Lock` 行为 | `config/default.yaml`（或补丁写入 `default.custom.yaml`） | `ascii_composer/switch_key` |
| 德语模式和弹窗 | `config/rime_ice.custom.yaml` | `german_keys/mode` 支持 `shortcut`（默认）、`popup`、`toggle` 和 `off`。`popup_preedit` 仅在 `popup` 模式生效，默认 `"·"`，也可设为 `"de"` 或 `"candidate"`。`popup` / `toggle` 可调 `double_tap_interval_ms` 和 `max_tap_hold_ms`。要在单页显示全部 8 项，`menu/page_size` 至少为 8。 |
| 关闭长句模型 | `config/rime_ice.custom.yaml` | 删除 `grammar` 段。 |
| 德语 4 个映射键位 | `config/lua/german_keys.lua` | 文件顶部 `KEY_MAP` |
| 增删词库 / 固定短语 | `config/rime_ice.dict.yaml` / `melt_eng.dict.yaml` / `custom_phrase.txt` | 注释不需要的 `import_tables` 项或增补短语 |
| 恢复 Windows 原生气泡 | `config/weasel.custom.yaml` | 将 `show_notifications` 改为 `true` 并部署。如需只保留原生气泡，部署后退出 OSD 并删除启动文件夹里的 `RimeStatusOSD.lnk`。再次运行 `[2]` 可能重新启动 OSD 并创建快捷方式。 |

**切换双端共有的 9 套液态玻璃皮肤**（可选 `default` / `crystal` / `clear` / `prism` / `obsidian` / `amethyst` / `mint` / `amber` / `sakura`）：

```yaml
color_scheme: liquid_glass_crystal_light
color_scheme_dark: liquid_glass_crystal_dark
```

鼠须管还可以选择 `thin_mist`（薄雾）、`clear_glass`（清透）、`rounded_glass`（圆润毛玻璃）、`rimmed_glass`（细描边玻璃）和 `near_clear`（近透明）。细描边玻璃的浅色和深色都使用 0% 底色不透明度、5 pt 圆角、0.5 pt 纵向边距、2 pt 横向边距和 14.5 pt 候选字号。

**参考**：[Rime 定制指南](https://github.com/rime/home/wiki/CustomizationGuide) · [雾凇拼音](https://github.com/iDvel/rime-ice) · [万象模型](https://github.com/amzxyz/rime_wanxiang) · [鼠须管](https://github.com/rime/squirrel) · [小狼毫](https://github.com/rime/weasel)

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
# macOS
bash START-MAC.command download      # 仅下载安装包到仓库根目录
./scripts/build sync                  # 同步配置并部署（支持 --dry-run / --skip-gram）

# Windows PowerShell / CMD
.\START-WINDOWS.cmd download          # 仅下载安装包到仓库根目录
.\scripts\build.cmd sync              # 同步配置并部署（支持 --dry-run / --skip-gram）
```

自定义 GitHub 代理前缀：
- macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
- Windows CMD：`set "GITHUB_PROXY=https://gh-proxy.com/" && .\scripts\build.cmd download`

</details>
