# Install

External Requirements:

- Neovim 0.12+（使用内置 `vim.pack` 和 `vim.lsp.on_type_formatting`）。
- Basic utils: `git`, `make`, `unzip`, C Compiler (`gcc`), zoxide etc
- [ripgrep](https://github.com/BurntSushi/ripgrep#installation),
  [fd-find](https://github.com/sharkdp/fd#installation)
- [tree-sitter CLI](https://github.com/tree-sitter/tree-sitter/blob/master/crates/cli/README.md#installation)
- Clipboard tool (xclip/xsel/win32yank or other depending on the platform)
- A [Nerd Font](https://www.nerdfonts.com/): optional, provides various icons
    - if you have it set `vim.g.have_nerd_font` in `init.lua` to true
- Language Setup:
    - Java 开发需要 JDK 21 或更新版本来启动 `jdtls`（项目本身仍可使用 JDK 8+）
    - If you want to write Typescript, you need `npm`
    - If you want to write Golang, you will need `go`
    - etc.

```bash
git clone https://github.com/RepentStar/nvim-config.git "%localappdata%\nvim"
```

## 配置结构

`init.lua` 保留 Kickstart 主体。基础选项之后、插件加载之前执行
`require 'custom.options'`，确保缩进、Python host 和 provider 设置及时生效；
其余个人配置由末尾的 `require 'custom'` 统一加载：

- `lua/kickstart/`：Kickstart 自带的示例模块，更新上游时尽量不修改。
- `lua/custom/init.lua`：个人快捷键、自动命令和插件的集中入口，明确控制加载顺序。
- `lua/custom/{options,keymaps,autocmds}.lua`：不依赖具体插件的基础设置。
- `lua/custom/{toolchains,lsp,completion,formatting,treesitter}.lua`：本机工具链探测及从 `init.lua` 挂载的插件配置数据。
- `lua/custom/plugins/`：个人插件及插件专属行为，每个文件负责一个功能域。
- `lua/custom/platform/`：仅特定平台启用的集成，目前包含 Windows 小狼毫切换。

## JavaScript / TypeScript

检测到 Node.js 和 npm 后，配置会通过 Mason 安装并启用 `ts_ls`
（`typescript-language-server`），支持 JS、JSX、TS 和 TSX。
首次安装可执行 `:MasonToolsInstall`，完成后重启 Neovim。

打开源文件后，用 `:checkhealth vim.lsp` 确认 `ts_ls` 已连接。
`grd` 跳转定义，`grr` 查找引用，`grn` 重命名，`K` 查看悬浮文档。
Copilot 单独提供 AI 建议，不负责这些语义功能。
项目可通过 `jsconfig.json` / `tsconfig.json` 配置路径别名、文件范围等解析选项。

## 项目运行

在 Windows 上优先使用 `pwsh`，未安装时回退到 Windows PowerShell。
内置编译命令兼容两者，编译失败时不会运行旧的可执行文件。
`<Space>rr` 会优先识别并运行项目；无法识别项目时，才会运行当前文件。`<Space>rp` 则只运行项目。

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

## 外部依赖

`tree-sitter` 需在 PATH 中可用。配置启动时会由
`lua/custom/toolchains.lua` 探测本机已有的语言运行时或编译器，再只安装对应的
LSP、DAP、formatter、linter、测试扩展及首批 Treesitter parser。例如 PATH 中
没有 `go` 时，不启用或安装 `gopls`、`delve` 和 `nvim-dap-go`；没有 JDK 21
时不安装 Java IDE 组件。可用 `:ToolchainInfo` 查看本机探测结果，用
`:MasonToolsInstall` 手动补齐当前已启用语言的 Mason 工具。

探测结果在一次 Neovim 会话内缓存；安装新工具链后重启 Neovim 即可。若运行时
位于非标准位置，或编辑环境与执行环境分离，推荐在对应机器上设置环境变量，
无需修改仓库文件。例如 PowerShell：

```powershell
$env:NVIM_TOOLCHAINS = "-go,+rust"
```

也可以在加载配置前用 Lua 覆盖判断：

```lua
vim.g.custom_toolchains = { go = false, rust = true }
```

环境变量使用逗号分隔的 `+语言`/`-语言`；Lua 中显式的 `true`/`false` 优先级
更高。未写出的语言仍保持自动判断。当前识别
Lua、C/C++、Go、Java、Node/npm、Python、Rust 和 Shell。StyLua 始终安装，因为
Neovim 配置本身使用 Lua。

Python 格式化固定使用 Black，缺失或运行失败时会报告错误。
Rust 的 rustfmt 使用项目工具链，需通过 `rustup component add rustfmt` 安装。

普通 Python 文件的运行和调试从当前文件目录寻找环境，与 LSP 一样优先使用
已激活环境，再查找项目虚拟环境。Notebook 默认使用全局 Python，规则见下文。

粘贴格式化只记录改动行，超过 5000 行或 1 MiB 的缓冲区自动跳过。
已有内容的 Python 文件在保存时由 Black 格式化；仅向空 Python 缓冲区粘贴时
自动运行 Black。Markdown 保存时继续执行盘古排版。
终端使用 `<Space>tf/th/tv` 打开，`Ctrl-T` 保留原生行为。

## Markdown

Markdown 配置位于 `lua/custom/plugins/markdown.lua`，通过内置 `vim.pack` 安装：

- [render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim)：在终端内实时渲染列表、任务框、表格及代码块背景；各级标题保留原始 `#` 标记；普通模式和插入模式均启用，光标附近显示源码便于编辑。
- [bullets.vim](https://github.com/bullets-vim/bullets.vim)：自动续写列表、调整层级、重排编号和切换任务状态。
- [vim-table-mode](https://github.com/dhruvasagar/vim-table-mode)：创建、编辑及对齐 Markdown 表格。

代码块由已有的 Tree-sitter 按围栏语言名称高亮，例如 `lua`、`python`、`json`。
`markdown`、`markdown_inline` 及本机启用语言的解析器会自动安装；其他语言可用
`:TSInstall typescript` 等命令补齐。无需浏览器或额外预览程序。

以下快捷键仅在 Markdown 缓冲区生效：

| 快捷键 | 功能 |
| --- | --- |
| `<Space>mr` | 切换实时渲染 |
| `<Space>mt` | 切换表格编辑模式，输入 `|` 自动对齐，单独输入 `||` 生成分隔线 |
| `<Space>ma` | 对齐光标所在表格 |
| 可视模式 `<Space>mc` | 将选中的 CSV 转成表格 |
| `<Space>mx` | 切换任务框状态 |
| 普通/可视模式 `<Space>mn` | 重排列表编号 |
| 插入模式 `Enter` / 普通模式 `o` | 续写列表；空列表项再次换行结束列表 |
| 插入模式 `Ctrl-T` / `Ctrl-D` | 降低/提升列表层级 |
| 插入模式 `Ctrl-Enter` | 普通换行（需要终端支持该组合键） |

`Tab` 保留补全/代码片段行为，`<Space>tm` 保留小地图开关。
表格模式默认关闭，用 `<Space>mt` 按需启用。

GFM 表格中，行内代码里的竖线也必须转义，例如单元格源码写成
`` `hour\|region` ``。格式化（保存、粘贴及 `<Space>f`）和 `<Space>ma`
会先自动为表格内完整代码片段的竖线补上转义，再对齐列，供实时渲染正确识别。
表格编辑模式下，在行内代码中输入 `|` 会自动插入 `\|`，不会触发分列对齐；
正文和围栏代码块中的竖线保持原样。已有未转义的表格可先格式化一次。

## Jupyter Notebook

`.ipynb` 文件会通过 Jupytext 以 Markdown 形式显示，保存时再写回合法的
Notebook JSON；已有输出和 metadata 会保留。Quarto/Otter 为 Markdown 中的
Python、R、Julia 和 Bash 代码块提供 LSP，Molten 负责连接 Jupyter kernel
以及执行和保存输出。

首次使用执行 `:JupyterSetup`。该命令通过 `uv` 在
`stdpath('data')/jupyter` 中创建专用 Python host、安装依赖、注册名为
`nvim-python3` 的备用 kernel，并将全局 Python 注册为
`nvim-python-《路径哈希》` 计算 kernel；随后生成 Molten 远程插件清单，完成后重启
Neovim。路径根据操作系统和 Neovim data 目录计算，不包含用户名或系统
Python 的硬编码。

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

计算 kernel 默认从 PATH 中寻找全局 Python，跳过已激活的 venv/Conda 环境和
虚拟环境的 bin/Scripts 目录，不查找项目 `.venv`。全局解释器需要安装 `ipykernel`。
也可单独指定后再运行 `:JupyterSetup`：

```powershell
$env:NVIM_JUPYTER_KERNEL_PYTHON = "C:\Program Files\Python314\python.exe"
```

可通过 `:checkhealth provider`、`:checkhealth jupytext` 和 `:MoltenInfo` 排查环境。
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

Windows 下 `image.nvim` 不支持原生内联图片，因此默认保留文本虚拟输出，图片
通过 `<Space>jv` 打开。若以后改用 WezTerm，可再启用 Molten 的 `wezterm`
图片 provider。Notebook buffer 会禁用 Gitsigns、保存时 Prettier 和粘贴后自动
格式化，并跳过 Markdown lint，以免转换后的 Markdown 与磁盘中的 JSON
行号错位或被意外重排。

## GitHub Copilot

Copilot 使用 GitHub 官方的 `copilot.vim` 和插件内置语言服务器，需要 Node.js。
当前 Node.js 22.11 会为 Copilot 自动启用实验性 SQLite（更新至较新的 Node.js
后该参数仍可兼容）。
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
可用 `:ToolchainInfo` 检查本机已启用的调试工具。

- `<Space>ds`：启动或继续；`<Space>dd`：添加或取消断点；`<Space>dD`：设置条件断点。
- `<Space>di` / `<Space>do` / `<Space>dO`：单步进入 / 越过 / 跳出函数。
- `<Space>dr`：打开调试 REPL；`<Space>du`：显示或隐藏调试界面。
- `<Space>dS`：终止调试，并关闭调试界面与 REPL，返回代码编辑界面。

## Java 开发

首次启动后执行 `:JavaSetup`（或等待 Mason 自动安装完成），然后重启
Neovim。配置会安装 `jdtls`、Java 调试器和测试扩展，并按 Maven、Gradle
或 Git 项目根目录为每个项目创建独立的 LSP 索引。`jdtls` 自身要求用于
启动它的 Java 为 JDK 21+。配置依次检查 `JDTLS_JAVA_HOME`、`JAVA_HOME`、
PATH 和常见系统安装目录；环境变量指定的 JDK 优先，否则自动选用找到的
最新 JDK。推荐用
`JDTLS_JAVA_HOME` 单独指定启动 jdtls 的 JDK。项目使用的其他 JDK 可通过
`:JdtSetRuntime` 选择。

JDK 版本优先读取 `release` 文件，缺失时异步探测；结果在会话中缓存。
安装或更换 JDK 后运行 `:JavaHealth` 或 `:JavaSetup` 刷新缓存，再重开 Java 文件。

所有语言共用的运行快捷键保持不变：

- `<Space>rr`：按通用 runner 规则运行项目或当前文件。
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

若新机器上尚无 `jdtls` 或 JDK 21，Java 缓冲区不会启动 LSP，但配置仍
保留 `<Space>rf`，找到任意 JDK 11+ 时会回退到单文件运行。完全找不到
Java 时会显示安装及环境变量提示；可随时运行 `:JavaHealth` 重新检查。
