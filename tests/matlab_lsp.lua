-- nvim --headless -u NONE -i NONE -n -l tests/matlab_lsp.lua
-- Requires the Mason matlab-language-server package and MATLAB on PATH.
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
for _, plugin in ipairs { 'mason.nvim', 'nvim-lspconfig' } do
  vim.opt.rtp:append(base .. plugin)
end
require('mason').setup()
local server = assert(require 'custom.lsp'({ lua_ls = { on_init = function() end } }).matlab_ls, 'MATLAB and npm are required')
vim.lsp.config('matlab_ls', server)
vim.lsp.enable 'matlab_ls'
vim.cmd 'filetype on'

local root = vim.fn.tempname() .. ' matlab project'
vim.fn.mkdir(root, 'p')
local target = root .. '/main.m'
-- 第二行缺少分号，供 mlint 诊断使用
vim.fn.writefile({ 'function y = main()', 'y = helper(1)', 'end', 'function z = helper(x)', 'z = x + 1;', 'end' }, target)
local ok, err = xpcall(function()
  vim.cmd.edit(vim.fn.fnameescape(target))
  local buf = vim.api.nvim_get_current_buf()
  assert(vim.bo[buf].filetype == 'matlab', 'wrong filetype: ' .. vim.bo[buf].filetype)
  assert(vim.wait(60000, function() return #vim.lsp.get_clients { bufnr = buf, name = 'matlab_ls' } > 0 end, 100), 'matlab_ls did not attach')
  local client = vim.lsp.get_clients({ bufnr = buf, name = 'matlab_ls' })[1]
  local function request(method, extra)
    assert(client:supports_method(method, buf), 'unsupported ' .. method)
    local params = vim.tbl_extend('force', {
      textDocument = { uri = vim.uri_from_bufnr(buf) },
      position = { line = 1, character = 6 }, -- helper 调用处
    }, extra or {})
    local response, failure = client:request_sync(method, params, 30000, buf)
    assert(response and not response.err, vim.inspect(response or failure))
    return response.result
  end
  local definitions
  -- 跳转依赖工作区索引，首次 attach 后索引需要一段时间
  assert(
    vim.wait(90000, function()
      definitions = request 'textDocument/definition'
      return definitions and definitions[1] ~= nil
    end, 1000),
    'missing definition of the local function: ' .. vim.inspect(definitions)
  )
  local completion = request 'textDocument/completion'
  assert(completion and #(completion.items or completion) > 0, 'no completions')
  print 'definition and completion passed'
  -- mlint 诊断依赖 server 启动本机 MATLAB 进程，能验证 installPath 推导是否正确
  assert(vim.wait(120000, function() return #vim.diagnostic.get(buf) > 0 end, 500), 'no mlint diagnostics; check installPath')
  print 'mlint diagnostics passed'
end, debug.traceback)
vim.lsp.enable('matlab_ls', false)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'MATLAB LSP integration tests passed'
