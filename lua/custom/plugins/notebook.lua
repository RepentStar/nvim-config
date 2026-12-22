-- Jupyter notebooks: jupytext conversion, Quarto cell semantics and Molten execution.

local gh = require('custom.util').gh
local notebook_runtime = require 'custom.notebook'
local M = {}
local commands
local initializing = false
local jupytext_ready = false
local sync_patterns = { '*.md', '*.py', '*.jl', '*.R', '*.Rmd', '*.qmd' }

-- :UpdateRemotePlugins scans the runtime path even before the first notebook.
vim.pack.add { gh 'benlubas/molten-nvim' }

local function initialize()
  require('custom.plugins.markdown').setup()

  local image_preview_enabled = vim.fn.exists ':MarkdownImagePreview' == 2
  local is_win = vim.fn.has 'win32' == 1
  local host_python = vim.g.python3_host_prog
  local default_env = vim.fs.joinpath(vim.fn.stdpath 'data', 'jupyter')
  local default_python = vim.fs.joinpath(default_env, is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
  local sibling_jupytext = host_python and vim.fs.joinpath(vim.fs.dirname(host_python), is_win and 'jupytext.exe' or 'jupytext') or ''
  local jupytext = vim.fn.executable(sibling_jupytext) == 1 and sibling_jupytext or vim.fn.exepath 'jupytext'
  local jupytext_available = jupytext ~= ''
  local missing_jupytext_notified = false
  local invalid_notebook_notified = {}

  local function valid_notebook_file(path)
    local stat = vim.uv.fs_stat(path)
    if not stat then return true end -- Let Jupytext create a new notebook from its template.
    if stat.type ~= 'file' or stat.size == 0 then return false end
    local ok, lines = pcall(vim.fn.readfile, path)
    if not ok then return false end
    local decoded_ok, notebook = pcall(vim.json.decode, table.concat(lines, '\n'))
    return decoded_ok and type(notebook) == 'table' and type(notebook.cells) == 'table' and notebook.nbformat ~= nil
  end

  local function notify_missing_jupytext()
    if jupytext_available or missing_jupytext_notified then return end
    missing_jupytext_notified = true
    vim.schedule(
      function()
        vim.notify(
          '未找到 jupytext，Notebook 暂以 JSON 打开。安装 uv 后执行 :JupyterSetup，再重启 Neovim。',
          vim.log.levels.WARN,
          { title = 'Jupyter Notebook' }
        )
      end
    )
  end

  local function notify_invalid_notebook(path)
    if invalid_notebook_notified[path] then return end
    invalid_notebook_notified[path] = true
    vim.schedule(
      function()
        vim.notify(
          '该文件为空或不是有效的 Notebook JSON，已跳过 Jupytext 转换：' .. path,
          vim.log.levels.WARN,
          { title = 'Jupyter Notebook' }
        )
      end
    )
  end

  -- Python otherwise follows the active Windows code page. Jupytext can then
  -- decode a valid UTF-8 notebook with surrogate escapes and fail while checking
  -- its signature. Keep the child process deterministic without hardcoding a
  -- locale or changing Unix environments.
  if is_win and not vim.env.PYTHONUTF8 then vim.env.PYTHONUTF8 = '1' end

  vim.g.molten_auto_open_output = false
  vim.g.molten_auto_image_popup = not image_preview_enabled
  vim.g.molten_image_provider = 'none'
  vim.g.molten_output_show_more = true
  vim.g.molten_output_virt_lines = true
  vim.g.molten_output_win_border = 'rounded'
  vim.g.molten_use_border_highlights = true
  vim.g.molten_virt_lines_off_by_1 = true
  vim.g.molten_virt_text_max_lines = 20
  vim.g.molten_virt_text_output = true
  vim.g.molten_wrap_output = true

  vim.pack.add {
    { src = gh 'goerz/jupytext.nvim', version = vim.version.range '0.2.*' },
    gh 'jmbuhr/otter.nvim',
    gh 'quarto-dev/quarto-nvim',
  }

  -- Do not register the plugin's BufReadCmd until its executable exists. This
  -- keeps first-run setup from becoming an ENOENT startup error.
  if jupytext_available and not jupytext_ready then
    local jupytext_plugin = require 'jupytext'
    jupytext_plugin.setup {
      jupytext = jupytext,
      format = 'markdown',
      update = true,
      autosync = true,
      sync_patterns = sync_patterns,
      -- Molten exports outputs in BufWritePost, after the updated notebook exists.
      async_write = false,
    }

    -- jupytext.nvim sends existing empty/malformed files to nbformat, which
    -- prints a Python traceback. Wrap its reader so invalid files stay readable
    -- as JSON and receive one concise warning instead.
    for _, autocmd in ipairs(vim.api.nvim_get_autocmds { group = 'JupytextPlugin', event = 'BufReadCmd' }) do
      local original_callback = autocmd.callback
      vim.api.nvim_del_autocmd(autocmd.id)
      vim.api.nvim_create_autocmd('BufReadCmd', {
        group = 'JupytextPlugin',
        pattern = '*.ipynb',
        desc = 'Safely convert valid .ipynb files through Jupytext',
        callback = function(args)
          if args.file:find '^.+://' or valid_notebook_file(args.file) then return original_callback(args) end
          local ok, lines = pcall(vim.fn.readfile, args.file)
          vim.api.nvim_buf_set_lines(args.buf, 0, -1, false, ok and #lines > 0 and lines or { '' })
          vim.bo[args.buf].filetype = 'json'
          vim.bo[args.buf].modified = false
          vim.cmd.doautocmd { args = { 'BufReadPost', args.file }, mods = { emsg_silent = true } }
        end,
      })
    end

    -- Jupytext's temporary-file basename parser only recognizes forward slashes.
    if is_win and jupytext_plugin.write_notebook then
      local write_notebook = jupytext_plugin.write_notebook
      jupytext_plugin.write_notebook = function(path, ...) return write_notebook(vim.fs.normalize(path), ...) end
    end
    -- Retrying Quarto must not configure Jupytext or wrap its writer twice.
    jupytext_ready = true
  end

  require('quarto').setup {
    closePreviewOnExit = true,
    lspFeatures = {
      enabled = true,
      chunks = 'all',
      languages = { 'python', 'r', 'julia', 'bash' },
      diagnostics = {
        enabled = true,
        triggers = { 'BufWritePost' },
      },
      completion = { enabled = true },
    },
    codeRunner = {
      enabled = true,
      default_method = 'molten',
      never_run = { 'yaml' },
    },
  }

  local group = vim.api.nvim_create_augroup('custom-jupyter-notebook', { clear = true })

  local function is_notebook(buf) return vim.api.nvim_buf_get_name(buf):match '%.ipynb$' ~= nil end

  local function empty_notebook(buf)
    if not vim.api.nvim_buf_is_loaded(buf) or not is_notebook(buf) then return false end
    local path = vim.api.nvim_buf_get_name(buf)
    if path:find '^.+://' or not vim.bo[buf].modifiable or vim.bo[buf].readonly then return false end
    if table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n'):find '%S' then return false end
    local stat = vim.uv.fs_stat(path)
    if not stat then return true end
    if stat.type ~= 'file' then return false end
    local ok, lines = pcall(vim.fn.readfile, path)
    return ok and not table.concat(lines, '\n'):find '%S'
  end

  local function create_notebook(buf)
    if not empty_notebook(buf) then
      vim.notify('只能初始化可写的空 .ipynb 文件，已有内容不会被覆盖', vim.log.levels.WARN)
      return
    end
    local path = vim.api.nvim_buf_get_name(buf)
    local lines = {
      '{',
      '  "cells": [],',
      '  "metadata": {',
      '    "kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},',
      '    "language_info": {"name": "python"}',
      '  },',
      '  "nbformat": 4,',
      '  "nbformat_minor": 5',
      '}',
    }
    local ok, err = pcall(vim.fn.writefile, lines, path)
    if not ok then
      vim.notify('Notebook 初始化失败：' .. tostring(err), vim.log.levels.ERROR)
      return
    end
    vim.api.nvim_buf_call(buf, function()
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
      vim.bo[buf].filetype = 'json'
      vim.bo[buf].modified = false
      vim.cmd.edit()
    end)
  end

  local function prompt_empty_notebook(buf)
    if not empty_notebook(buf) then return false end
    if vim.b[buf].jupyter_init_prompted then return true end
    vim.b[buf].jupyter_init_prompted = true
    local path = vim.api.nvim_buf_get_name(buf)
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_name(buf) ~= path then return end
      if not empty_notebook(buf) then return end
      if vim.fn.confirm('空 Notebook，是否初始化？\n' .. path, '&y\n&n', 2) == 1 then create_notebook(buf) end
    end)
    return true
  end

  local function recover_json_notebook(buf)
    if not is_notebook(buf) or (vim.bo[buf].filetype ~= '' and vim.bo[buf].filetype ~= 'json') or vim.bo[buf].modified then return false end
    local path = vim.api.nvim_buf_get_name(buf)
    if not valid_notebook_file(path) then
      vim.bo[buf].filetype = 'json'
      notify_invalid_notebook(path)
      return true
    end
    vim.api.nvim_buf_call(buf, function()
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '' })
      vim.api.nvim_exec_autocmds('BufReadCmd', { buffer = buf, modeline = false })
    end)
    return true
  end

  local function notebook_kernel(path)
    local ok, lines = pcall(vim.fn.readfile, path)
    if not ok then return nil end
    local decoded_ok, notebook = pcall(vim.json.decode, table.concat(lines, '\n'))
    if not decoded_ok then return nil end
    return notebook.metadata and notebook.metadata.kernelspec and notebook.metadata.kernelspec.name or nil
  end

  -- Remote functions are registered lazily: exists('*MoltenAvailableKernels') is
  -- still zero until the first call, even though the Molten commands are ready.
  local function molten_ready() return vim.fn.exists ':MoltenInit' == 2 end

  local function finish_setup(python)
    vim.g.python3_host_prog = python
    local ok, err = pcall(vim.cmd.UpdateRemotePlugins)
    if not ok then
      vim.notify('Python 环境已安装，但 Molten 注册失败；重启后执行 :UpdateRemotePlugins\n' .. tostring(err), vim.log.levels.WARN)
      return
    end
    vim.notify('Jupyter 环境和 Molten 清单已就绪；请重启 Neovim', vim.log.levels.INFO)
  end

  local function register_execution_kernel(host_python)
    local configured = vim.env.NVIM_JUPYTER_KERNEL_PYTHON
    local kernel_python = notebook_runtime.python()
    if not kernel_python or vim.fn.executable(kernel_python) ~= 1 then
      local detail = configured and ('：' .. kernel_python) or ''
      vim.notify('未找到可执行的 Notebook Python' .. detail .. '；仅注册隔离备用 kernel', vim.log.levels.WARN)
      finish_setup(host_python)
      return
    end

    vim.system(
      { kernel_python, '-m', 'ipykernel', 'install', '--user', '--name', notebook_runtime.kernel_name(kernel_python), '--display-name', 'Python (Neovim)' },
      { text = true },
      function(result)
        vim.schedule(function()
          if result.code ~= 0 then
            vim.notify(
              '计算 kernel 注册失败；请在目标 Python 中安装 ipykernel：\n' .. (result.stderr or result.stdout or ''),
              vim.log.levels.WARN
            )
          end
          finish_setup(host_python)
        end)
      end
    )
  end

  local function install_notebook_packages(python)
    local packages = { 'pynvim', 'jupyter-client', 'jupytext', 'nbformat', 'pillow', 'cairosvg', 'pnglatex', 'ipykernel' }
    local command = { 'uv', 'pip', 'install', '--python', python }
    vim.list_extend(command, packages)
    vim.notify('正在安装 Jupyter Python 依赖…', vim.log.levels.INFO)
    vim.system(command, { text = true }, function(result)
      vim.schedule(function()
        if result.code ~= 0 then
          vim.notify('Jupyter Python 依赖安装失败：\n' .. (result.stderr or result.stdout or ''), vim.log.levels.ERROR)
          return
        end
        vim.system(
          { python, '-m', 'ipykernel', 'install', '--user', '--name', 'nvim-python3', '--display-name', 'Python 3 (Neovim)' },
          { text = true },
          function(kernel_result)
            vim.schedule(function()
              if kernel_result.code ~= 0 then
                vim.notify('依赖已安装，但备用 kernel 注册失败：\n' .. (kernel_result.stderr or kernel_result.stdout or ''), vim.log.levels.WARN)
              end
              register_execution_kernel(python)
            end)
          end
        )
      end)
    end)
  end

  local function setup_jupyter()
    if vim.fn.executable 'uv' ~= 1 then
      vim.notify('JupyterSetup 需要 uv：https://docs.astral.sh/uv/', vim.log.levels.ERROR)
      return
    end

    local configured = vim.env.NVIM_JUPYTER_PYTHON
    local python = configured and vim.fn.expand(configured) or default_python
    if vim.fn.executable(python) == 1 then
      install_notebook_packages(python)
      return
    end
    if configured then
      vim.notify('NVIM_JUPYTER_PYTHON 指向的解释器不可执行：' .. python, vim.log.levels.ERROR)
      return
    end

    vim.notify('正在创建 Neovim 专用 Jupyter 环境…', vim.log.levels.INFO)
    vim.system({ 'uv', 'venv', default_env }, { text = true }, function(result)
      vim.schedule(function()
        if result.code ~= 0 then
          vim.notify('Jupyter 环境创建失败：\n' .. (result.stderr or result.stdout or ''), vim.log.levels.ERROR)
          return
        end
        install_notebook_packages(default_python)
      end)
    end)
  end

  local function initialize_notebook(buf, path)
    if vim.b[buf].molten_auto_started or vim.fn.filereadable(path) ~= 1 then return end
    vim.b[buf].molten_auto_started = true

    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(buf) or not molten_ready() then
        vim.notify('Molten 尚未注册；安装 Python 依赖后运行 :UpdateRemotePlugins 并重启 Neovim', vim.log.levels.WARN)
        return
      end

      -- Molten writes a second connection file below Jupyter's runtime folder,
      -- but does not create that folder itself on a fresh Windows install.
      local runtime_dir = vim.env.JUPYTER_RUNTIME_DIR
      if not runtime_dir and is_win and vim.env.APPDATA then runtime_dir = vim.fs.joinpath(vim.env.APPDATA, 'jupyter', 'runtime') end
      if runtime_dir then
        local ok, err = pcall(vim.fn.mkdir, runtime_dir, 'p')
        if not ok or vim.fn.isdirectory(runtime_dir) == 0 then
          vim.b[buf].molten_auto_started = false
          local detail = not ok and ('\n' .. tostring(err)) or ''
          vim.notify('无法创建 Jupyter runtime 目录：' .. runtime_dir .. detail, vim.log.levels.ERROR)
          return
        end
      end

      local kernel = notebook_kernel(path)
      local ok, available = pcall(vim.fn.MoltenAvailableKernels)
      if ok then
        if not kernel or kernel == 'python3' or kernel:match '^nvim%-python' or not vim.tbl_contains(available, kernel) then
          local python = notebook_runtime.python()
          kernel = python and notebook_runtime.kernel_name(python) or nil
        end
      end
      if not ok or not kernel or not vim.tbl_contains(available, kernel) then
        vim.b[buf].molten_auto_started = false
        vim.notify(('Notebook kernel %q 不可用；请运行 :JupyterSetup，或按 <leader>ji 手动选择'):format(kernel or 'unknown'), vim.log.levels.WARN)
        return
      end

      vim.api.nvim_buf_call(buf, function()
        vim.cmd.MoltenInit { args = { kernel } }
        vim.cmd.MoltenImportOutput()
      end)
    end)
  end

  local function move_to_cell(buf, direction)
    local cursor = vim.api.nvim_win_get_cursor(0)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local starts = {}
    local current
    for line, text in ipairs(lines) do
      if text:match '^%s*```+%s*{?[%w_+%-]+' then
        table.insert(starts, line)
        if line <= cursor[1] then current = #starts end
      end
    end

    local target = direction > 0 and (current and current + 1 or 1) or (current and current - 1 or 0)
    if starts[target] then
      vim.api.nvim_win_set_cursor(0, { math.min(starts[target] + 1, #lines), 0 })
      return
    end
    vim.notify(direction > 0 and '已经是最后一个代码单元' or '已经是第一个代码单元', vim.log.levels.INFO)
  end

  local function set_notebook_keymaps(buf)
    if vim.b[buf].jupyter_keymaps_set then return end
    vim.b[buf].jupyter_keymaps_set = true
    local runner = require 'quarto.runner'
    local function map(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = 'Jupyter: ' .. desc }) end

    map('n', '<leader>ji', '<cmd>MoltenInit<CR>', '选择或初始化 kernel')
    map('n', '<leader>jr', runner.run_cell, '运行当前单元')
    map('x', '<leader>jr', runner.run_range, '运行选区')
    map('n', '<leader>jR', function()
      runner.run_cell()
      move_to_cell(buf, 1)
    end, '运行当前单元并移动')
    map('n', '<leader>ja', function() runner.run_all(true) end, '运行全部单元')
    map('n', '<leader>jn', function() move_to_cell(buf, 1) end, '下一个单元')
    map('n', '<leader>jp', function() move_to_cell(buf, -1) end, '上一个单元')
    map('n', '<leader>jo', '<cmd>noautocmd MoltenEnterOutput<CR>', '进入输出窗口')
    map('n', '<leader>jh', '<cmd>MoltenHideOutput<CR>', '隐藏输出窗口')
    map('n', '<leader>jc', '<cmd>MoltenDelete!<CR>', '清除全部输出')
    map('n', '<leader>jx', '<cmd>MoltenInterrupt<CR>', '中断 kernel')
    map('n', '<leader>jX', '<cmd>MoltenRestart!<CR>', '重启 kernel 并清除输出')
    map('n', '<leader>jv', '<cmd>MoltenImagePopup<CR>', '用系统查看器打开图片')
    if image_preview_enabled then map('n', '<leader>jV', notebook_runtime.preview_image, '在终端预览图片') end

    -- Keep the group local: outside an .ipynb buffer these mappings do not
    -- exist, so which-key should not advertise them either.
    require('which-key').add {
      {
        '<leader>j',
        group = '[J]upyter',
        icon = '󰠮',
        mode = { 'n', 'x' },
        buffer = buf,
      },
    }
  end

  vim.api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = 'markdown',
    callback = function(event)
      if not is_notebook(event.buf) then return end
      vim.b[event.buf].is_jupyter_notebook = true
      require('quarto').activate()
      set_notebook_keymaps(event.buf)
    end,
  })

  vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
    group = group,
    pattern = '*.ipynb',
    nested = true,
    callback = function(event)
      if prompt_empty_notebook(event.buf) then return end
      if not jupytext_available then
        notify_missing_jupytext()
        return
      end
      -- The first command-line file uses the read path selected before init.lua
      -- finishes, so a newly registered BufReadCmd cannot intercept it. Convert
      -- that untouched JSON buffer now; Jupytext emits a nested BufReadPost when
      -- its conversion completes, which then continues with Molten setup.
      if recover_json_notebook(event.buf) then return end
      initialize_notebook(event.buf, event.file)
    end,
  })

  vim.api.nvim_create_autocmd('BufWritePost', {
    group = group,
    pattern = '*.ipynb',
    callback = function(event)
      if not molten_ready() then return end
      local ok, initialized = pcall(function() return require('molten.status').initialized() end)
      if ok and initialized == 'Molten' then vim.api.nvim_buf_call(event.buf, function() vim.cmd 'MoltenExportOutput!' end) end
    end,
  })

  -- Command-line files are read before this vim.pack-based module finishes
  -- loading. In that startup path Jupytext misses BufReadCmd, leaving the
  -- notebook as JSON. Re-run the newly registered reader for untouched buffers.
  local function recover_loaded_notebooks()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and is_notebook(buf) then
        if prompt_empty_notebook(buf) then
        -- Defer conversion until the user has accepted initialization.
        elseif jupytext_available then
          recover_json_notebook(buf)
        else
          notify_missing_jupytext()
        end
      end
    end
  end

  recover_loaded_notebooks()
  vim.api.nvim_create_autocmd('VimEnter', {
    group = group,
    once = true,
    callback = recover_loaded_notebooks,
  })
  return {
    JupyterNew = function() create_notebook(vim.api.nvim_get_current_buf()) end,
    JupyterSetup = setup_jupyter,
  }
