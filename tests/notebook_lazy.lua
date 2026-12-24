-- nvim --headless -u NONE -i NONE -n -l tests/notebook_lazy.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/jupytext.nvim')
vim.pack.add = function() end
local exepath = vim.fn.exepath
vim.fn.exepath = function(cmd) return cmd == 'jupytext' and 'jupytext' or exepath(cmd) end
local function check_pair(ext, retry)
  local attempts = 0
  package.loaded['custom.plugins.markdown'] = {
    setup = function()
      attempts = attempts + 1
      if retry and attempts == 1 then error 'Markdown setup failure' end
    end,
  }
  package.loaded.quarto = {
    setup = function()
      if retry and attempts == 2 then error 'Quarto setup failure' end
    end,
  }
  require 'custom.plugins.notebook'
  local base = vim.fn.tempname() .. ' paired'
  local source, notebook = base .. ext, base .. '.ipynb'
  vim.fn.writefile({ 'before sync' }, source)
  vim.cmd.edit(source)
  assert(attempts == 0, 'Unpaired files should leave notebook plugins unloaded')
  vim.cmd.bwipeout()

  -- A sibling .ipynb must also leave notebook plugins unloaded when autosync is disabled.
  vim.fn.writefile({ '{}' }, notebook)
  vim.cmd.edit(source)
  assert(attempts == 0, 'Sibling .ipynb must not trigger notebook setup when autosync is disabled')
  vim.cmd.write { bang = true }
  assert(attempts == 0, 'Saving sibling text file must not trigger notebook setup')
  vim.cmd.bwipeout()

  if retry then
    for _, name in ipairs { 'JupyterNew', 'JupyterSetup' } do
      local ok, err = pcall(vim.cmd, name)
      assert(not ok and err:find('setup failure', 1, true), 'Setup errors must reach the caller')
      assert(vim.fn.exists ':JupyterNew' == 2 and vim.fn.exists ':JupyterSetup' == 2, 'Both commands must survive setup errors')
    end
  end

  -- Even after setup loads Jupytext, sibling text files must skip autosync.
  local syncs = 0
  local jupytext = require 'jupytext'
  jupytext.sync = function() syncs = syncs + 1 end
  require('custom.plugins.notebook').setup()
  assert(jupytext.opts.autosync == false, 'Jupytext autosync must be disabled')
  assert(#vim.api.nvim_get_autocmds { group = 'JupytextPlugin', event = { 'BufReadPre', 'BufWritePost', 'CursorHold' } } == 0)
  vim.cmd.edit(source)
  vim.cmd.write { bang = true }
  assert(syncs == 0 and attempts == (retry and 3 or 1), 'Sibling text files must not invoke jupytext --sync')
  vim.cmd.bwipeout()
  vim.fn.delete(source)
  vim.fn.delete(notebook)
end

check_pair('.py', false)
vim.api.nvim_del_augroup_by_name 'JupytextPlugin'
package.loaded.jupytext = nil
package.loaded['custom.plugins.notebook'] = nil
check_pair('.md', true)
print 'lazy notebook and retry tests passed'
