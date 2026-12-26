# AGENTS.md

本仓库是个人跨设备 Neovim 配置（基于 `kickstart.nvim` 与 Neovim 内置 `vim.pack`，主力环境为 Windows，兼容 Linux/macOS）。所有参与维护的 Agent 按以下原则和规格工作。

## 1. 核心原则与理念

1. **尊重上游边界**
   - 保持 `init.lua` 和 `lua/kickstart/**` 的上游结构、注释与既有 `custom` 挂载点，便于执行 `git merge upstream/master`。
   - 新增功能、行为覆盖与平台适配统一放在 `lua/custom/` 中实现；仅在上游变更挂载方式时同步调整 `init.lua`。
2. **轻量与内置优先**
   - 优先使用 Neovim 原生能力（`vim.pack`、`vim.lsp.config/enable`、`nvim.undotree`、`vim.ui.clipboard.osc52`）与已安装的 `mini.nvim` 模块。
   - 启动期只加载核心基础能力；其余插件按 `BufReadPost`/`BufNewFile`、`InsertEnter`、`FileType`、按键或用户命令懒加载，并确保首次触发即对当前缓冲区生效（含必要的 `ftplugin` 补载或刷新）。
   - 引入新插件前核验官方或活跃可信仓库，确认具备明确增量价值；移除插件时通过 `vim.pack.del` 清理磁盘与 `nvim-pack-lock.json`。
3. **跨设备兼容与零硬编码**
   - 保持 Windows（PowerShell / Windows Terminal）与 Linux/macOS（POSIX Shell）开箱可用。
   - 禁止提交本机绝对路径或特定机器环境假设；语言工具链的启停、LSP、DAP、formatter、linter 与首批 Treesitter parser 统一收口到 `lua/custom/toolchains.lua` 自动探测。
   - 机器级差异通过 `NVIM_TOOLCHAINS`、`vim.g.custom_toolchains` 或环境变量（如 `JDTLS_JAVA_HOME`、`NVIM_JUPYTER_PYTHON`）覆写。
   - 平台专属逻辑隔离在 `lua/custom/platform/`（Shell、Rime/Weasel、Qoder 等）。
4. **简洁、显式与根因导向**
   - 在 `lua/custom/init.lua` 显式列出个人插件模块的加载顺序，避免依赖目录遍历顺序。
   - 排障先复现条件并做控制变量定位根因，再编写最小、清晰、可维护的修复；优先调用插件公开 API。
   - 避免引入重复绑定或键位冲突，键位分组与 `lua/custom/which_key.lua` 及各模块 `which-key.add` 保持一致。
5. **测试兜底与文档同步**
   - 改动行为、修复边界问题或新增平台分支时，同步补充或更新 `tests/` 回归测试。
   - 变更快捷键、外部依赖、插件选型或加载时机时，同步更新 `CUSTOM.md`。

## 2. 目录结构与职责边界

| 路径 | 职责 |
|---|---|
| `init.lua` | Kickstart 上游主体与固定 `custom` 挂载点 |
| `lua/kickstart/` | 上游示例插件与健康检查模块 |
| `lua/custom/init.lua` | 个人配置入口，显式控制模块顺序与工具链条件 |
| `lua/custom/{options,keymaps,autocmds,clipboard}.lua` | 基础选项、通用键位、自动命令与 SSH OSC 52 剪贴板 |
| `lua/custom/{toolchains,tools,lsp,lsp_attach,completion,formatting,treesitter}.lua` | 工具链探测、LSP、补全、格式化与 Treesitter 策略 |
| `lua/custom/{gitsigns,which_key,hex,compiler,java*,markdown,notebook,telescope,util}.lua` | 独立子系统与共享辅助模块 |
| `lua/custom/plugins/*.lua` | 按功能域拆分的插件声明、懒加载入口、键位与自动命令 |
| `lua/custom/platform/*.lua` | Windows / POSIX Shell、Weasel Rime、Qoder 平台适配 |
| `tests/` | 独立单元测试、全配置冒烟测试与嵌入式 UI 回归测试 |
| `nvim-pack-lock.json` | `vim.pack` 插件版本锁文件，插件变更后一并提交 |
| `CUSTOM.md` | 面向用户的配置、快捷键、依赖与合并指南 |

## 3. 个人行为约定（改动前先核对）

