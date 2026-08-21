vim.pack.add {
  'https://github.com/mfussenegger/nvim-dap',
  'https://github.com/rcarriga/nvim-dap-ui',
  'https://github.com/nvim-neotest/nvim-nio', -- dap-ui 依赖
  'https://github.com/mfussenegger/nvim-dap-python',
}

local dap = require 'dap'
local dapui = require 'dapui'

dap.configurations.python = {
  {
    type = 'python',
    request = 'launch',
    name = 'Launch file',
    program = '${file}',
    console = 'internalConsole',
  },
}

-- debugpy 由 mason ensure_installed 安装。
-- 若不希望反复调用第 4 个参数，这里可用 debugpy 自带 venv 的解释器（跨平台写法）：
--   local is_win = vim.fn.has 'win32' == 1
--   local debugpy_python = vim.fs.joinpath(
--     require('mason-registry').get_package('debugpy'):get_install_path(),
--     'venv', is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
require('dap-python').setup 'python'

-- 如果想用项目自己的 venv 而不是 debugpy 的 venv，改成：
-- require('dap-python').setup('python') -- 前提是已 source 项目 venv 的 activate

dapui.setup()

dap.listeners.after.event_initialized['dapui_config'] = function() dapui.open() end
dap.listeners.before.event_terminated['dapui_config'] = function() dapui.close() end
dap.listeners.before.event_exited['dapui_config'] = function() dapui.close() end

-- 调试光标所在的测试方法/类
vim.keymap.set('n', '<leader>dm', function() require('dap-python').test_method() end, { desc = 'Debug: Test Method' })
vim.keymap.set('n', '<leader>dc', function() require('dap-python').test_class() end, { desc = 'Debug: Test Class' })
