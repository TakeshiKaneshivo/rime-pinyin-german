# rime-pinyin-german

面向中文用户的 **中英拼音 + 德语优化** Rime 跨平台配置包，支持 **macOS 鼠须管 Squirrel** 和 **Windows 小狼毫 Weasel**。内置可选的[本地皮肤工作台](#本地皮肤工作台)，可实时预览并微调浅色/深色候选窗，一键部署到本机或写回项目配置。

保留美式 QWERTY 布局，默认用 `Control+'`、`Control+;`、`Control+[`、`Control+-` 分别输入 `ä`、`ö`、`ü`、`ß`。这四组快捷键对应[德语 QWERTZ 键盘](https://www.goethe.de/resources/files/pdf352/german-keyboard-v1.pdf#page=1)上相应字母的物理位置，熟悉德语键盘时可直接按原指法上手。也可改为双击 `Control` 打开德语候选窗或切换德文态。双击配置助手即可完成安装包下载与配置同步。

> **快速跳转**：[核心设计](#核心设计) · [快速使用](#快速使用) · [打字操作](#打字操作) · [双端区别](#双端区别) · [自定义修改](#自定义修改) · [本地皮肤工作台](#本地皮肤工作台) · [分支与目录](#分支与目录)

> [!NOTE]
> **个人偏好提示**：快捷键（仅左 `Shift` 切中英、`Control+,` 切简繁、`-`/`=` 翻页）、每页 9 候选、双向 `zh/z` 模糊音、扩展词库、精简状态弹窗与液态玻璃皮肤均为作者个人习惯，可按「[自定义修改](#自定义修改)」自由调整。

---

## 核心设计

所有配置位于 `config/`，双端共用同一套词库、模型与交互逻辑：

| 模块 | 设计方案 | 说明 |
| :--- | :--- | :--- |
| **方案与词库** | 雾凇全拼 `rime_ice` + 英文混输 `melt_eng` | 保留基础字表与词库（`8105`/`base`/`ext`/`tencent`/`others` + `en_ext`/`en`）；中文 IT/AI（`it_tech`）与萌娘百科（`moegirl`）扩展仅收录去重后的 3 字及以上词条，排在基础词库之后；英文混输另挂载 `en_it`；内置 Emoji、拆字和计算器等功能 |
| **语法模型** | 万象中文 N-gram（`wanxiang-lts-zh-hans.gram`） | 在 `rime_ice.custom.yaml` 启用上下文联想与搭配（`2–5` 字），提升整句准确率；约 366 MB，由同步助手优先走 CNB 镜像下载或同盘硬链接复用，缺失时自动安全回退 |
| **快捷键** | 少误触 + 跨应用一致 | 轻按左 `Shift` 切中英，`Control+,`（兼 `Control+Shift+4`）切简繁并跨应用同步，`-`/`=` 翻页，每页 **9** 候选，详见[打字操作](#打字操作) |
| **德语与弹窗** | `lua/german_keys.lua` | 默认 **`shortcut`** 用 `Control` 组合键直出德语字符；可选 **`popup`** 双击 `Control` 打开 8 项德语候选窗、**`toggle`** 双击切换德文态四键映射，或 **`off`** 关闭；状态弹窗显示 `简` / `繁` / `en` / `EN`，`toggle` 模式另有 `de` / `DE` |
| **默认皮肤** | 复刻 macOS 26 液态玻璃 | 双端共用 **9 套液态玻璃皮肤**（均含浅深配对），鼠须管另有 **5 套毛玻璃预设**；鼠须管默认使用细描边玻璃，小狼毫默认使用极净无高亮 |

---

## 快速使用

1. 在 GitHub 点击 `Code → Download ZIP` 并解压，或将仓库克隆到本地。
2. 打开配置助手：
   - **macOS**：首次使用可在仓库根目录运行 `chmod +x START-MAC.command` 后双击启动，或直接在终端运行 `bash START-MAC.command`。
   - **Windows**：双击 `START-WINDOWS.cmd`（隐藏扩展名时显示为 `START-WINDOWS`）。
3. 未安装鼠须管或小狼毫时，先选 **`[1]`** 下载安装包并完成安装；装好后选 **`[2]`** 同步部署配置即可。

| 选项 | 会做什么 | 系统影响 |
| :--- | :--- | :--- |
| **`[1]` 下载安装包** | 经国内镜像（`cdn.gh-proxy.org` → `hk.gh-proxy.org` → `gh-proxy.com`，失败后回退 GitHub）下载官方安装包到仓库根目录并校验文件头，随后询问是否打开 | 仅下载，安装由用户在向导中完成 |
| **`[2]` 同步配置** | 将 `config/` 中对应平台的文件同步到 Rime 用户目录，下载或复用万象长句模型并自动部署；Windows 会同时编译并启动轻量状态提示条 `RimeStatusOSD.exe`（默认开机自启） | 保留个人词频（`*.userdb` / `sync/`） |
| **`[0]` 退出** | 关闭助手窗口 | 无改动 |

---

## 打字操作

| 操作 | 状态 | 行为 |
| :--- | :--- | :--- |
| **轻按左 `Shift`**（右 `Shift` 禁用） | 中文态 | 未上屏拼音直接上屏 → 切英文态（弹 `en`/`EN`） |
| **轻按左 `Shift`** | 英文 / 德文态 | 切回中文态并关闭德语映射（弹 `简`/`繁`）；若 `Caps Lock` 灯仍亮，仍可照常输入拼音，再按一次 `Caps Lock` 可静默灭灯 |
| **按 `Caps Lock`** | 中文态 | 清空未上屏拼音 → 临时大写英文（弹 `EN`）；再按退回中文 |
| **按 `Caps Lock`** | 英文 / 德文态 | 在 `en`↔`EN` 或 `de`↔`DE` 间切换；若刚从中文态按 `Caps Lock` 进入临时大写英文，再按一次会回到中文态 |
| **`Control + ' / ; / [ / -`** | 默认直出模式（`mode: shortcut`） | 四键分别输出 `ä / ö / ü / ß`，大写为 `Ä / Ö / Ü / ẞ`；中文态忽略 `Caps Lock`、按住 `Shift` 出大写，英文态在 `Shift` 与 `Caps Lock` 恰有一个生效时出大写；输入中的拼音原样拼接上屏（如 `gro` + `Control+-` → `groß`） |
| **双击 `Control`**（左右均可） | 可选模式（`popup` / `toggle`） | `popup` 打开 8 项德语候选窗（`1 ä 2 ö 3 ü 4 ß 5 Ä 6 Ö 7 Ü 8 ẞ`）；`toggle` 进出旧版德文态并切换四键映射；默认单次按住 ≤ 300 ms、双击间隔 ≤ 350 ms |
| **`Control+,`**（或 `Control+Shift+4`） | 任意状态 | 中文态即时切简↔繁并弹窗；英/德文态静默切换；**跨应用全局同步** |
| **`Control+Shift+3`** | 任意状态 | 切换中 / 英文标点 |
| **翻页 / 选词 / 移动** | 候选展开时 | `-`/`=` 翻页、`1–9` 选词、`空格`上屏、`回车`留拼音、`Tab`/`Alt(Option)+←/→` 移音节 |
| **快捷输入**（雾凇内置） | 中文态 | `rq` 日期、`sj` 时间、`xq` 星期、`uU`+部件拆字、`R`+数字大写金额、`cC`+算式、`v`+字母符号 |

### 拼写容错与模糊音

- **拼写纠错**：`womne`、`cehngxu`、`xanzai` 等高频误输会自动给出「我们」「程序」「现在」候选，且不影响标准拼写与简拼优先级。
- **模糊音**：默认开启双向 `zh/z` 模糊音（如输入 `zaoshang` 也能选到「找上」）；如需关闭，在 `config/rime_ice.custom.yaml` 注释 `speller/algebra/+` 及其下两条 `fuzz` 规则后重新运行 `[2]` 部署。

---

## 双端区别

双端共用词库、模型、9 套液态玻璃皮肤和打字快捷键：

| 对比项 | macOS 端 | Windows 端 |
| :--- | :--- | :--- |
| 本体 / 入口 | 鼠须管 Squirrel（`.pkg`）/ `START-MAC.command` | 小狼毫 Weasel（`.exe`）/ `START-WINDOWS.cmd` |
| 配置目录 | `~/Library/Rime/`（`squirrel.custom.yaml`） | 默认 `%APPDATA%\Rime\`（`weasel.custom.yaml`）；若注册表 `HKCU\Software\Rime\Weasel` 设置了 `RimeUserDir`，优先使用该目录 |
| 首次启用 | 在「系统设置 → 键盘 → 输入法」添加鼠须管；手动部署可用输入法菜单或 `` Control+Option+` `` | 安装完成后选 `[2]` 调用小狼毫部署程序，也可右键托盘图标手动重新部署 |
| 状态弹窗 | 鼠须管原生气泡 | 默认关闭原生气泡，由 `RimeStatusOSD.exe` 显示状态 |
| 液态玻璃 | 原生毛玻璃；默认细描边玻璃候选 14.5 pt、编号 12 pt | 约 98% 不透明底色、1 px 描边与灰度抗锯齿；候选 11 pt、编号 9 pt、注释 8 pt |

> **Windows 状态提示条**由 `config/win_osd/RimeStatusOSD.cs` 使用系统内置的 .NET Framework C# 编译器在本地生成，在光标旁显示 `简` / `繁` / `en` / `EN`（`toggle` 模式另有 `de` / `DE`）。结束进程不影响打字与快捷键，需要恢复时重新选 `[2]` 即可。

---

## 自定义修改

> 直接编辑 `config/` 对应文件，再运行 `START-*` 选 **`[2]`** 同步部署即生效。

| 想改什么 | 修改文件 | 位置 / 说明 |
| :--- | :--- | :--- |
| 皮肤 / 字体字号 / 横竖排 | `config/squirrel.custom.yaml`<br>`config/weasel.custom.yaml` | `style/+` 下 `color_scheme` / `color_scheme_dark` 及布局项 |
| 候选数 / 翻页 / 简繁等快捷键 | `config/default.custom.yaml` | `menu/page_size`、`key_binder/bindings`（如 `Control+comma`） |
| 启用双拼 | `config/default.custom.yaml` | 先安装对应的双拼方案，再将方案 ID 加入 `schema_list`（默认仅启用雾凇全拼） |
| 右 `Shift` / `Caps Lock` 行为 | `config/default.yaml`（或补丁写入 `default.custom.yaml`） | `ascii_composer/switch_key` |
| 德语模式和弹窗 | `config/rime_ice.custom.yaml` | `german_keys/mode` 支持 `shortcut`（默认）、`popup`、`toggle` 和 `off`；`popup_preedit` 仅在 `popup` 模式生效（默认 `"·"`，也可设为 `"de"` 或 `"candidate"`）；`popup` / `toggle` 可调 `double_tap_interval_ms` 与 `max_tap_hold_ms`；单页展示全部 8 项需 `menu/page_size` ≥ 8 |
| 关闭 `zh/z` 模糊音 | `config/rime_ice.custom.yaml` | 注释 `speller/algebra/+` 及其下两条 `fuzz` 规则 |
| 关闭长句模型 | `config/rime_ice.custom.yaml` | 删除 `grammar` 段 |
| 德语 4 个映射键位 | `config/lua/german_keys.lua` | 文件顶部 `KEY_MAP` |
| 增删词库 / 固定短语 | `config/rime_ice.dict.yaml` / `melt_eng.dict.yaml` / `custom_phrase.txt` | 注释不需要的 `import_tables` 项或增补短语 |
| 恢复 Windows 原生气泡 | `config/weasel.custom.yaml` | 将 `show_notifications` 改为 `true` 并部署；若只保留原生气泡，部署后退出 OSD 并删除启动文件夹中的 `RimeStatusOSD.lnk`（再次运行 `[2]` 会重新启动 OSD 并重建快捷方式） |

**切换双端共有的 9 套液态玻璃皮肤**（可选 `default` / `crystal` / `clear` / `prism` / `obsidian` / `amethyst` / `mint` / `amber` / `sakura`）：

```yaml
color_scheme: liquid_glass_crystal_light
color_scheme_dark: liquid_glass_crystal_dark
```

鼠须管还额外提供 5 套毛玻璃预设：`thin_mist`（薄雾）、`clear_glass`（清透）、`rounded_glass`（圆润毛玻璃）、`rimmed_glass`（细描边玻璃，默认）和 `near_clear`（近透明）。

---

## 本地皮肤工作台

> 可选功能，仅在需要可视化微调皮肤时使用；日常安装、同步和打字均不需要 Node.js。

可调整候选窗的颜色、字号和间距，边改边看浅色与深色实时预览，满意后直接部署到本机或写回项目配置。

**启动方式**（需 Node.js 20+，macOS 与 Windows 命令相同）：

1. 首次使用在项目根目录运行 `npm --prefix theme-editor ci` 安装依赖。
2. 运行 `npm --prefix theme-editor run theme` 启动本地服务（停止时按 `Ctrl+C`）。
3. 双击 [rime-theme-workbench.html](rime-theme-workbench.html) 点击「打开工作台」；若通过 `RIME_THEME_PORT` 修改了默认端口 `4718`，直接打开终端显示的地址即可。

主要功能：

- **管理皮肤**：切换鼠须管或小狼毫，优先恢复已保存草稿，其次读取本机配置、最后回退项目配置；支持导入 YAML、搜索、新建、复制、编辑、删除与导出，小狼毫的字体与布局设置由该平台皮肤共用。
- **保存草稿**：草稿和部署备份存于 `theme-editor/.workspace/`，重启工作台后可继续编辑。
- **部署到本机**：选好浅深主题后点击「部署到本机」，工作台会自动备份原配置、写入更新并重载当前系统的输入法，出错时尝试自动还原。
- **同步到项目**：勾选要写回 `config/squirrel.custom.yaml` 或 `config/weasel.custom.yaml` 的皮肤改动、默认浅深主题或小狼毫共用布局，供后续 `[2]` 全量同步复用。

---

## 分支与目录

- **`squirrel-weasel`（主分支）**：当前主版本，完整支持 **macOS 鼠须管 + Windows 小狼毫**。
- **`fcitx5-legacy`（已归档）**：早期含 macOS [fcitx5-macos](https://github.com/fcitx-contrib/fcitx5-macos) 的版本，因弹窗体验缺陷与权限摩擦已停止维护。

```text
rime-pinyin-german/
├── START-MAC.command / START-WINDOWS.cmd   # 双端双击入口
├── rime-theme-workbench.html               # 皮肤工作台双击入口
├── theme-editor/                           # 皮肤工作台源码、草稿与备份
├── config/                                 # 共享配置、词库、插件、皮肤与 OSD 源码
├── scripts/                                # 底层脚本（build / build.cmd）
└── README.md                               # 说明文档
```

**参考**：[Rime 定制指南](https://github.com/rime/home/wiki/CustomizationGuide) · [雾凇拼音](https://github.com/iDvel/rime-ice) · [万象模型](https://github.com/amzxyz/rime_wanxiang) · [鼠须管](https://github.com/rime/squirrel) · [小狼毫](https://github.com/rime/weasel)

<details>
<summary>进阶命令行参数、自定义代理（GITHUB_PROXY）与测试</summary>

```bash
# macOS
bash START-MAC.command download      # 仅下载安装包到仓库根目录
./scripts/build sync                  # 同步配置并部署（支持 --dry-run / --skip-gram）

# Windows PowerShell / CMD
.\START-WINDOWS.cmd download          # 仅下载安装包到仓库根目录
.\scripts\build.cmd sync              # 同步配置并部署（支持 --dry-run / --skip-gram）

# 皮肤工作台单元测试（需 Node.js 20+）
npm --prefix theme-editor run test:themes
```

自定义 GitHub 代理前缀：
- macOS：`GITHUB_PROXY=https://gh-proxy.com/ ./scripts/build download`
- Windows CMD：`set "GITHUB_PROXY=https://gh-proxy.com/" && .\scripts\build.cmd download`

</details>
