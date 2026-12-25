-- nvim --headless -u NONE -i NONE -n -l tests/neotree_directory.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local packs = 0
local setups = 0
local hijacks = 0
local setup_opts
local command_args

vim.pack.add = function()
  packs = packs + 1
  vim.api.nvim_create_user_command('Neotree', function(opts) command_args = opts.fargs end, { nargs = '*', force = true })
end
package.loaded['neo-tree'] = {
  setup = function(opts)
    setups = setups + 1
    setup_opts = opts
  end,
}
package.loaded['neo-tree.setup.netrw'] = {
  hijack = function()
    hijacks = hijacks + 1
    return true
  end,
}

local dir_group = vim.api.nvim_create_augroup('nvim.dir', { clear = true })
vim.api.nvim_create_autocmd('BufEnter', { group = dir_group, callback = function() end })

require 'custom.plugins.neotree'

assert(vim.g.loaded_nvim_dir_plugin == 1, 'built-in nvim.dir must be disabled for Neo-tree')
assert(vim.g.loaded_netrw == 1 and vim.g.loaded_netrwPlugin == 1, 'netrw must be disabled for Neo-tree')
assert(packs == 0 and setups == 0 and hijacks == 0, 'Neo-tree must stay unloaded for empty startup')

local file = vim.fn.tempname() .. '.txt'
vim.fn.writefile({ 'hello' }, file)
vim.cmd.edit(vim.fn.fnameescape(file))
assert(packs == 0 and setups == 0 and hijacks == 0, 'Neo-tree must stay unloaded for regular files')

-- Non-normal buffers must not trigger directory hijacking even if named after a directory.
local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
local scratch = vim.api.nvim_create_buf(false, true)
vim.api.nvim_buf_set_name(scratch, dir)
vim.api.nvim_set_current_buf(scratch)
vim.api.nvim_exec_autocmds('BufEnter', { buf = scratch })
assert(packs == 0 and setups == 0 and hijacks == 0, 'special buffers must not trigger Neo-tree')
vim.api.nvim_buf_delete(scratch, { force = true })

vim.cmd.edit(vim.fn.fnameescape(dir))
assert(packs == 1 and setups == 1 and hijacks == 1, vim.inspect { packs = packs, setups = setups, hijacks = hijacks })
assert(setup_opts.filesystem.window.width == '24%' and setup_opts.filesystem.window.mappings['\\'] == 'close_window')
assert(#vim.api.nvim_get_autocmds { group = 'nvim.dir' } == 0, 'nvim.dir autocmds must be cleared on Neo-tree init')

-- Once Neo-tree is loaded, the lazy directory autocmd removes itself.
assert(#vim.api.nvim_get_autocmds { group = 'custom-neotree-lazy', event = 'BufEnter' } == 0)

vim.cmd 'Neotree reveal'
assert(vim.deep_equal(command_args, { 'reveal' }))

vim.cmd.enew()
vim.fn.delete(file)
vim.fn.delete(dir, 'rf')
print 'neotree directory tests passed'
