-- nvim --headless -u NONE -i NONE -n -l tests/runner_saves.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local options, executions, last_command = nil, 0, nil
vim.pack.add = function() end
package.loaded.code_runner = { setup = function(opts) options = opts end }
package.loaded['which-key'] = { add = function() end }
package.loaded.toggleterm = {
  setup = function() end,
  exec = function(command)
    executions, last_command = executions + 1, command
  end,
}
require('custom.plugins.runner').setup()
local root = vim.fn.tempname()
local project, sibling = root .. '/project', root .. '/project-other'
vim.fn.mkdir(project .. '/src', 'p')
vim.fn.mkdir(sibling, 'p')
vim.fn.writefile({ '{"command":"echo RUN"}' }, project .. '/.nvim-run.json')
local function dirty(path, kind)
  if not kind then vim.fn.writefile({ 'old' }, path) end
  local buf = vim.fn.bufadd(path)
  vim.fn.bufload(buf)
  if kind then vim.bo[buf].buftype = kind end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'new' })
  return buf
end
local ok, err = xpcall(function()
  local main = dirty(project .. '/src/main.py')
  local helper = dirty(project .. '/src/helper.py')
  local outside = dirty(sibling .. '/other.py')
  local scratch = dirty(project .. '/scratch', 'nofile')
  local unnamed = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_lines(unnamed, 0, -1, false, { 'unsaved scratch work' })
  vim.api.nvim_set_current_buf(main)
  options.before_run_filetype()
  assert(vim.fn.readfile(project .. '/src/main.py')[1] == 'new')
  assert(vim.fn.readfile(project .. '/src/helper.py')[1] == 'old', 'Single-file run must not save project peers')
  assert(vim.fn.readfile(sibling .. '/other.py')[1] == 'old')
  local run = vim.fn.maparg('<leader>rp', 'n', false, true).callback
  local find = vim.fs.find
  vim.fs.find = function(names, opts)
    assert(opts.follow and opts.type == 'file', 'Project marker lookup must follow file links')
    return find(names, opts)
  end
  run()
  vim.fs.find = find
  assert(executions == 1)
  assert(vim.fn.readfile(project .. '/src/helper.py')[1] == 'new', 'Project run must include modified project peers')
  assert(vim.fn.readfile(sibling .. '/other.py')[1] == 'old', 'A matching directory prefix is not a project member')
  assert(vim.bo[outside].modified and vim.bo[unnamed].modified)
  assert(vim.api.nvim_buf_get_lines(scratch, 0, -1, false)[1] == 'new')
  assert(vim.fn.filereadable(project .. '/scratch') == 0)
  assert(vim.api.nvim_get_current_buf() == main, 'Saving peers must preserve the current buffer')

  local config = vim.fn.bufadd(project .. '/.nvim-run.json')
  vim.fn.bufload(config)
  vim.api.nvim_buf_set_lines(config, 0, -1, false, { '{"command":"echo CHANGED"}' })
  run()
  assert(executions == 2 and last_command:find('echo CHANGED', 1, true), 'Read project commands after saving their modified configuration')

  vim.api.nvim_buf_set_lines(helper, 0, -1, false, { 'blocked' })
  vim.bo[helper].readonly = true
  assert(not pcall(run), 'A project save failure must stop execution')
  assert(executions == 2)
  assert(vim.fn.readfile(project .. '/src/helper.py')[1] == 'new')
  vim.bo[helper].readonly = false
  vim.api.nvim_set_current_buf(unnamed)
  assert(not pcall(options.before_run_filetype), 'An unnamed current file cannot be run')
  assert(vim.bo[unnamed].modified)
end, debug.traceback)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'runner save-scope tests passed'
