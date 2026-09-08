-- code_runner.nvim：单文件 / 项目一键运行

local gh = require('custom.util').gh
local get_python_path = require('custom.util').get_python_path
local java_runtime = require 'custom.java'
local is_win = vim.fn.has 'win32' == 1

vim.pack.add { gh 'CRAG666/code_runner.nvim' }

-- 运行前写入所有已修改的文件，确保项目内跨文件改动也参与本次执行。
local function save_all() vim.cmd.wall() end

-- runner 命令里需要带引号（Windows 路径可能含空格），且 -u 走非缓冲输出
local function runner_python()
  local py = get_python_path(require('custom.util').buffer_dir())
  if not py then return 'python -u' end
  if is_win then return ("& '%s' -u"):format(py:gsub("'", "''")) end
  return vim.fn.shellescape(py) .. ' -u'
end

local function runner_java()
  local runtime = java_runtime.find_runtime(11)
  if not runtime then return 'java' end
  if is_win then return ('& "%s"'):format(runtime.executable:gsub('"', '`"')) end
  return vim.fn.shellescape(runtime.executable)
end

-- Windows 没有 /tmp，用 TEMP；Unix 用 /tmp
local tmp = is_win and (vim.env.TEMP or vim.env.TMP or '.') or '/tmp'
-- 路径分隔：code_runner 变量里用 $dir，shell 由 pwsh/cmd 解释
local exe_suffix = is_win and '.exe' or ''

-- PowerShell 对带空格的绝对路径需要 "& 'path'" 才会将其作为命令执行。
-- 编译后的文件也可能位于含空格的 TEMP 目录，故 C/C++/Rust 一并处理。
local function ps_quote(value) return "'" .. value:gsub("'", "''") .. "'" end

local function runner_compiled(compiler, flags)
  return function()
    local file = vim.fn.expand '%:p'
    local dir = vim.fn.fnamemodify(file, ':h')
    local output = vim.fs.joinpath(tmp, vim.fn.fnamemodify(file, ':t:r') .. exe_suffix)
    local extra = flags ~= '' and (' ' .. flags) or ''

    -- code_runner 会给不含变量的命令自动追加源文件参数。将 $file 放入
    -- PowerShell 注释可阻止该行为，同时不把源文件误传给编译后的程序。
    return ('Set-Location -LiteralPath %s -ErrorAction Stop; & %s %s%s -o %s; if ($LASTEXITCODE -eq 0) { & %s } # $file'):format(
      ps_quote(dir),
      ps_quote(compiler),
      ps_quote(file),
      extra,
      ps_quote(output),
      ps_quote(output)
    )
  end
end

-- 项目运行：优先读取项目根目录中的 .nvim-run.json，再识别常见项目标志。
-- 例：{ "command": "cargo run --release" }
-- CMake/Make 没有统一的可执行文件名，因此自动命令只负责构建；若要构建
-- 后运行，请在 .nvim-run.json 中提供完整 command。
local project_markers = { '.nvim-run.json', 'Cargo.toml', 'go.mod', 'CMakeLists.txt', 'Makefile', 'makefile' }

local function project_command(root, marker)
  if marker == '.nvim-run.json' then
    local ok, config = pcall(vim.json.decode, table.concat(vim.fn.readfile(vim.fs.joinpath(root, marker)), '\n'))
    if not ok or type(config) ~= 'table' or type(config.command) ~= 'string' or config.command == '' then
      vim.notify('.nvim-run.json 必须包含非空的 "command" 字符串', vim.log.levels.ERROR)
      return nil
    end
    return config.command
  end

  local commands = {
    ['Cargo.toml'] = 'cargo run',
    ['go.mod'] = 'go run .',
    ['CMakeLists.txt'] = is_win and 'cmake -S . -B build; if ($LASTEXITCODE -eq 0) { cmake --build build }' or 'cmake -S . -B build && cmake --build build',
    Makefile = 'make',
    makefile = 'make',
  }
  return commands[marker]
end

