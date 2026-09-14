-- Language-specific additions to kickstart.plugins.debug.

local gh = require('custom.util').gh
local get_python_path = require('custom.util').get_python_path

vim.pack.add {
  gh 'mfussenegger/nvim-dap-python',
  gh 'theHamsta/nvim-dap-virtual-text',
}

local dap = require 'dap'
local is_win = vim.fn.has 'win32' == 1

-- dap-python needs the interpreter from Mason's debugpy environment, not the
-- interpreter from the project being debugged.
local debugpy_python =
  vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'packages', 'debugpy', 'venv', is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
if not vim.uv.fs_stat(debugpy_python) then debugpy_python = get_python_path(vim.fn.getcwd()) or (is_win and 'python' or 'python3') end

require('dap-python').setup(debugpy_python)
dap.configurations.python = {
  {
    type = 'python',
    request = 'launch',
    name = 'Launch file',
    program = '${file}',
    console = 'internalConsole',
    pythonPath = function() return get_python_path(require('custom.util').buffer_dir()) or (is_win and 'python' or 'python3') end,
  },
}

vim.keymap.set('n', '<leader>dm', function() require('dap-python').test_method() end, { desc = 'Debug: Test method' })
vim.keymap.set('n', '<leader>dc', function() require('dap-python').test_class() end, { desc = 'Debug: Test class' })

local gdb = vim.fn.exepath 'gdb'
if gdb ~= '' then
  dap.adapters.gdb = {
    id = 'gdb',
    type = 'executable',
    command = gdb,
    args = { '--interpreter=dap', '--eval-command', 'set print pretty on' },
  }

  local cpp_config = {
    {
      name = 'Launch file',
      type = 'gdb',
      request = 'launch',
      program = function() return vim.fn.input('Executable: ', vim.fn.getcwd() .. '/', 'file') end,
      cwd = '${workspaceFolder}',
      stopAtBeginningOfMainSubprogram = false,
    },
    {
      name = 'Attach to gdbserver :1234',
      type = 'gdb',
      request = 'launch',
      program = function() return vim.fn.input('Executable: ', vim.fn.getcwd() .. '/', 'file') end,
      cwd = '${workspaceFolder}',
      target = 'localhost:1234',
    },
  }
  dap.configurations.c = cpp_config
  dap.configurations.cpp = cpp_config
end

require('nvim-dap-virtual-text').setup()

vim.keymap.set('n', '<leader>rC', function()
  local compiler = vim.fn.exepath 'g++'
  if compiler == '' then
    vim.notify('Cannot compile: g++ was not found', vim.log.levels.ERROR)
    return
  end

  if vim.bo.modified then vim.cmd.write() end
  local source = vim.api.nvim_buf_get_name(0)
  if source == '' then return end

  local output = vim.fn.fnamemodify(source, ':r') .. (is_win and '.exe' or '')
  vim.system({ compiler, '-g', '-Wall', '-std=c++17', '-o', output, source }, { text = true }, function(result)
    vim.schedule(function()
      if result.code == 0 then
        vim.notify('Built ' .. output)
      else
        vim.notify(vim.trim(result.stderr or 'g++ failed'), vim.log.levels.ERROR)
      end
    end)
  end)
end, { desc = 'Compile current C++ file with debug symbols' })
