# 个人 Neovim 配置说明

本文件记录本仓库的安装、键位和维护方式。上游 Kickstart 文档见 [README.md](README.md)。

## 安装

External Requirements:

- Neovim 0.13+（使用内置 `vim.pack` 和 `vim.lsp.on_type_formatting`）。
- Basic utils: `git`, `make`, `unzip`, C Compiler (`gcc`), zoxide etc
- [ripgrep](https://github.com/BurntSushi/ripgrep#installation),
  [fd-find](https://github.com/sharkdp/fd#installation)
- `rg`（Telescope 实时搜索与 grug-far 项目级查找替换）
- [tree-sitter CLI](https://github.com/tree-sitter/tree-sitter/blob/master/crates/cli/README.md#installation)
- Clipboard tool (xclip/xsel/win32yank or other depending on the platform)
- A [Nerd Font](https://www.nerdfonts.com/): optional, provides various icons
  - if you have it set `vim.g.have_nerd_font` in `init.lua` to true
- Language Setup:
  - Java 开发需要 JDK 25 或更新版本来启动 `jdtls`（项目本身仍可使用 JDK 8+）
  - If you want to write Typescript, you need `npm`
  - If you want to write Golang, you will need `go`
  - etc.

Windows（CMD）：

```cmd
git clone https://github.com/RepentStar/nvim-config.git "%localappdata%\nvim"
```

在 pwsh 7 的用户 profile 中设置 `$env:LANG = 'zh_CN.UTF-8'`，并清除继承的 `LC_ALL`、`LC_CTYPE`，让 Neovim 在 Windows 上获得 UTF-8 locale。修改后重开 pwsh，用 `:lua print(vim.v.ctype)` 验证，预期输出 `zh_CN.UTF-8`。

Linux：

```sh
git clone https://github.com/RepentStar/nvim-config.git "${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
```

已有配置时先自行备份配置目录。Linux 的配置、插件和缓存分别使用 Neovim 的
`stdpath('config')`、`stdpath('data')`、`stdpath('cache')`，支持 XDG 环境变量，
无需复制 Windows 的 `nvim-data`、Mason 工具或 Python 虚拟环境。

`nvim-pack-lock.json` 随配置一起提交，用于在新机器上复用相同的插件提交版本。
主动更新插件后，请检查并提交锁文件的变化。

### Linux 首次安装

先运行 `nvim --version`，确认版本为 **0.13+**。发行版仓库中的版本可能较旧；
需要时从 [Neovim Releases](https://github.com/neovim/neovim/releases) 安装适合
本机架构的 Linux 压缩包或 AppImage，并确保该 `nvim` 位于 PATH 前面。

Ubuntu / Debian 基础依赖：

```sh
sudo apt update
sudo apt install git build-essential unzip curl ripgrep fd-find xxd
```

Fedora 基础依赖：

```sh
sudo dnf install git gcc gcc-c++ make unzip curl ripgrep fd-find vim-common
```

按桌面会话选择剪贴板工具（Neovim 自动探测，无需在配置中切换）：

| 环境             | 工具                   | Ubuntu / Debian 安装命令        |
| ---------------- | ---------------------- | ------------------------------- |
| Wayland          | `wl-copy` / `wl-paste` | `sudo apt install wl-clipboard` |
| X11              | `xclip` 或 `xsel`      | `sudo apt install xclip`        |
| SSH / 无图形界面 | 支持 OSC 52 的本地终端 | 使用下述 SSH 剪贴板设置         |

Fedora 对应使用 `sudo dnf install wl-clipboard` 或 `sudo dnf install xclip`。
无需在无桌面的服务器上安装 X11 剪贴板工具。可用 `:checkhealth vim.provider`
查看当前剪贴板 provider。Ubuntu / Debian 的 `fd-find` 提供 `fdfind` 命令，
Telescope 原生支持该名称，无需创建 `fd` 软链接。

<details><summary>Alpine Install Steps</summary>

> [!CAUTION]
> Neovim works fine on Alpine, but some tooling appears incompatible with musl
> (lua-language-server, etc., check `:Mason` or `:MasonLog`).
> Quickfix Lua-LSP-Support: `:%s/lua_ls/emmylua_ls`

```shell
sudo apk add gcc make git fd ripgrep tree-sitter-cli unzip bash gzip curl musl-dev neovim-doc neovim
```

</details>

### Alternative neovim installation methods

发行版提供的 Neovim 版本过旧时，可从 [Neovim Releases](https://github.com/neovim/neovim/releases)
安装新版，或参考 [官方安装文档](https://github.com/neovim/neovim/blob/master/INSTALL.md)。

### SSH 剪贴板

在远端安装这份配置后，通过 Windows Terminal 的交互式 SSH 会话启动 Neovim。
配置会检测 `SSH_TTY`，使用 Neovim 内置的 OSC 52 provider 将 `y`、`yy` 或
可视模式的复制发送到 Windows 剪贴板，无需在服务器安装剪贴板工具。普通删除和
修改仍不会覆盖剪贴板；显式使用 `"+` 或 `"*` 寄存器可复制删除的内容。

从 Windows 复制到远端时，在 Neovim 中按 Windows Terminal 的粘贴快捷键
`Ctrl+Shift+V`（也可使用终端配置的其他粘贴方式）。SSH 下的 `p` / `"+p`
粘贴的是当前 Neovim 会话最后一次复制的内容，并不读取 Windows 上之后复制的
内容；终端粘贴用于导入这些新内容。这样也避免不支持 OSC 52 读取查询的终端等待超时。

如果使用 tmux，需要允许它将剪贴板写入外层终端，例如在远端 `~/.tmux.conf`
加入 `set -s set-clipboard on`，重新加载配置或重启 tmux；具体还取决于 tmux
版本和终端能力。通过 `:checkhealth vim.provider` 可检查 provider。若修改了
Windows Terminal 的默认快捷键，请使用其设置中配置的粘贴键。

另外安装 [tree-sitter CLI](https://github.com/tree-sitter/tree-sitter/releases)
并确认 `tree-sitter --version` 可用。若已安装 Rust，也可以执行
`cargo install --locked tree-sitter-cli`。请把 `~/.cargo/bin`、`~/.local/bin`
等实际使用的工具目录加入启动 Neovim 时的 PATH。

语言运行时按需安装即可：Java 需要 JDK 25+，JS/TS 需要 Node.js，Copilot 需要 Node.js 22.11+，
npm 用于安装 JS/TS LSP 和 Prettier；Python、Go、Rust 分别需要其工具链。
MATLAB 需要 R2019a+ 且 `matlab` 在 PATH 中，其 LSP 经 npm 安装。
Notebook 的 `:JupyterSetup` 另需 `uv` 和 Python 3.10+。配置只会为检测到的
工具链安装相关插件和 Mason 工具。

首次联网启动 `nvim` 后等待插件安装完成，再执行 `:ToolchainInfo`、
`:MasonToolsInstall`；Java / Notebook 用户分别执行 `:JavaSetup` /
`:JupyterSetup`，随后重启。可用 `:checkhealth kickstart` 检查基础依赖。

Linux 使用现有的 sh/bash/zsh/dash/ksh；如果登录 Shell 是 fish、nu、csh
或所配置的 Shell 不存在，Neovim 内部终端和外部命令改用 `/bin/sh`，确保
运行器生成的命令可执行。小狼毫自动切换只在 Windows 启用，在离开插入模式、
启动进入普通模式和重新聚焦时切换 ASCII；Linux 不调用 `WeaselServer.exe`，
Fcitx/IBus 保持系统自身的输入法行为。

## 配置结构与编写规范

| 路径                                                               | 职责                                                              |
| ------------------------------------------------------------------ | ----------------------------------------------------------------- |
| `init.lua`                                                         | 保留 Kickstart 主体和现有 `custom` 挂载点；注释与通用实现跟随上游 |
| `lua/kickstart/`                                                   | 保存上游示例模块；个人功能放入 `custom`                           |
| `lua/custom/init.lua`                                              | 个人配置入口，显式控制插件顺序和工具链条件                        |
| `lua/custom/{options,keymaps,autocmds}.lua`                        | 基础选项、通用键位和自动命令，先于个人插件加载                    |
| `lua/custom/{toolchains,lsp,completion,formatting,treesitter}.lua` | 工具链探测及传给上游挂载点的配置数据                              |
| `lua/custom/{gitsigns,which_key,lsp_attach}.lua`                   | 上游插件与 LSP 事件的个人配置，替代 `init.lua` 中的内联实现       |
| `lua/custom/plugins/`                                              | 每个文件负责一个功能域，集中保存插件声明、设置、键位和自动命令    |
| `lua/custom/plugins/kickstart.lua`                                 | 上游可选示例和 friendly-snippets 的统一入口                       |
| `lua/custom/platform/`                                             | Windows、POSIX、Shell 和输入法等平台分支                          |
| `tests/`                                                           | 配置回归与集成测试；复杂行为和环境分支需要对应覆盖                |
| `nvim-pack-lock.json`                                              | 固定插件提交，更新插件后随配置一起提交                            |

后续配置遵循以下规则：

1. 新功能优先放入 `lua/custom/`，保持现有 `init.lua` 挂载点稳定；上游合并时采用上游的纯注释和空白变化。
2. 插件在 `custom/init.lua` 中显式排序；机器差异使用 `NVIM_TOOLCHAINS`、环境变量或覆盖配置，避免提交本机绝对路径。
3. 优先使用插件公开 API。私有 API 补丁独立放置，并在升级插件前后运行对应测试。
4. 格式化服从项目自己的 `.stylua.toml`、`.prettierrc` 和 `.editorconfig`；本仓库风格由根目录 `.stylua.toml` 决定。
5. 修改后按测试文件首行命令运行相关测试，并执行 `stylua --check .`。例如：

```sh
nvim --headless -u NONE -i NONE -n -l tests/toolchains.lua
nvim --headless -i NONE -n -c "luafile tests/lsp_events.lua" -c "qa!"
stylua --check .
```

Windows 的外部终端没有全局 StyLua 时，可运行
`& "$env:LOCALAPPDATA\nvim-data\mason\bin\stylua.cmd" --check .`。

### 合并上游 Kickstart

```sh
git fetch upstream
git merge upstream/master
```

`init.lua` 中的个人行为集中在固定挂载点：早期 bootstrap、gitsigns、which-key、Telescope、
LspAttach、LSP 服务器与 Mason 工具、Conform、blink.cmp、Treesitter，以及末尾的 `require 'custom'`。
合并时采用上游的注释和通用实现，同时保留这些 `custom` 调用。各挂载点的具体行为在对应模块中审查，
发生冲突时也以相关模块为检查入口。完成合并后运行完整测试集与 StyLua 检查。

## 界面风格

当前主题为暖色复古风格（gruvbox），已并入 `main`：

- 主题：`ellisonleao/gruvbox.nvim`（`contrast = 'soft'` 护眼、不透明、注释无斜体），位于 `init.lua` 主题块。
- `lua/custom/plugins/ui.lua`（启动即载）：`winborder = 'single'`、`pumblend = 0`、`winblend = 0`，诊断浮窗实体边框；状态栏沿用 `init.lua` 的 mini.statusline 配置。
- blink.cmp 菜单/文档/签名与 toggleterm 浮窗统一 `single` 实体边框。
- 高亮覆盖（`ui.lua`，随 ColorScheme 重应用）：`LspInlayHint` 灰色底纹区分自动类型注解；`IlluminatedWord*`/`LspReference*` 用底纹凸出同词引用而不改字色；函数改水色与字符串的绿分开，操作符/括号退为浅色。
- 回归测试：`nvim --headless -i NONE -n -c "luafile tests/ui_style.lua" +qa!`。

合并上游时若 `init.lua` 主题块冲突，保留本仓库的 gruvbox 主题。tokyonight 已通过 `vim.pack.del` 清理。

## Git diff 与导航

Diffview、Quickfix 预览、Treesitter 上下文和引用高亮通过 `vim.pack` 安装并启用。

| 快捷键      | 功能                   |
| ----------- | ---------------------- |
| `<Space>gd` | 打开当前 Git diff 视图 |
| `<Space>gh` | 查看当前文件历史       |
| `<Space>gH` | 查看仓库提交历史       |
| `<Space>gq` | 关闭 Diffview          |
| `<Space>tC` | 切换代码上下文固定显示 |
| `<Space>ti` | 切换引用高亮           |

Quickfix 窗口由 `nvim-bqf` 增强预览和筛选；`vim-illuminate` 自动高亮光标下符号的其他引用。
引用高亮使用 LSP 和正则匹配，停留 250 ms 后显示；Alt+n / Alt+p 跳转到下一处 / 上一处引用。

## 日常导航与会话

| 快捷键                                  | 功能                                   |
| --------------------------------------- | -------------------------------------- |
| `<Space>y` / `<Space>Y`                 | 在当前文件位置 / 当前工作目录打开 Yazi |
| `<Space>sv`                             | 按访问频率和最近访问选择文件           |
| `<Space>st`                             | 搜索 TODO 注释                         |
| `[b` / `]b`                             | 上一个 / 下一个 buffer                 |
| `<Space>bd` / `<Space>bD`               | 关闭 / 强制关闭当前 buffer             |
| `<Space>bo`                             | 关闭其他已列出的 buffer，保留窗口布局  |
| `<Space>ws` / `<Space>wr` / `<Space>wd` | 保存 / 读取 / 删除全局命名会话         |
| `<Space>tu`                             | 切换 UndoTree                          |
| `<Space>tS`                             | 切换当前窗口的拼写检查                 |

`nvim .` 或 `:edit <目录>` 自动加载并打开 Neo-tree；`\` 随时切换 Neo-tree，`<Space>y` / `<Space>Y` 打开 Yazi，`<Space>sR` 打开 GrugFar。
Yazi 使用 `mikavilpas/yazi.nvim`（需要 `yazi` 在 PATH 中）；UndoTree 使用 Neovim 内置 `nvim.undotree`；项目级查找替换使用 `MagicDuck/grug-far.nvim`（仅依赖 `rg`）。
以上工具和 Neo-tree 均按需加载（打开普通文件或空白启动时不加载 Neo-tree），Windows 下可用 `:checkhealth yazi` 检查 Yazi 环境。

会话由 `mini.sessions` 保存在 `stdpath('data')/session`，不生成项目目录中的 `Session.vim`。
读取会话前会检查未保存的 listed buffers，退出或切换会话时自动更新当前会话。`mini.visits`
负责持久化访问记录。

拼写检查默认关闭，`<Space>tS` 切换当前窗口的检查状态；启用后使用 `en_us,cjk`。
`zg` 把单词写入 `spell/en.utf-8.add`，该文件随 Git 同步。启动时若本机 `.spl` 文件缺失或比词表旧，会自动重新编译。

已屏蔽鼠标中键（含插入/命令行模式及多击变体）的默认粘贴行为，避免按压滚轮时误粘贴。普通/可视模式下中键点击（含连续点击）只移动光标，在文本区按住中键拖动即可进行块选择（效果类似 Word 的 Alt+左键拖动），松开中键后保留矩形选区，可直接执行 `y`/`d`/`c`/`I`/`A` 等操作；在状态栏或窗口分隔线上按住中键拖动则直接调整窗口尺寸并保持当前模式。

## 补全

Blink 使用 LSP、路径、LuaSnip 和当前可见 buffer 的单词作为补全源，Rust fuzzy 保持不变。
LuaSnip 通过 `friendly-snippets` 加载预置片段。Tab 确认和命令行上下键行为保持原样。

## JavaScript / TypeScript

检测到 Node.js 和 npm 后，配置会通过 Mason 安装并启用 `ts_ls`
（`typescript-language-server`），支持 JS、JSX、TS 和 TSX。
首次安装可执行 `:MasonToolsInstall`，完成后重启 Neovim。

打开源文件后，用 `:checkhealth vim.lsp` 确认 `ts_ls` 已连接。
`grd` 跳转定义，`grr` 查找引用，`grn` 重命名，`K` 查看悬浮文档。
Copilot 单独提供 AI 建议，不负责这些语义功能。
项目可通过 `jsconfig.json` / `tsconfig.json` 配置路径别名、文件范围等解析选项。
`conform.nvim` 通过 Prettier 格式化 JS/JSX/TS/TSX/JSON/YAML/HTML/CSS 和 Markdown。

## MATLAB

PATH 中检测到 `matlab` 时启用 Tree-sitter 高亮和官方 `matlab-language-server`
（补全、跳转、mlint 诊断，经 npm 安装，遥测关闭）；`installPath` 自动推导为
`matlab` 可执行文件的上两级目录。跳转和补全依赖工作区索引，首次 attach
需要等待索引和 MATLAB 后台进程启动。Windows 下已通过 `cmd_env` 把 8.3 短路径
TEMP 展开为长路径，规避 libuv fs-event 在短路径上的断言崩溃。

server 需要许可缓存 `~/.matlab/MWI/hosts/<主机名>/proxy_app_config.json`，
缺失时 MATLAB 连接挂起且所有请求超时。本机 MATLAB 已激活时写入以下内容即可；
MathWorks 账号或网络许可用户由 VS Code MATLAB 扩展的登录流程生成同位置缓存：

```json
{
  "licensing": {
    "type": "existing_license"
  }
}
```

`<Space>rr` / `<Space>rf` 用 `matlab -batch`（R2019a+）运行整文件，每次运行是独立进程。
可见 figure 会保留到用户关闭全部窗口，纯输出脚本执行完成后直接退出；没有交互式 REPL，
逐行/逐 cell 执行需要另配 Jupyter kernel。无 MATLAB 或未启用 npm 的机器跳过 LSP 和 parser 安装。

## 项目运行

在 Windows 上优先使用 `pwsh`，未安装时回退到 Windows PowerShell。
内置编译命令兼容两者，编译失败时不会运行旧的可执行文件。
Linux 使用 POSIX Shell；C/C++/Rust 单文件编译支持含空格、单引号等字符的路径，
每次运行使用独立的临时可执行文件，遵循系统 `TMPDIR`，退出 Neovim 时清理。
C 编译器按 `gcc → clang → cl` 选择，C++ 按 `g++ → clang++ → cl` 选择；MSVC 使用独立参数，
调试编译与运行器共用同一套选择逻辑。
`<Space>rr` 会优先识别并运行项目；无法识别项目时，才会运行当前文件。`<Space>rp` 则只运行项目。

单文件运行只保存当前文件；项目运行只保存项目根目录内已修改的普通文件。
其他项目和无名缓冲区不参与保存，必要文件保存失败时取消本次运行。

以下项目可自动识别：

- `Cargo.toml`：执行 `cargo run`。
- `go.mod`：执行 `go run .`。
- `CMakeLists.txt`：执行 `cmake -S . -B build && cmake --build build`。
- `Makefile` 或 `makefile`：执行 `make`。

其中 CMake 和 Makefile 只定义了构建方式，无法可靠推断生成的可执行文件名称与运行参数。因此，任何需要“构建后运行”、传参、选择构建目录或自定义启动方式的项目，都需要在**项目根目录**创建 `.nvim-run.json`，并提供当前系统 Shell 可执行的命令。例如：

```json
{
  "command": "cmake -S . -B build && cmake --build build && & .\\build\\my_app.exe"
}
```

Rust 发布版示例：

```json
{
  "command": "cargo run --release"
}
```

命令会在该配置文件所在的项目根目录执行。路径含空格时，PowerShell 中的可执行文件路径需以 `&` 调用，例如 `& "C:\\path with spaces\\app.exe"`。
自定义命令中的 `&&` 需要 PowerShell 7；旧版 Windows PowerShell 应使用
`; if ($LASTEXITCODE -eq 0) { 下一条命令 }` 来串联外部程序。

Linux 的 CMake 构建并运行示例：

```json
{
  "command": "cmake -S . -B build && cmake --build build && ./build/my_app"
}
```

`.nvim-run.json` 中的命令按当前系统 Shell 编写，不会自动翻译 PowerShell 语法。

## 外部依赖

`tree-sitter` 需在 PATH 中可用。配置启动时会由
`lua/custom/toolchains.lua` 探测本机已有的语言运行时或编译器，再只安装对应的
LSP、DAP、formatter、linter、测试扩展及首批 Treesitter parser。例如 PATH 中
没有 `go` 时，不启用或安装 `gopls`、`delve` 和 `nvim-dap-go`；没有 JDK 25
时不安装 Java IDE 组件。可用 `:ToolchainInfo` 查看本机探测结果，用
`:MasonToolsInstall` 手动补齐当前已启用语言的 Mason 工具。

探测结果在一次 Neovim 会话内缓存；安装新工具链后重启 Neovim 即可。若运行时
位于非标准位置，或编辑环境与执行环境分离，推荐在对应机器上设置环境变量，
无需修改仓库文件。例如 PowerShell：

```powershell
$env:NVIM_TOOLCHAINS = "-go,+rust"
```

Linux 可在启动前设置，例如 `export NVIM_TOOLCHAINS='-go,+rust'`。

也可以在加载配置前用 Lua 覆盖判断：

```lua
vim.g.custom_toolchains = { go = false, rust = true }
```

环境变量使用逗号分隔的 `+语言`/`-语言`；Lua 中显式的 `true`/`false` 优先级
更高。未写出的语言仍保持自动判断。当前识别
Lua、C/C++、Go、Java、MATLAB、Node/npm、Python、Rust 和 Shell。StyLua 始终安装，因为
Neovim 配置本身使用 Lua。

Python 格式化固定使用 Black，缺失或运行失败时会报告错误。
Rust 的 rustfmt 使用项目工具链，需通过 `rustup component add rustfmt` 安装。

普通 Python 文件的运行和调试从当前文件目录寻找环境，与 LSP 一样优先使用
已激活环境，再查找项目虚拟环境。Notebook 默认使用全局 Python，规则见下文。

粘贴格式化只记录改动行，超过 5000 行或 1 MiB 的缓冲区自动跳过。
已有内容的 Python 文件在保存时由 Black 格式化；仅向空 Python 缓冲区粘贴时
自动运行 Black。

Telescope、Markdown、Notebook、Diffview、GrugFar、Neo-tree、UndoTree、Yazi、终端和运行器在首次调用时初始化（Neo-tree 在编辑目录时也会自动初始化）；
indent-blankline、git-conflict、vim-illuminate 和 treesitter-context 在首次打开文件时加载，
nvim-autopairs 和 friendly-snippets 在首次进入插入模式时加载，nvim-bqf 在首次打开 Quickfix 窗口时加载。
`:Telescope`、`:GrugFar`、`:Neotree`、`:Undotree`、`:JupyterSetup`、`:JupyterNew`
等入口始终可用，首次调用会完成对应插件的安装或加载。
终端使用 `<Space>tf/th/tv` 打开，`Ctrl-T` 保留原生行为。

十六进制编辑使用 `:HexToggle` 或 `<Space>tx`。切换模式会重置撤销历史，
使文本与十六进制编辑互不混用；模式内保存保留字节编辑的撤销/重做记录。
无效或地址不连续的十六进制内容会拒绝写入。

## Markdown

Markdown 配置位于 `lua/custom/plugins/markdown.lua`，通过内置 `vim.pack` 安装：

保存时的盘古排版使用 Markdown 语法解析保护代码块、行内代码、链接及参考链接定义。
Markdown 解析器不可用时跳过自动排版，保留原文。
同行 `$...$` 行内公式（分隔符内侧无空白）保留原文，盘古和 Prettier 继续排版周围正文。
配置只在传给 Prettier 的文本中临时替换公式，避免把两处 `^*` 误判为斜体。若占位符发生变化、缺失或乱序，则丢弃本次 Prettier 输出。
`$$` 块级公式仍由 Prettier 原生处理。

- [render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim)：在终端内实时渲染列表、任务框、表格及代码块背景；LaTeX 公式在源码上方渲染，不添加上下留白（需要 `utftex` 或 `latex2text`）；各级标题保留原始 `#` 标记；普通模式和插入模式均启用，光标附近显示源码便于编辑。
- [bullets.vim](https://github.com/bullets-vim/bullets.vim)：自动续写列表、调整层级、重排编号和切换任务状态。
- [vim-table-mode](https://github.com/dhruvasagar/vim-table-mode)：创建、编辑及对齐 Markdown 表格。
- [markdown-image-preview.nvim](https://github.com/ACupofAir/markdown-image-preview.nvim)：在 Windows Terminal 中检测到 `chafa` 时按需启用，用 Sixel 浮窗预览图片。

包含分数、求和或复杂上下标的公式使用独立的 `$$` 块，避免与正文混排时错位：

```latex
$$
\sigma_{OK}^2(s_0)=\sum_i\lambda_i\gamma_{i0}+\mu
$$
```

行内 `$...$` 公式也会在源码上方渲染，当前位置配置对两种公式统一生效。

代码块由已有的 Tree-sitter 按围栏语言名称高亮，例如 `lua`、`python`、`json`。
`markdown`、`markdown_inline` 及本机启用语言的解析器会自动安装；其他语言可用
`:TSInstall typescript` 等命令补齐。无需浏览器或额外预览程序。

以下快捷键仅在 Markdown 缓冲区生效：

| 快捷键                          | 功能                                                             |
| ------------------------------- | ---------------------------------------------------------------- |
| `<Space>mr`                     | 切换实时渲染                                                     |
| `<Space>ml`                     | 切换行内和块级 LaTeX 渲染，重启后恢复上次状态                    |
| `<Space>mi`                     | 在终端 Sixel 浮窗预览光标处图片（需 Windows Terminal 与 `chafa`） |
| `<Space>mt`                     | 切换表格编辑模式，输入 `\|` 自动对齐，单独输入 `\|\|` 生成分隔线 |
| `<Space>ma`                     | 对齐光标所在表格                                                 |
| 可视模式 `<Space>mc`            | 将选中的 CSV 转成表格                                            |
| `<Space>mx`                     | 切换任务框状态                                                   |
| 普通/可视模式 `<Space>mn`       | 重排列表编号                                                     |
| 插入模式 `Enter` / 普通模式 `o` | 续写列表；空列表项再次换行结束列表                               |
| 插入模式 `Ctrl-T` / `Ctrl-D`    | 降低/提升列表层级                                                |
| 插入模式 `Ctrl-Enter`           | 普通换行（需要终端支持该组合键）                                 |

`Tab` 保留补全/代码片段行为，`<Space>tm` 保留小地图开关。
表格模式默认关闭，用 `<Space>mt` 按需启用。

GFM 表格中，行内代码里的竖线也必须转义，例如单元格源码写成
`` `hour\|region` ``。格式化（保存、粘贴及 `<Space>f`）和 `<Space>ma`
会先自动为表格内完整代码片段的竖线补上转义，再对齐列，供实时渲染正确识别。
表格编辑模式下，在行内代码中输入 `|` 会自动插入 `\|`，不会触发分列对齐；
正文和围栏代码块中的竖线保持原样。已有未转义的表格可先格式化一次。

## Jupyter Notebook

`.ipynb` 文件会通过 Jupytext 以 Markdown 形式显示，保存时再写回合法的
Notebook JSON；已有输出和 metadata 会保留。Jupytext 默认关闭 `autosync`
自动配对同步，仅在打开 `.ipynb` 文件时读写该文件本身，编辑同目录的 `.py`/`.md`
等纯文本文件时保持独立。Quarto/Otter 为 Markdown 中的
Python、R、Julia 和 Bash 代码块提供 LSP，Molten 负责连接 Jupyter kernel
以及执行和保存输出。

打开空的 `.ipynb` 文件（包括只有空白字符的文件）时，会询问是否初始化，默认选择
`n`。输入 `y` 会立即写入合法的空 Python Notebook，并通过 Jupytext 重新打开；
未安装 Jupytext 时以 JSON 显示。也可执行 `:JupyterNew` 初始化当前空 `.ipynb`，
已有内容的文件不会被覆盖。

首次使用执行 `:JupyterSetup`。该命令通过 `uv` 在
`stdpath('data')/jupyter` 中创建专用 Python host、安装依赖、注册名为
`nvim-python3` 的备用 kernel，并将全局 Python 注册为
`nvim-python-《路径哈希》` 计算 kernel；随后生成 Molten 远程插件清单，完成后重启
Neovim。路径根据操作系统和 Neovim data 目录计算，不包含用户名或系统
Python 的硬编码。

Notebook 转换优先使用专用 host 同目录下的 Jupytext，找不到时再从 PATH 查找。
配置不会为此修改 PATH，普通 Python 脚本、调试和 BasedPyright 仍按原来的顺序选择解释器。
Neovim 的 Python host 与 Notebook kernel 相互独立：Molten 仍由上述专用环境
承载，代码默认使用全局 Python。Notebook 即使保存了通用 `python3` 或旧的
`nvim-python*` metadata，也会自动改用当前配置的计算 kernel；其 NumPy 等计算依赖无需
重复安装到 Neovim 的 host 环境。

如果希望复用自行管理的 Python 环境，可在启动 Neovim 前设置
`NVIM_JUPYTER_PYTHON`，然后执行 `:JupyterSetup`。该解释器需要 Python 3.10+
且必须是可执行文件。例如 PowerShell：

```powershell
$env:NVIM_JUPYTER_PYTHON = "D:\venvs\nvim-jupyter\Scripts\python.exe"
```

Linux 对应使用 `export NVIM_JUPYTER_PYTHON="$HOME/.venvs/nvim-jupyter/bin/python"`。
默认的专用 host 位于 `~/.local/share/nvim/jupyter/bin/python`（设置了
`XDG_DATA_HOME` 时随之变化），推荐直接通过 `:JupyterSetup` 创建。

计算 kernel 默认从 PATH 中寻找全局 Python，跳过已激活的 venv/Conda 环境和
虚拟环境的 bin/Scripts 目录，不查找项目 `.venv`。全局解释器需要安装 `ipykernel`。
也可单独指定后再运行 `:JupyterSetup`：

```powershell
$env:NVIM_JUPYTER_KERNEL_PYTHON = "C:\Program Files\Python314\python.exe"
```

Linux 可使用 `export NVIM_JUPYTER_KERNEL_PYTHON="$(command -v python3)"`，
请在未激活项目虚拟环境的终端中设置。JDK 路径同样可通过
`export JDTLS_JAVA_HOME=/usr/lib/jvm/java-25-openjdk-amd64` 指定（以本机路径为准）。

可通过 `:checkhealth provider` 和 `:MoltenInfo` 排查环境。`:checkhealth jupytext` 只检查 PATH，
仅在专用 host 中安装 Jupytext 时可能误报缺失。
不同解释器使用独立的 kernel 名称，避免互相覆盖。升级此配置或更换全局 Python
后需运行一次 `:JupyterSetup`。计算 kernel 缺失时会提示设置，不会自动使用隔离
host 环境执行代码；也可使用 `<Space>ji` 手动选择其他 kernel。

Jupyter 快捷键只在 `.ipynb` buffer 中生效：

- `<Space>ji`：选择或初始化 kernel。
- `<Space>jr`：运行当前单元；可视模式下运行选区。
- `<Space>jR`：运行当前单元并移动到下一单元。
- `<Space>ja`：运行全部单元。
- `<Space>jn` / `<Space>jp`：跳到下一 / 上一代码单元。
- `<Space>jo` / `<Space>jh`：进入 / 隐藏输出窗口。
- `<Space>jc`：清除全部 Molten 输出。
- `<Space>jx` / `<Space>jX`：中断 / 重启 kernel。
- `<Space>jv`：使用系统图片查看器打开当前图片输出。
- `<Space>jV`：在 Windows Terminal 中用 Sixel 浮窗预览当前单元的图片输出，需要 `chafa` 在 `PATH` 中。

Windows Terminal 检测到 `chafa` 后，运行单元时只显示文本输出。光标放在已运行的
代码单元内可按 `<Space>jV` 查看图片，多张图时先选图，按 `Esc` 或 `q` 关闭浮窗。
其他环境中图片会在执行结束后自动通过系统查看器弹出，需要桌面环境提供图片查看器。
Notebook buffer 会禁用 Gitsigns、保存时 Prettier 和粘贴后自动
格式化，并跳过 Markdown lint，以免转换后的 Markdown 与磁盘中的 JSON
行号错位或被意外重排。

## GitHub Copilot

Copilot 使用 GitHub 官方的 `copilot.vim` 和插件内置语言服务器，需要 Node.js 22.11+。
Node.js 版本较旧时仅跳过 Copilot，JS/TS LSP、Treesitter 和 runner 继续按原有规则工作。
当前配置为 Copilot 自动启用实验性 SQLite。
首次使用时执行 `:Copilot setup`，根据提示完成 GitHub 授权；可用
`:Copilot status` 检查连接状态。

- `<Space>tc`：全局启用或停用 Copilot。
- `<Space>ta`：启用或停用当前缓冲区的 Copilot。
- `<Space>tp`：打开建议面板。
- `<M-l>` / `<M-w>` / `<M-j>`：接受整条 / 一个单词 / 一行建议。
- `<M-[>` / `<M-]>`：切换上一条 / 下一条建议，`<C-]>` 关闭建议。

## 调试

`<leader>` 是空格键。打开源文件后，在需要暂停的代码行按 `<Space>dd` 设置断点，
再按 `<Space>ds` 启动调试（如出现启动项列表，选择所需配置）。Python 调试当前
文件，Go 可选择调试文件、包或测试；C/C++ 和 Rust 需先编译出带调试符号的
可执行文件，再选择启动项并输入其路径。Java 的专用入口见下节。
可用 `:ToolchainInfo` 检查本机已启用的调试工具。启动时仅加载 nvim-dap 核心；
首次使用调试键或 Java 调试入口时加载 DAP UI、Mason 集成和语言适配器。

- `<Space>ds`：启动或继续；`<Space>dd`：添加或取消断点；`<Space>dD`：设置条件断点。
- `<Space>di` / `<Space>do` / `<Space>dO`：单步进入 / 越过 / 跳出函数。
- `<Space>dr`：打开调试 REPL；`<Space>du`：显示或隐藏调试界面。
- `<Space>dS`：终止调试，并关闭调试界面与 REPL，返回代码编辑界面。
- `<Space>dm` / `<Space>dc`：调试当前 Python 测试方法 / 测试类（检测到 Python 时启用）。
- `<Space>rC`：使用调试符号编译当前 C++ 文件（检测到 C/C++ 工具链时启用）。

## Java 开发

首次启动后执行 `:JavaSetup`（或等待 Mason 自动安装完成），然后重启
Neovim。配置会安装 `jdtls`、Java 调试器和测试扩展，并按 Maven、Gradle
或 Git 项目根目录为每个项目创建独立的 LSP 索引。`jdtls` 自身要求用于
启动它的 Java 为 JDK 25+。配置依次检查 `JDTLS_JAVA_HOME`、`JAVA_HOME`、
PATH 和常见系统安装目录；环境变量指定的 JDK 优先，否则自动选用找到的
最新 JDK。推荐用
`JDTLS_JAVA_HOME` 单独指定启动 jdtls 的 JDK。项目使用的其他 JDK 可通过
`:JdtSetRuntime` 选择。

JDK 版本优先读取 `release` 文件，缺失时异步探测；结果在会话中缓存。
安装或更换 JDK 后运行 `:JavaHealth` 或 `:JavaSetup` 刷新缓存，再重开 Java 文件。

所有语言共用的运行快捷键保持不变：

- `<Space>rr`：优先运行识别到的项目；普通 Java 目录会先用同一 JDK 的 `javac` 编译当前目录的全部 `.java` 文件，再运行当前类（请在含 `main` 的文件中触发）。支持 `package`，并通过源码根目录查找依赖；编译产物存放在临时目录，编译失败时不启动程序。运行前会保存源码根目录内已修改的普通文件。
- `<Space>rf`：运行当前文件（Java 使用 source-file mode）。
- `<Space>rp`：仅运行或构建识别到的项目。
- `<Space>rc`：关闭运行窗口。
- `<Space>rF` / `<Space>rt`：在浮窗 / 标签页中运行当前文件。

Java 专属快捷键：

- `<Space>Jr`：通过 jdtls 运行 main class（多个入口时会要求选择）。
- `<Space>Jt` / `<Space>JT`：运行光标附近的测试 / 当前测试类。
- `<Space>dj`：调试 main class。
- `<Space>dt` / `<Space>dT`：调试光标附近的测试 / 当前测试类。
- `<Space>Jo`：整理 imports。
- `<Space>Ju`：重新载入 Maven/Gradle 项目配置。
- `<Space>Jv`：选择项目 Java runtime。
- `<Space>Jh` / `<Space>Js`：检查环境 / 安装缺少的 Java 工具。

`<leader>r` 是所有语言共用的 runner，不会被 Java buffer-local 映射覆盖；
`<leader>d` 用于调试，`<leader>J` 用于 Java 专属运行和维护操作。代码
格式化继续使用 `<Space>f`，由 `jdtls` 完成。

Java 保留输入、粘贴和保存时自动格式化。针对 `jdtls` 偶发返回错位编辑的
情况，配置使用完整文档同步，并检查格式化结果是否保留源码内容；异常结果
会短暂等待后重试，最多两次，仍异常则拒绝应用。期间继续编辑时，旧结果会
被丢弃。此检查只作用于格式化，不影响重命名、整理 imports 等代码修改操作。

若新机器上尚无 `jdtls` 或 JDK 25，Java 缓冲区不会启动 LSP，但配置仍
保留 `<Space>rf`，找到任意 JDK 11+ 时会回退到单文件运行。`:JavaHealth` 和 `:JavaSetup`
始终可用；后者会显式安装 jdtls、Java 调试器和测试扩展。两个命令都会刷新运行时与工具链缓存，
安装 JDK 后可立即重新检查。
