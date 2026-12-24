-- nvim --headless -u NONE -i NONE -n -l tests/config_regressions.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
vim.opt.rtp:append(base .. 'pangu.vim')
vim.cmd 'runtime plugin/pangu.vim'
require 'custom.autocmds'
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
vim.bo.filetype = 'markdown'
local markdown = {
  '你好world',
  '',
  '```mermaid',
  'flowchart LR',
  '    A [前置命令、n 如 find/ls/echo] -->|"stdout"| B[xargs]',
  '    B -->|"切分、打包成参数"| C[目标命令、n 如 rm/cp/grep]',
  '```',
  '',
  '再次test',
  '',
  '内联 `[中文]` 与 `[链接](https://example.com/中文)` 保持原样',
  '',
  '- [一些计算机基础]()',
  '    - [操作系统与文件系统](Basics/OS.md)',
  '    - [硬件组成简介]()',
  '    - [常用快捷键与技巧](Basics/Shortcuts.md)',
  '[空目标]( ) 与 ![图片]() 与 [嵌套[标签]]() 与 [另一个]() 与 [标签 `[代码]`]()',
  '[操作系统与文件系统章节](OS.md#磁盘分区与盘符)',
  '[中文路径](目录/操作系统.md#磁盘分区与盘符)',
  '[混合锚点](OS.md#磁盘C分区) 与 ![图片](图片/磁盘C分区.png)',
  '[嵌套目标](OS(备份).md#磁盘分区) 与 [标签 `[代码]`](OS.md#中文)',
  '[带标题](OS.md#中文 "中文title") 与 [嵌套[标签]](OS.md#中文)',
  '结果\\A.png 和 目录\\ 文件\\子目录 以及 你好world,中文',
  '正文[中文]标点',
}
vim.api.nvim_buf_set_lines(0, 0, -1, false, markdown)
vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
assert(vim.api.nvim_get_current_line() == '你好 world', 'Markdown must use Pangu on save')
local formatted = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(formatted[5] == markdown[5] and formatted[6] == markdown[6], 'Pangu must preserve fenced code blocks')
assert(formatted[9] == '再次 test', 'Pangu must resume after fenced code blocks')
assert(formatted[11] == markdown[11], 'Pangu must preserve inline code spans')
for row = 13, #markdown - 2 do
  assert(formatted[row] == markdown[row], 'Pangu must preserve Markdown links, including Chinese destinations and anchors: ' .. markdown[row])
end
assert(
  formatted[#markdown - 1] == '结果\\A.png 和 目录\\ 文件\\子目录 以及 你好 world,中文',
  'Pangu must preserve backslashes and still add spacing'
)
assert(formatted[#markdown] == '正文【中文】标点', 'Pangu must still normalize brackets in ordinary prose')

-- Saving already-normalized Markdown must not touch the buffer again.
local tick_before = vim.api.nvim_buf_get_changedtick(0)
vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
assert(vim.api.nvim_buf_get_changedtick(0) == tick_before, 'Unchanged Markdown save must not rewrite the buffer')

-- Converted notebooks use Markdown filetype but must skip Pangu on save.
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.ipynb')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { '你好world' })
vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
assert(vim.api.nvim_get_current_line() == '你好world', 'Notebooks must skip Pangu on save')
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')

-- A formatter failure must not leave control-character placeholders in text.
vim.cmd [[function! PanGuSpacingCore(...) range
  throw 'simulated Pangu failure'
endfunction]]
vim.api.nvim_buf_set_lines(0, 0, -1, false, markdown)
local spacing = vim.api.nvim_get_autocmds({ group = 'custom-config', event = 'BufWritePre' })[1].callback
local formatted_ok = pcall(spacing, { buf = vim.api.nvim_get_current_buf() })
assert(not formatted_ok, 'Pangu errors must be reported')
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), markdown), 'Failed Pangu formatting must restore the original text')
vim.g.load_pangu_space = nil
vim.cmd 'runtime plugin/pangu.vim'

