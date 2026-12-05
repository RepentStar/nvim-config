-- nvim --headless -u NONE -i NONE -n -l tests/javascript_lsp.lua
-- Requires the Mason typescript-language-server package (including TypeScript).
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
for _, plugin in ipairs { 'mason.nvim', 'nvim-lspconfig' } do
  vim.opt.rtp:append(base .. plugin)
end
require('mason').setup()
local server = assert(require 'custom.lsp'({ lua_ls = { on_init = function() end } }).ts_ls, 'Node.js and npm are required')
vim.lsp.config('ts_ls', server)
vim.lsp.enable 'ts_ls'
vim.cmd 'filetype on'

local root = vim.fn.tempname() .. ' js project'
vim.fn.mkdir(root, 'p')
vim.fn.writefile({ '{}' }, root .. '/package.json')
vim.fn.writefile({ '{}' }, root .. '/package-lock.json')
vim.fn.writefile({ '{"compilerOptions":{"allowJs":true,"jsx":"preserve"}}' }, root .. '/tsconfig.json')
local ok, err = xpcall(function()
  for ext, ft in pairs { js = 'javascript', jsx = 'javascriptreact', ts = 'typescript', tsx = 'typescriptreact' } do
    local source = root .. '/helper.' .. ext
    local target = root .. '/main.' .. ext
    vim.fn.writefile({ 'export function greet(name) { return "Hello " + name; }' }, source)
    vim.fn.writefile({ 'import { greet } from "./helper";', 'greet("world");' }, target)
    vim.cmd.edit(vim.fn.fnameescape(target))
    local buf = vim.api.nvim_get_current_buf()
    assert(vim.bo[buf].filetype == ft, ext .. ': wrong filetype')
    assert(vim.wait(20000, function() return #vim.lsp.get_clients { bufnr = buf, name = 'ts_ls' } > 0 end, 50), ext .. ': ts_ls did not attach')
    local client = vim.lsp.get_clients({ bufnr = buf, name = 'ts_ls' })[1]
    local function request(method, extra)
      assert(client:supports_method(method, buf), ext .. ': unsupported ' .. method)
      local params = vim.tbl_extend('force', {
        textDocument = { uri = vim.uri_from_bufnr(buf) },
        position = { line = 1, character = 2 },
      }, extra or {})
      local response, failure = client:request_sync(method, params, 20000, buf)
      assert(response and not response.err, vim.inspect(response or failure))
      return response.result
    end
    -- tsserver may initially return the import while its project is loading.
    local definitions
    assert(
      vim.wait(20000, function()
        definitions = request 'textDocument/definition'
        return definitions and definitions[1] and vim.fs.normalize(vim.uri_to_fname(definitions[1].uri or definitions[1].targetUri)) == vim.fs.normalize(source)
      end, 100),
      ext .. ': wrong definition: ' .. vim.inspect(definitions)
    )
    local references = request('textDocument/references', { context = { includeDeclaration = true } })
    assert(references and #references >= 3, ext .. ': missing references')
    local hover = request 'textDocument/hover'
    assert(hover and hover.contents, ext .. ': missing hover')
    -- Renaming an imported binding preserves the export and updates its local uses.
    local rename = request('textDocument/rename', { newName = 'welcome' })
    local edits = rename and rename.changes and vim.tbl_values(rename.changes)[1]
    assert(edits and #edits >= 2, ext .. ': rename must update the import and call: ' .. vim.inspect(rename))
    local completion = request 'textDocument/completion'
    assert(completion and #(completion.items or completion) > 0, ext .. ': no completions')
    print(ext .. ': definition, references, hover, rename and completion passed')
    vim.api.nvim_buf_delete(buf, { force = true })
    -- Keep each extension in its own server session to avoid module ambiguity.
    client:stop(true)
    vim.wait(5000, function() return client:is_stopped() end, 20)
    vim.fn.delete(source)
    vim.fn.delete(target)
  end
end, debug.traceback)
vim.lsp.enable('ts_ls', false)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'JavaScript/TypeScript LSP integration tests passed'
