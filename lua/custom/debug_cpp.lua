vim.pack.add {
  'https://github.com/mfussenegger/nvim-dap',
  'https://github.com/rcarriga/nvim-dap-ui',
  'https://github.com/nvim-neotest/nvim-nio', -- dap-ui 依赖
  'https://github.com/theHamsta/nvim-dap-virtual-text',
}

local dap = require 'dap'
local dapui = require 'dapui'

dap.adapters.gdb = {
  id = 'gdb',
  type = 'executable',
  command = vim.fn.exepath 'gdb',
  args = { '--interpreter=dap', '--eval-command', 'set print pretty on' },
}

local cpp_config = {
  {
    name = 'Launch file',
    type = 'gdb',
    request = 'launch',
    program = function() return vim.fn.input('可执行文件路径: ', vim.fn.getcwd() .. '/', 'file') end,
    cwd = '${workspaceFolder}',
    stopAtBeginningOfMainSubprogram = false,
    -- 若断点无法命中，通常是源码路径映射问题，按需取消注释调整
    -- sourceFileMap = {
    --   ['${workspaceFolder}'] = '${workspaceFolder}',
    -- },
  },
  {
    name = 'Attach to gdbserver :1234',
    type = 'gdb',
    request = 'launch',
    -- gdb 的 DAP 模式用 launch + target 命令来接 gdbserver，而不是 request = 'attach'
    program = function() return vim.fn.input('可执行文件路径: ', vim.fn.getcwd() .. '/', 'file') end,
    cwd = '${workspaceFolder}',
    target = 'localhost:1234',
  },
}

dap.configurations.c = cpp_config
dap.configurations.cpp = cpp_config

require('nvim-dap-virtual-text').setup()

-- dapui.setup()
-- dap.listeners.after.event_initialized['dapui_config'] = function() dapui.open() end
-- dap.listeners.before.event_terminated['dapui_config'] = function() dapui.close() end
-- dap.listeners.before.event_exited['dapui_config'] = function() dapui.close() end

vim.keymap.set('n', '<leader>cc', function()
  local file = vim.fn.expand '%'
  local out = vim.fn.expand '%:r'
  vim.cmd(string.format('!g++ -g -Wall -std=c++17 -o %s %s', out, file))
end, { desc = 'Compile: g++ current file (debug symbols)' })