require 'custom.options'
assert(vim.opt.fileencodings:get()[1] == 'ucs-bom')
local format_on_save = require('custom.formatting').format_on_save
local scratch = vim.api.nvim_create_buf(false, true)
vim.bo[scratch].filetype = 'lua'
assert(format_on_save(scratch) == nil, 'Scratch buffers must not format on save')
vim.bo[scratch].buftype = ''
assert(format_on_save(scratch) ~= nil, 'Regular Lua files must format on save')
vim.bo[scratch].binary = true
assert(format_on_save(scratch) == nil, 'Binary buffers must not format on save')
vim.api.nvim_buf_delete(scratch, { force = true })
vim.opt.rtp:append(base .. 'blink.cmp')
local completion = require 'custom.completion'
local tab = completion.keymap['<Tab>'] or require('blink.cmp.keymap.presets').get(completion.keymap.preset)['<Tab>']
assert(vim.tbl_contains(tab, 'snippet_forward'))
assert(vim.tbl_contains(completion.sources.default, 'buffer'))
assert(completion.fuzzy.implementation == 'prefer_rust_with_warning')
local toolchains = vim.g.custom_toolchains
vim.g.custom_toolchains = { python = true }
local servers = require 'custom.lsp' { lua_ls = {} }
vim.g.custom_toolchains = toolchains
local notified_method, notified_params
local client = {
  config = {},
  server_capabilities = {},
  workspace_folders = { { name = vim.fn.stdpath 'config' } },
  notify = function(_, method, params)
    notified_method, notified_params = method, params
  end,
}
servers.lua_ls.on_init(client)
assert(client.server_capabilities.documentFormattingProvider == false)
assert(notified_method == 'workspace/didChangeConfiguration', 'lua_ls must push updated config settings')
assert(notified_params and notified_params.settings == client.settings)
for _, path in ipairs { vim.env.VIMRUNTIME, '${3rd}/luv/library', '${3rd}/busted/library' } do
  assert(vim.tbl_contains(client.config.settings.Lua.workspace.library, path), 'Missing lua_ls library: ' .. path)
end
local project = {
  config = { settings = { Lua = { workspace = { library = { 'project-library' } } } } },
  server_capabilities = {},
  root_dir = vim.fn.tempname(),
}
servers.lua_ls.on_init(project)
assert(vim.deep_equal(project.config.settings.Lua.workspace.library, { 'project-library' }))
assert(project.config.settings.Lua.runtime == nil, 'Ordinary projects must keep their own LuaLS runtime')
assert(project.server_capabilities.documentFormattingProvider == false)
assert(servers.basedpyright.settings.basedpyright.analysis.diagnosticMode == 'workspace')

local target = vim.api.nvim_create_buf(true, false)
vim.bo[target].filetype = 'lua'
local current = vim.api.nvim_get_current_buf()
vim.bo[current].indentexpr = ''
vim.treesitter.language.add = function() return true end
vim.treesitter.query.get = function() return {} end
local starts = 0
vim.treesitter.start = function(buf)
  assert(buf == target)
  starts = starts + 1
end
local treesitter = require 'custom.treesitter'
treesitter.attach(target, 'lua')
assert(vim.bo[target].indentexpr ~= '' and vim.bo[current].indentexpr == '')

local java_target = vim.api.nvim_create_buf(true, false)
vim.bo[java_target].filetype = 'java'
vim.bo[java_target].indentexpr = 'GetJavaIndent()'
vim.treesitter.start = function(buf)
  assert(buf == java_target)
  starts = starts + 1
end
treesitter.attach(java_target, 'java')
assert(vim.bo[java_target].indentexpr == 'GetJavaIndent()', 'Treesitter must preserve the Java ftplugin indentexpr')
vim.api.nvim_buf_delete(java_target, { force = true })

vim.treesitter.start = function(buf)
  assert(buf == target)
  starts = starts + 1
end
vim.bo[target].filetype = 'text'
treesitter.attach(target, 'lua')
vim.api.nvim_buf_delete(target, { force = true })
treesitter.attach(target, 'lua')
assert(starts == 2, 'Stale parser callback attached')

vim.pack.add = function() end
local terminal_opts
package.loaded.toggleterm = { setup = function(opts) terminal_opts = opts end }
require('custom.plugins.terminal').setup()
assert(terminal_opts.open_mapping == nil)
local closed, native_closed = false, false
package.loaded['toggleterm.terminal'] = {
  get = function(id)
    assert(id == 1)
    return { is_open = function() return true end, close = function() closed = true end }
  end,
}
local runner_opts
package.loaded.code_runner = {
  setup = function(opts)
    runner_opts = opts
    vim.api.nvim_create_user_command('RunClose', function() native_closed = true end, {})
  end,
}
package.loaded['which-key'] = { add = function() end }
require('custom.plugins.runner').setup()

local save_targets = { vim.fn.tempname() .. '.lua', vim.fn.tempname() .. '.lua' }
local save_buffers = {}
for index, path in ipairs(save_targets) do
  vim.fn.writefile({ 'old' }, path)
  local buf = vim.fn.bufadd(path)
  vim.fn.bufload(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'new' .. index })
  save_buffers[index] = buf
end
vim.api.nvim_set_current_buf(save_buffers[1])
runner_opts.before_run_filetype()
for index, path in ipairs(save_targets) do
  assert(vim.fn.readfile(path)[1] == (index == 1 and 'new1' or 'old'), 'Single-file running must save only the current buffer')
  vim.fn.delete(path)
end

vim.fn.maparg('<leader>rc', 'n', false, true).callback()
assert(closed and native_closed)
print 'configuration regression tests passed'
