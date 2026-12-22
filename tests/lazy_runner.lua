-- nvim --headless -u NONE -i NONE -n -l tests/lazy_runner.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local packs = 0
local terminal_setups = 0
local runner_setups = 0
local terminal_args
local terminal_count
local runner_args = {}
local command_names = { 'RunCode', 'RunFile', 'RunProject', 'RunClose', 'CRFiletype', 'CRProjects' }

vim.pack.add = function() packs = packs + 1 end
package.loaded.toggleterm = {
  setup = function()
    terminal_setups = terminal_setups + 1
    vim.api.nvim_create_user_command('ToggleTerm', function(opts)
      terminal_args = opts.fargs
      terminal_count = opts.count
    end, { nargs = '*', count = true, force = true })
  end,
}
package.loaded['toggleterm.terminal'] = { get = function() return nil end }
package.loaded.code_runner = {
  setup = function()
    runner_setups = runner_setups + 1
    for _, name in ipairs(command_names) do
      vim.api.nvim_create_user_command(name, function(opts) runner_args = { name = name, args = opts.fargs } end, { nargs = '*', force = true })
    end
  end,
}
package.loaded['which-key'] = { add = function() end }

require 'custom.plugins.terminal'
assert(terminal_setups == 0 and packs == 0)
vim.cmd '2ToggleTerm direction=vertical size=80'
assert(terminal_setups == 1 and packs == 1 and terminal_count == 2)
assert(vim.deep_equal(terminal_args, { 'direction=vertical', 'size=80' }))

local runner = require 'custom.plugins.runner'
assert(runner_setups == 0 and packs == 1)
vim.cmd.RunFile { args = { 'float' } }
assert(runner_setups == 1 and packs == 2 and terminal_setups == 1)
assert(vim.deep_equal(runner_args, { name = 'RunFile', args = { 'float' } }))
vim.cmd.RunFile { args = { 'tab' } }
assert(runner_setups == 1 and packs == 2)
assert(vim.deep_equal(runner_args, { name = 'RunFile', args = { 'tab' } }))
runner.setup()
assert(runner_setups == 1)
vim.fn.maparg('<leader>rc', 'n', false, true).callback()
assert(runner_args.name == 'RunClose')
print 'lazy terminal and runner tests passed'