end

function M.setup()
  if commands or initializing then return end
  initializing = true
  local ok, result = xpcall(initialize, debug.traceback)
  initializing = false
  if not ok then error(result, 0) end
  commands = result
end

local bootstrap = vim.api.nvim_create_augroup('custom-notebook-bootstrap', { clear = true })
vim.api.nvim_create_autocmd({ 'BufReadPre', 'BufNewFile' }, {
  group = bootstrap,
  pattern = sync_patterns,
  callback = function(event)
    if commands or initializing or event.file:find '^.+://' then return end
    local notebook = vim.fn.fnamemodify(event.file, ':r') .. '.ipynb'
    if vim.fn.filereadable(notebook) ~= 1 then return end
    local was_ready = jupytext_ready
    M.setup()
    -- The newly registered reader missed this event. Replay only Jupytext's group.
    if event.event == 'BufReadPre' and not was_ready and jupytext_ready then
      vim.api.nvim_exec_autocmds('BufReadPre', { group = 'JupytextPlugin', buffer = event.buf, modeline = false })
    end
  end,
})
vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = bootstrap,
  pattern = '*.ipynb',
  callback = M.setup,
})
vim.api.nvim_create_autocmd('FileType', {
  group = bootstrap,
  pattern = 'quarto',
  callback = function()
    if commands or initializing then return end
    M.setup()
    -- The FileType loader already ran before quarto-nvim joined the runtime path.
    vim.cmd.runtime 'ftplugin/quarto.lua'
  end,
})
-- Keep both entry points installed even if a dependency fails during setup.
for name, desc in pairs {
  JupyterSetup = 'Install the portable Neovim Jupyter environment',
  JupyterNew = 'Initialize the current empty .ipynb file',
} do
  vim.api.nvim_create_user_command(name, function()
    M.setup()
    if commands then commands[name]() end
  end, { desc = desc })
end
for _, buf in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_is_loaded(buf) and vim.api.nvim_buf_get_name(buf):match '%.ipynb$' then
    M.setup()
    break
  end
end

return M
