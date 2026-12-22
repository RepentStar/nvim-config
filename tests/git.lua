-- nvim --headless -u NONE -i NONE -n -l tests/git.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
package.loaded['git-conflict'] = { setup = function() end }
package.loaded['which-key'] = { add = function() end }
vim.pack.add = function() end
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'one', 'two', 'three' })

local history, opened
package.loaded.diffview = {
  setup = function()
    vim.api.nvim_create_user_command('DiffviewOpen', function(opts) opened = opts.args end, { nargs = '*' })
    vim.api.nvim_create_user_command('DiffviewFileHistory', function(opts) history = opts end, { nargs = '*', range = true })
  end,
}

require 'custom.plugins.git'
vim.cmd [[2,3DiffviewFileHistory --follow -- foo\ bar.txt]]
assert(history.range == 2 and history.line1 == 2 and history.line2 == 3)
assert(history.args == [[--follow -- foo\ bar.txt]])

package.loaded['custom.plugins.git'] = nil
require 'custom.plugins.git'
vim.cmd [[DiffviewOpen -- foo\ bar.txt]]
assert(opened == [[-- foo\ bar.txt]], 'First invocation must preserve escaped spaces')

package.loaded['custom.plugins.git'] = nil
require 'custom.plugins.git'
vim.cmd 'DiffviewFileHistory %'
assert(history.range == 0 and history.args == '%', 'Unranged history must not default to the current line')
print 'lazy Diffview tests passed'
