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

  if retry then
    for _, name in ipairs { 'JupyterNew', 'JupyterSetup' } do
      local ok, err = pcall(vim.cmd, name)
      assert(not ok and err:find('setup failure', 1, true), 'Setup errors must reach the caller')
      assert(vim.fn.exists ':JupyterNew' == 2 and vim.fn.exists ':JupyterSetup' == 2, 'Both commands must survive setup errors')
    end
  end

  -- Keep Jupytext's real autocmds but simulate the external converter.
  local reads, writes = 0, 0
  require('jupytext').sync = function(path, async)
    assert(vim.fs.normalize(path) == vim.fs.normalize(notebook))
    if async then
      writes = writes + 1
    else
      reads = reads + 1
      vim.fn.writefile({ 'after sync' }, source)
    end
  end
  vim.fn.writefile({ '{}' }, notebook)
  vim.cmd.edit(source)
  assert(reads == 1 and vim.api.nvim_get_current_line() == 'after sync', 'Sync once before reading the first paired file')
  vim.cmd.write { bang = true }
  assert(writes == 1, 'Sync once after saving')
  vim.cmd.edit()
  assert(reads == 2 and attempts == (retry and 3 or 1), 'Later reads must use the installed handler only')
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
