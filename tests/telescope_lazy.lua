-- nvim --headless -u NONE -i NONE -n -l tests/telescope_lazy.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local setups = 0
local packs = 0
local command_args
local find_files = 0
local references = 0
local todos = 0
local selected = 0

vim.pack.add = function()
  packs = packs + 1
  vim.api.nvim_create_user_command('Telescope', function(opts) command_args = opts.fargs end, { nargs = '*', force = true })
end
package.loaded.telescope = {
  setup = function() setups = setups + 1 end,
  load_extension = function(name)
    if name == 'ui-select' then vim.ui.select = function(_, _, on_choice)
      selected = selected + 1
      on_choice(nil, nil)
    end end
  end,
}
package.loaded['telescope.themes'] = { get_dropdown = function() return {} end }
package.loaded['telescope.builtin'] = {
  find_files = function() find_files = find_files + 1 end,
  lsp_references = function() references = references + 1 end,
}
vim.api.nvim_create_user_command('TodoTelescope', function() todos = todos + 1 end, {})

require 'custom.plugins.telescope'
assert(setups == 0 and packs == 0)
vim.cmd.Telescope { args = { 'find_files', 'hidden=true' } }
assert(setups == 1 and packs == 1)
assert(vim.deep_equal(command_args, { 'find_files', 'hidden=true' }))

vim.fn.maparg('<leader>sf', 'n', false, true).callback()
vim.fn.maparg('<leader>sf', 'n', false, true).callback()
assert(find_files == 2 and setups == 1 and packs == 1)

vim.api.nvim_exec_autocmds('LspAttach', { buffer = 0 })
vim.fn.maparg('grr', 'n', false, true).callback()
assert(references == 1)
vim.fn.maparg('<leader>st', 'n', false, true).callback()
assert(todos == 1)
vim.ui.select({ 'one' }, {}, function() end)
assert(selected == 1)
print 'lazy Telescope tests passed'