local function run_project()
  local path = vim.api.nvim_buf_get_name(0)
  local start_dir = path ~= '' and vim.fs.dirname(path) or vim.fn.getcwd()
  local marker_path = vim.fs.find(project_markers, { path = start_dir, upward = true, type = 'file' })[1]
  if not marker_path then return false end

  save_all()
  local root = vim.fs.dirname(marker_path)
  local marker = vim.fs.basename(marker_path)
  local command = project_command(root, marker)
  if not command then return true end

  local cd = is_win and ('Set-Location -LiteralPath %s -ErrorAction Stop; '):format(ps_quote(root)) or ('cd %s && '):format(vim.fn.shellescape(root))
  require('toggleterm').exec(cd .. command)
  return true
end

require('code_runner').setup {
  mode = 'toggleterm',
  focus = true,
  startinsert = true,
  term = {
    position = 'bot',
    size = 15,
  },
  float = {
    border = 'curved', -- 与 toggleterm float_opts 风格一致
  },
  -- 保存所有文件后再跑，避免项目依赖读到其他缓冲区中的旧内容
  before_run_filetype = save_all,
  filetype = {
    -- Python：走 venv
    python = runner_python,

    -- Lua（配置/小脚本）
    lua = 'nvim -l',

    -- Shell
    sh = 'bash',
    bash = 'bash',
    zsh = 'zsh',
    ps1 = is_win and (vim.o.shell .. ' -NoProfile -File') or 'pwsh -File',

    -- C / C++（单文件）
    c = is_win and runner_compiled('gcc', '') or {
      'cd $dir &&',
      ('gcc $fileName -o %s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },
    cpp = is_win and runner_compiled('g++', '-std=c++17 -O2') or {
      'cd $dir &&',
      ('g++ $fileName -std=c++17 -O2 -o %s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },

    -- Go
    go = 'go run',

    -- Java 11+ source-file mode（完整项目可由 jdtls 的 <leader>Jr 运行）
    java = runner_java,

    -- JS / TS
    javascript = 'node',
    typescript = 'npx tsx', -- 或 deno run / ts-node，按你环境改

    -- Rust 单文件
    rust = is_win and runner_compiled('rustc', '') or {
      'cd $dir &&',
      'rustc $fileName -o',
      ('%s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },
  },

  -- 项目级：路径用 Lua pattern，目录末尾写 /.- ；- . 等要 % 转义
  project = {
    -- 示例：某个 ML 项目用 uv run
    -- [ [[D:/work/my%-train/.-]] ] = {
    --   name = 'train',
    --   description = 'uv run train',
    --   command = 'uv run python train.py',
    -- },
    -- 示例：CMake 构建目录
    -- [ [[~/proj/foo/.-]] ] = {
    --   name = 'foo-build',
    --   command = 'cmake --build build && ./build/main',
    -- },
  },
}

-- 键位：leader=Space，与 which-key 的 <leader>r 分组对齐
-- 注意：不要占用已有的 <leader>t*（终端）和 LSP gr*
vim.keymap.set('n', '<leader>rr', function()
  if not run_project() then vim.cmd.RunFile() end
end, { desc = '[R]un code (project/file)' })
vim.keymap.set('n', '<leader>rf', '<cmd>RunFile<CR>', { desc = '[R]un [F]ile' })
vim.keymap.set('n', '<leader>rp', function()
  if not run_project() then vim.notify('未找到项目标志文件或 .nvim-run.json', vim.log.levels.WARN) end
end, { desc = '[R]un [P]roject' })
vim.keymap.set('n', '<leader>rc', function()
  local terminal = require('toggleterm.terminal').get(1)
  if terminal and terminal:is_open() then terminal:close() end
  vim.cmd.RunClose()
end, { desc = '[R]un [C]lose' })
vim.keymap.set('n', '<leader>rF', '<cmd>RunFile float<CR>', { desc = '[R]un file [F]loat' })
vim.keymap.set('n', '<leader>rt', '<cmd>RunFile tab<CR>', { desc = '[R]un file [T]ab' })

pcall(function() require('which-key').add { { '<leader>r', group = '[R]un' } } end)
