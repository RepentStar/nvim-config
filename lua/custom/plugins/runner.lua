-- code_runner.nvim：单文件 / 项目一键运行

local gh = require('custom.util').gh
local get_python_path = require('custom.util').get_python_path
local java_runtime = require 'custom.java'
local compiler = require 'custom.compiler'
local is_win = vim.fn.has 'win32' == 1

local M = {}
local initialized = false
local command_names = { 'RunCode', 'RunFile', 'RunProject', 'RunClose', 'CRFiletype', 'CRProjects' }

local function save_buffer(buf)
  if vim.bo[buf].modified then vim.api.nvim_buf_call(buf, function() vim.cmd.write() end) end
end

local function save_current()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= '' or vim.api.nvim_buf_get_name(buf) == '' then error '运行单文件前请先将当前缓冲区保存为文件' end
  save_buffer(buf)
end

local function normalized_path(path)
  path = vim.fs.normalize(vim.uv.fs_realpath(path) or path):gsub('/+$', '')
  return is_win and path:lower() or path
end

-- 项目运行只保存根目录内的普通文件；其他项目和无名缓冲区不参与。
local function save_project(root)
  local prefix = normalized_path(root) .. '/'
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == '' and vim.bo[buf].modified then
      local name = vim.api.nvim_buf_get_name(buf)
      if name ~= '' and normalized_path(name):sub(1, #prefix) == prefix then save_buffer(buf) end
    end
  end
end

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

-- MATLAB -batch 会忽略交互式 pause，等待可见 figure 关闭后再退出。
local function runner_matlab()
  local stmt = ("run('%s')"):format(vim.fs.normalize(vim.fn.expand '%:p'):gsub("'", "''"))
  local figures = "findall(groot, 'Type', 'figure', 'Visible', 'on')"
  stmt = ('%s; nvim_runner_figures = %s; while ~isempty(nvim_runner_figures); waitfor(nvim_runner_figures(1)); nvim_runner_figures = %s; end'):format(
    stmt,
    figures,
    figures
  )
  -- MATLAB 与 PowerShell 字符串都以双写单引号转义，逐层各转一次。
  if is_win then return ("matlab -batch '%s' # $file"):format(stmt:gsub("'", "''")) end
  return ('matlab -batch %s # $end'):format(vim.fn.shellescape(stmt))
end

local exe_suffix = is_win and '.exe' or ''

-- PowerShell 对带空格的绝对路径需要 "& 'path'" 才会将其作为命令执行。
-- 编译后的文件也可能位于含空格的 TEMP 目录，故 C/C++/Rust 一并处理。
local function ps_quote(value) return "'" .. value:gsub("'", "''") .. "'" end

local function runner_compiled(language)
  return function()
    local file = vim.fn.expand '%:p'
    local dir = vim.fn.fnamemodify(file, ':h')
    -- Respect TMPDIR/TEMP and avoid collisions between projects with the same
    -- source filename. Neovim removes its temporary directory on exit.
    local output = vim.fn.tempname() .. exe_suffix
    local command
    if language == 'rust' then
      command = { 'rustc', file, '--crate-name', 'nvim_runner', '-o', output }
    else
      command = compiler.command(language, file, output, false)
      if not command then error('No C/C++ compiler found for ' .. language) end
    end

    local quote = is_win and ps_quote or vim.fn.shellescape
    local rendered = { quote(command[1]) }
    for index = 2, #command do
      rendered[#rendered + 1] = quote(command[index])
    end
    local compile = table.concat(rendered, ' ')

    if not is_win then
      -- The marker stops code_runner from appending the source file as an argument.
      return ('cd %s && %s && %s # $end'):format(quote(dir), compile, quote(output))
    end

    return ('Set-Location -LiteralPath %s -ErrorAction Stop; & %s; if ($LASTEXITCODE -eq 0) { & %s } # $file'):format(ps_quote(dir), compile, ps_quote(output))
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
  local marker_path = vim.fs.find(project_markers, { path = start_dir, upward = true, type = 'file', follow = true })[1]
  if not marker_path then return false end

  local root = vim.fs.dirname(marker_path)
  save_project(root)
  local marker = vim.fs.basename(marker_path)
  local command = project_command(root, marker)
  if not command then return true end

  local cd = is_win and ('Set-Location -LiteralPath %s -ErrorAction Stop; '):format(ps_quote(root)) or ('cd %s && '):format(vim.fn.shellescape(root))
  require('toggleterm').exec(cd .. command)
  return true
end

function M.setup()
  if initialized then return end
  require('custom.plugins.terminal').setup()
  for _, name in ipairs(command_names) do
    pcall(vim.api.nvim_del_user_command, name)
  end
  vim.pack.add { gh 'CRAG666/code_runner.nvim' }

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
    before_run_filetype = save_current,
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
      c = runner_compiled 'c',
      cpp = runner_compiled 'cpp',

      -- Go
      go = 'go run',

      -- Java 11+ source-file mode（完整项目可由 jdtls 的 <leader>Jr 运行）
      java = runner_java,

      -- MATLAB（整文件运行，冷启动进程，figure 窗口正常弹出）
      matlab = runner_matlab,

      -- JS / TS
      javascript = 'node',
      typescript = 'npx tsx', -- 或 deno run / ts-node，按你环境改

      -- Rust 单文件
      rust = runner_compiled 'rust',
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
  initialized = true
end

-- 键位：leader=Space，与 which-key 的 <leader>r 分组对齐
-- 注意：不要占用已有的 <leader>t*（终端）和 LSP gr*
vim.keymap.set('n', '<leader>rr', function()
  M.setup()
  if run_project() then return end
  if vim.bo.filetype == 'java' then
    save_current()
    local command, root = require('custom.java_runner').command(vim.api.nvim_buf_get_name(0))
    save_project(root)
    require('toggleterm').exec(command)
    return
  end
  vim.cmd.RunFile()
end, { desc = '[R]un code (project/file)' })
vim.keymap.set('n', '<leader>rf', '<cmd>RunFile<CR>', { desc = '[R]un [F]ile' })
vim.keymap.set('n', '<leader>rp', function()
  M.setup()
  if not run_project() then vim.notify('未找到项目标志文件或 .nvim-run.json', vim.log.levels.WARN) end
end, { desc = '[R]un [P]roject' })
vim.keymap.set('n', '<leader>rc', function()
  M.setup()
  local terminal = require('toggleterm.terminal').get(1)
  if terminal and terminal:is_open() then terminal:close() end
  vim.cmd.RunClose()
end, { desc = '[R]un [C]lose' })
vim.keymap.set('n', '<leader>rF', '<cmd>RunFile float<CR>', { desc = '[R]un file [F]loat' })
vim.keymap.set('n', '<leader>rt', '<cmd>RunFile tab<CR>', { desc = '[R]un file [T]ab' })

for _, name in ipairs(command_names) do
  vim.api.nvim_create_user_command(name, function(opts)
    M.setup()
    vim.cmd { cmd = name, args = opts.fargs }
  end, { nargs = '*', force = true, desc = name .. ' (lazy)' })
end

return M
