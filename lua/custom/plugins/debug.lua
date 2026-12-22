-- Shared DAP UI plus language-specific adapters selected for this computer.

local gh = require('custom.util').gh
local get_python_path = require('custom.util').get_python_path
local toolchains = require 'custom.toolchains'

if not toolchains.dap_enabled() then return { setup = function() end } end

-- jdtls uses nvim-dap while attaching; keep its small core available and defer
-- the UI, Mason integration and language adapters until debugging starts.
vim.pack.add { gh 'mfussenegger/nvim-dap' }

local initialized = false
local function initialize()
  if initialized then return end

  local plugins = {
    gh 'rcarriga/nvim-dap-ui',
    gh 'nvim-neotest/nvim-nio',
    gh 'theHamsta/nvim-dap-virtual-text',
  }
  local debuggers = toolchains.debuggers()
  if #debuggers > 0 then
    plugins[#plugins + 1] = gh 'mason-org/mason.nvim'
    plugins[#plugins + 1] = gh 'jay-babu/mason-nvim-dap.nvim'
  end
  if toolchains.enabled 'go' then plugins[#plugins + 1] = gh 'leoluz/nvim-dap-go' end
  if toolchains.enabled 'python' then plugins[#plugins + 1] = gh 'mfussenegger/nvim-dap-python' end
  vim.pack.add(plugins)

  local dap = require 'dap'
  local dapui = require 'dapui'
  local is_win = vim.fn.has 'win32' == 1

  vim.keymap.set('n', '<leader>ds', dap.continue, { desc = 'Debug: Start/Continue' })
  vim.keymap.set('n', '<leader>dS', function()
    dap.terminate()
    dapui.close()
    dap.repl.close()
  end, { desc = 'Debug: Stop and close UI' })
  vim.keymap.set('n', '<leader>di', dap.step_into, { desc = 'Debug: Step Into' })
  vim.keymap.set('n', '<leader>do', dap.step_over, { desc = 'Debug: Step Over' })
  vim.keymap.set('n', '<leader>dO', dap.step_out, { desc = 'Debug: Step Out' })
  vim.keymap.set('n', '<leader>dd', dap.toggle_breakpoint, { desc = 'Debug: Toggle Breakpoint' })
  vim.keymap.set('n', '<leader>dD', function() dap.set_breakpoint(vim.fn.input 'Breakpoint condition: ') end, { desc = 'Debug: Set Breakpoint' })
  vim.keymap.set('n', '<leader>dr', function() dap.repl.open() end, { desc = 'Debug: Open REPL' })
  vim.keymap.set('n', '<leader>du', function() dapui.toggle() end, { desc = 'Debug: Toggle UI' })

  if #debuggers > 0 then
    require('mason-nvim-dap').setup {
      -- The custom toolchain map is the sole source of automatic installations.
      automatic_installation = false,
      -- dap-python owns the adapter and launch configuration.
      handlers = { python = function() end },
      ensure_installed = debuggers,
    }
  end

  ---@diagnostic disable-next-line: missing-fields
  dapui.setup {
    icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
    ---@diagnostic disable-next-line: missing-fields
    controls = {
      icons = {
        pause = '⏸',
        play = '▶',
        step_into = '⏎',
        step_over = '⏭',
        step_out = '⏮',
        step_back = 'b',
        run_last = '▶▶',
        terminate = '⏹',
        disconnect = '⏏',
      },
    },
  }

  dap.listeners.after.event_initialized['dapui_config'] = dapui.open
  dap.listeners.before.event_terminated['dapui_config'] = dapui.close
  dap.listeners.before.event_exited['dapui_config'] = dapui.close

  if toolchains.enabled 'go' then require('dap-go').setup {
    delve = { detached = not is_win },
  } end

  if toolchains.enabled 'python' then
    -- dap-python needs Mason's debugpy interpreter, not the project interpreter.
    local debugpy_python =
      vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'packages', 'debugpy', 'venv', is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
    -- Keep the expected Mason path even during its first asynchronous install.
    -- Falling back here would pin the adapter to a project without debugpy for
    -- the entire session, even after Mason finishes installing it.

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
  end

  local gdb = vim.fn.exepath 'gdb'
  if toolchains.enabled 'c' and gdb ~= '' then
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

  if toolchains.enabled 'c' then
    vim.keymap.set('n', '<leader>rC', function()
      if vim.bo.modified then vim.cmd.write() end
      local source = vim.api.nvim_buf_get_name(0)
      if source == '' then return end

      local output = vim.fn.fnamemodify(source, ':r') .. (is_win and '.exe' or '')
      local command = require('custom.compiler').command('cpp', source, output, true)
      if not command then
        vim.notify('Cannot compile: no C++ compiler was found', vim.log.levels.ERROR)
        return
      end
      vim.system(command, { text = true }, function(result)
        vim.schedule(function()
          if result.code == 0 then
            vim.notify('Built ' .. output)
          else
            -- MSVC normally reports compiler errors on stdout.
            local diagnostics = vim.trim((result.stderr or '') .. '\n' .. (result.stdout or ''))
            vim.notify(diagnostics ~= '' and diagnostics or 'C++ compilation failed', vim.log.levels.ERROR)
          end
        end)
      end)
    end, { desc = 'Compile current C++ file with debug symbols' })
  end

  initialized = true
end

local function lazy_map(lhs, desc)
  vim.keymap.set('n', lhs, function()
    initialize()
    vim.fn.maparg(lhs, 'n', false, true).callback()
  end, { desc = desc })
end

for _, mapping in ipairs {
  { '<leader>ds', 'Debug: Start/Continue' },
  { '<leader>dS', 'Debug: Stop and close UI' },
  { '<leader>di', 'Debug: Step Into' },
  { '<leader>do', 'Debug: Step Over' },
  { '<leader>dO', 'Debug: Step Out' },
  { '<leader>dd', 'Debug: Toggle Breakpoint' },
  { '<leader>dD', 'Debug: Set Breakpoint' },
  { '<leader>dr', 'Debug: Open REPL' },
  { '<leader>du', 'Debug: Toggle UI' },
} do
  lazy_map(mapping[1], mapping[2])
end
if toolchains.enabled 'python' then
  lazy_map('<leader>dm', 'Debug: Test method')
  lazy_map('<leader>dc', 'Debug: Test class')
end
if toolchains.enabled 'c' then lazy_map('<leader>rC', 'Compile current C++ file with debug symbols') end

return { setup = initialize }
