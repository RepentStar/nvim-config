-- Run with: nvim --headless -u NONE -i NONE -n -l tests/notebook.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local packages = {}
local jupytext_opts
local quarto_opts
local activated = 0
local ran = {}
local which_key_specs
local notebook_path = vim.fn.tempname() .. '.ipynb'
local fake_bin = vim.fn.tempname()
local old_runtime_dir = vim.env.JUPYTER_RUNTIME_DIR
vim.fn.mkdir(fake_bin, 'p')
local fake_jupytext = vim.fs.joinpath(fake_bin, vim.fn.has 'win32' == 1 and 'jupytext.exe' or 'jupytext')
vim.fn.writefile({}, fake_jupytext)
if vim.fn.has 'win32' ~= 1 then vim.fn.setfperm(fake_jupytext, 'rwx------') end
vim.g.python3_host_prog = vim.fs.joinpath(fake_bin, vim.fn.has 'win32' == 1 and 'python.exe' or 'python')
vim.env.JUPYTER_RUNTIME_DIR = vim.fs.joinpath(fake_bin, 'runtime')
local buf = vim.api.nvim_create_buf(true, false)

vim.api.nvim_set_current_buf(buf)
vim.api.nvim_buf_set_name(buf, notebook_path)
vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '{', '  "cells": []', '}' })
vim.bo[buf].filetype = 'json'
vim.bo[buf].modified = false
vim.fn.writefile({ '{"metadata":{"kernelspec":{"name":"python3"}},"cells":[],"nbformat":4,"nbformat_minor":5}' }, notebook_path)

vim.pack.add = function(specs) vim.list_extend(packages, specs) end
package.loaded.jupytext = {
  setup = function(opts)
    jupytext_opts = opts
    vim.api.nvim_create_augroup('JupytextPlugin', { clear = true })
    vim.api.nvim_create_autocmd('BufReadCmd', {
      group = 'JupytextPlugin',
      pattern = '*.ipynb',
      callback = function(event)
        assert(vim.api.nvim_buf_line_count(event.buf) == 1, 'Startup JSON was not cleared before Jupytext recovery')
        vim.api.nvim_buf_set_lines(event.buf, 0, -1, false, {
          '# Notebook',
          '```python',
          'print(1)',
          '```',
          'text',
          '```{python}',
          'print(2)',
          '```',
        })
        vim.bo[event.buf].filetype = 'markdown'
        vim.bo[event.buf].modified = false
      end,
    })
  end,
}
package.loaded.quarto = {
  setup = function(opts) quarto_opts = opts end,
  activate = function() activated = activated + 1 end,
}
local run_all_multi_lang
package.loaded['quarto.runner'] = {
  run_cell = function() table.insert(ran, 'cell') end,
  run_range = function() table.insert(ran, 'range') end,
  run_all = function(multi_lang)
    run_all_multi_lang = multi_lang
    table.insert(ran, 'all')
  end,
}
package.loaded['which-key'] = { add = function(specs) which_key_specs = specs end }
package.loaded['custom.plugins.markdown'] = { setup = function() end }

require 'custom.plugins.notebook'

