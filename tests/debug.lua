-- nvim --headless -u NONE -i NONE -n -l tests/debug.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '
vim.g.custom_toolchains = { c = false, go = false, java = false, node = false, npm = false, python = true, rust = false, shell = false }

local packs = {}
vim.pack.add = function(specs) packs[#packs + 1] = specs end

local loaded_ui = false
local toggled = false
local dap = {
  continue = function() end,
  terminate = function() end,
  step_into = function() end,
  step_over = function() end,
  step_out = function() end,
  toggle_breakpoint = function() end,
  set_breakpoint = function() end,
  repl = { close = function() end, open = function() end },
  listeners = { after = { event_initialized = {} }, before = { event_terminated = {}, event_exited = {} } },
  configurations = {},
  adapters = {},
}
package.preload.dap = function() return dap end
package.preload.dapui = function()
  loaded_ui = true
  return {
    setup = function() end,
    open = function() end,
    close = function() end,
    toggle = function() toggled = true end,
  }
end
package.preload['mason-nvim-dap'] = function()
  return { setup = function() end }
end
package.preload['dap-python'] = function()
  return { setup = function() end, test_method = function() end, test_class = function() end }
end
package.preload['nvim-dap-virtual-text'] = function()
  return { setup = function() end }
end

local debug = require 'custom.plugins.debug'
assert(#packs == 1 and packs[1][1]:find 'nvim%-dap$', 'Only nvim-dap core should load at startup')
assert(not loaded_ui, 'DAP UI loaded eagerly')
assert(vim.fn.maparg('<leader>du', 'n', false, true).callback, 'Lazy UI mapping is missing')

vim.fn.maparg('<leader>du', 'n', false, true).callback()
assert(#packs == 2, 'Full DAP plugins should load on first use')
assert(loaded_ui and toggled, 'First use must initialize DAP UI and invoke the original mapping')
debug.setup()
assert(#packs == 2, 'Repeated initialization must not reinstall or reconfigure DAP')

print 'lazy DAP tests passed'
