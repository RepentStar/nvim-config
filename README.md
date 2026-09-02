# Install

External Requirements:

- Basic utils: `git`, `make`, `unzip`, C Compiler (`gcc`), zoxide etc
- [ripgrep](https://github.com/BurntSushi/ripgrep#installation),
  [fd-find](https://github.com/sharkdp/fd#installation)
- [tree-sitter CLI](https://github.com/tree-sitter/tree-sitter/blob/master/crates/cli/README.md#installation)
- Clipboard tool (xclip/xsel/win32yank or other depending on the platform)
- A [Nerd Font](https://www.nerdfonts.com/): optional, provides various icons
    - if you have it set `vim.g.have_nerd_font` in `init.lua` to true
- Language Setup:
    - If you want to write Typescript, you need `npm`
    - If you want to write Golang, you will need `go`
    - etc.

```bash
git clone https://github.com/RepentStar/nvim-config.git "%localappdata%\nvim"
```

## 项目运行

在 Windows 上本配置使用 `pwsh`。`<Space>rr` 会优先识别并运行项目；无法识别项目时，才会运行当前文件。`<Space>rp` 则只运行项目。

以下项目可自动识别：

- `Cargo.toml`：执行 `cargo run`。
- `go.mod`：执行 `go run .`。
- `CMakeLists.txt`：执行 `cmake -S . -B build && cmake --build build`。
- `Makefile` 或 `makefile`：执行 `make`。

其中 CMake 和 Makefile 只定义了构建方式，无法可靠推断生成的可执行文件名称与运行参数。因此，任何需要“构建后运行”、传参、选择构建目录或自定义启动方式的项目，都需要在**项目根目录**创建 `.nvim-run.json`，并提供 PowerShell 命令。例如：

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

## 外部依赖

`tree-sitter`、`npm`、`python` ...