assert(#packages == 4)
assert(vim.fn.exists ':JupyterSetup' == 2)
assert(jupytext_opts.jupytext == fake_jupytext, 'Use Jupytext from the host directory')
assert(jupytext_opts.format == 'markdown' and jupytext_opts.update and jupytext_opts.autosync == false)
assert(vim.deep_equal(jupytext_opts.sync_patterns, {}))
assert(jupytext_opts.async_write == false, 'Jupytext must finish before Molten exports outputs')
assert(quarto_opts.codeRunner.default_method == 'molten')
assert(quarto_opts.lspFeatures.chunks == 'all')
assert(vim.g.molten_image_provider == 'none')
assert(vim.g.molten_virt_text_output == true)
if vim.fn.has 'win32' == 1 then assert(vim.env.PYTHONUTF8 == '1') end

assert(activated == 1)
assert(vim.b[buf].is_jupyter_notebook == true)
assert(which_key_specs[1][1] == '<leader>j')
assert(which_key_specs[1].group == '[J]upyter')
assert(which_key_specs[1].buffer == buf)
assert(vim.tbl_contains(which_key_specs[1].mode, 'n') and vim.tbl_contains(which_key_specs[1].mode, 'x'))
local run = vim.fn.maparg(' jr', 'n', false, true)
assert(type(run.callback) == 'function')
run.callback()
assert(ran[1] == 'cell')

local run_all = vim.fn.maparg(' ja', 'n', false, true)
assert(type(run_all.callback) == 'function')
run_all.callback()
assert(ran[2] == 'all')
assert(run_all_multi_lang == true, 'Run-all mapping must include cells from every language')

vim.api.nvim_win_set_cursor(0, { 3, 0 })
vim.fn.maparg(' jn', 'n', false, true).callback()
assert(vim.api.nvim_win_get_cursor(0)[1] == 7)
vim.fn.maparg(' jp', 'n', false, true).callback()
assert(vim.api.nvim_win_get_cursor(0)[1] == 3)

local formatting = require 'custom.formatting'
assert(formatting.format_on_save(buf) == nil, 'Notebook must not be formatted on save')

-- Molten remote functions are lazy and do not satisfy exists('*Function') until
-- first called. The command alone must be enough for automatic initialization.
local initialized_kernel
local imported = false
vim.api.nvim_create_user_command('MoltenInit', function(opts) initialized_kernel = opts.args end, { nargs = '*' })
vim.api.nvim_create_user_command('MoltenImportOutput', function() imported = true end, {})
local notebook_runtime = require 'custom.notebook'
notebook_runtime.python = function() return '/global/python' end
local global_kernel = notebook_runtime.kernel_name '/global/python'
vim.fn.MoltenAvailableKernels = function() return { global_kernel, 'nvim-python', 'python3', 'nvim-python3' } end
vim.fn.writefile({ '{"metadata":{"kernelspec":{"name":"python3"}},"cells":[],"nbformat":4,"nbformat_minor":5}' }, notebook_path)
vim.api.nvim_exec_autocmds('BufReadPost', { buf = buf })
assert(vim.wait(1000, function() return imported end), 'Notebook output import was not scheduled')
assert(initialized_kernel == global_kernel, 'Generic Python kernels must use the global interpreter')
assert(vim.fn.isdirectory(vim.env.JUPYTER_RUNTIME_DIR) == 1, 'Jupyter runtime directory was not created')
vim.b[buf].molten_auto_started = false
initialized_kernel = nil
vim.fn.MoltenAvailableKernels = function() return { 'python3', 'nvim-python3' } end
vim.api.nvim_exec_autocmds('BufReadPost', { buf = buf })
vim.wait(50, function() return false end)
assert(initialized_kernel == nil, 'Missing global kernel must not silently use the host')
assert(not vim.b[buf].molten_auto_started, 'Failed initialization must be retryable')

-- A file occupying the runtime path must produce a notification and allow retry.
vim.fn.delete(vim.env.JUPYTER_RUNTIME_DIR, 'rf')
vim.fn.writefile({}, vim.env.JUPYTER_RUNTIME_DIR)
vim.b[buf].molten_auto_started = false
initialized_kernel = nil
vim.fn.MoltenAvailableKernels = function() return { global_kernel } end
local runtime_error
local original_notify = vim.notify
vim.notify = function(message, level, opts)
  if message:match '^无法创建 Jupyter runtime 目录' then
    runtime_error = message
  else
    original_notify(message, level, opts)
  end
end
vim.api.nvim_exec_autocmds('BufReadPost', { buf = buf })
assert(vim.wait(1000, function() return runtime_error ~= nil end), 'Runtime directory failure was not reported')
assert(initialized_kernel == nil, 'Kernel initialization must stop after runtime directory failure')
assert(not vim.b[buf].molten_auto_started, 'Runtime directory failure must be retryable')
vim.notify = original_notify
vim.fn.delete(vim.env.JUPYTER_RUNTIME_DIR)
vim.fn.delete(notebook_path)
vim.env.JUPYTER_RUNTIME_DIR = old_runtime_dir
vim.fn.delete(fake_bin, 'rf')

print 'notebook configuration tests passed'