- **Leader 与导航**：`<Space>` 为 Leader；`f` 全局绑定为 `flash.jump()`（`flash` 的 `char` 模式排除 `'f'`）；`s` 前缀留给 `mini.surround`。
- **补全**：`blink.cmp` 采用 `super-tab` 预设（`Tab` 确认，`<Up>`/`<Down>`/`<C-j>`/`<C-k>` 选词，命令行模式继承），搭配 `LuaSnip` 与 `InsertEnter` 懒加载的 `friendly-snippets`。
- **黑洞寄存器边界**：`lua/custom/keymaps.lua` 中无剪贴板覆盖映射刻意限定为 `n/x` 模式的 `d`/`c` 与 `n` 模式的 `D`/`C`/`cc`/`S`；保留 `x`/`X` 与 Visual `D`/`C`/`S`/`p` 的原生寄存器行为，用户明确要求前保持此边界不变。
- **持久化清洗宏**：`@l`/`@d`/`@m`/`@s` 以字符模式 `'c'` 写入，并在 `VimEnter` 重设以防被 ShaDa 覆盖。
- **文件管理与检索**：日常文件管理为懒加载的 `yazi.nvim`（`<leader>y`/`<leader>Y`），`neo-tree` 在编辑目录（如 `nvim .`、`:edit <dir>`）或按 `\` 时按需加载；项目查找替换使用仅依赖 `rg` 的 `grug-far.nvim`（`<leader>sR`）。
- **中文写作与 Notebook 隔离**：
  - Windows 下 `lua/custom/platform/rime.lua` 在离开插入模式、启动和聚焦回普通模式时自动切 Weasel 到 ASCII。
  - Markdown 保存前由 `pangu.vim` 在隔离 scratch buffer 中规范化正文，跳过代码块、行内代码、链接、反斜杠与 `.ipynb`；内容无变动时跳过写回。
  - 视图持久化（`mkview`/`loadview`）跳过 `gitcommit`/`gitrebase`/`hgcommit`/`svn`、Git 提交路径、`.codex/editor/`、`qoder-cli-edit-` 与系统临时目录。
  - `.ipynb` 经 Jupytext 映射为 Markdown 视图时，统一在 gitsigns、conform、paste-format、markdownlint 与 Pangu 中排除。

## 4. 代码规范与验证命令

本仓库 Lua 格式由根目录 `.stylua.toml` 控制（2 空格缩进、单引号优先、列宽 160、LF 行尾）。提交或收尾前执行以下检查：

### 格式检查

```powershell
# PATH 中已有 stylua 时：
stylua --check .

# Windows 外部终端兜底使用 Mason 安装的 StyLua：
& "$env:LOCALAPPDATA\nvim-data\mason\bin\stylua.cmd" --check .
```

### 运行测试

按改动范围运行对应单测，涉及启动、插件或公共基础设施变更时运行全套验证：

```powershell
# 1. 单个独立回归测试（查看测试文件首行命令）
nvim --headless -u NONE -i NONE -n -l tests/config_regressions.lua
nvim --headless -u NONE -i NONE -n -l tests/toolchains.lua
nvim --headless -u NONE -i NONE -n -l tests/history.lua

# 2. 全配置冒烟与 LSP 事件测试
nvim --headless -i NONE -n -c "luafile tests/plugin_smoke.lua" +qa!
nvim --headless -i NONE -n -c "luafile tests/lsp_events.lua" +qa!

# 3. 嵌入式 UI 历史位置与中键块选回归（需要含 msgpack 的 Python，可用 Neovim Jupyter 环境）
& "$env:LOCALAPPDATA\nvim-data\jupyter\Scripts\python.exe" tests/history_ui.py
& "$env:LOCALAPPDATA\nvim-data\jupyter\Scripts\python.exe" tests/mouse_ui.py
```

Linux/POSIX CI（`.github/workflows/linux.yml`）覆盖的跨平台用例集也需保持在无 Windows 依赖环境下全绿。

### 健康检查与启动回归

```powershell
# 启动耗时基线
$st = Join-Path $env:TEMP 'nvim_st.log'
nvim --headless --startuptime $st +qa!
Select-String -Path $st -Pattern 'NVIM STARTED'
Remove-Item $st -Force
```

在 Neovim 内或 headless 下执行 `:checkhealth kickstart conform which-key`，确认无键位重叠、重复映射或异常告警。

## 5. Git 与工作区卫生

- 提交信息采用简明约定式前缀（如 `fix(scope): ...`、`feat(scope): ...`、`refactor(scope): ...`）。
- 仅在用户明确要求时推送远端（`git push`）。
- 临时脚本、调研缓存与日志放在系统临时目录，避免残留在配置根目录。
