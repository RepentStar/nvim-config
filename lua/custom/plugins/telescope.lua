local gh = require('custom.util').gh
local M = {}
local initialized = false
local original_ui_select = vim.ui.select

function M.setup()
  if initialized then return end
  pcall(vim.api.nvim_del_user_command, 'Telescope')

  local plugins = {
    gh 'nvim-lua/plenary.nvim',
    gh 'nvim-telescope/telescope.nvim',
    gh 'nvim-telescope/telescope-ui-select.nvim',
  }
  if vim.fn.executable 'make' == 1 then plugins[#plugins + 1] = gh 'nvim-telescope/telescope-fzf-native.nvim' end
  vim.pack.add(plugins)

  require('telescope').setup {
    extensions = {
      ['ui-select'] = { require('telescope.themes').get_dropdown() },
    },
  }
  pcall(require('telescope').load_extension, 'fzf')
  pcall(require('telescope').load_extension, 'ui-select')
  initialized = true
end

local function builtin(name, opts)
  return function()
    M.setup()
    return require('telescope.builtin')[name](opts)
  end
end

local function map(mode, lhs, picker, desc, opts) vim.keymap.set(mode, lhs, builtin(picker, opts), { desc = desc }) end

map('n', '<leader>sh', 'help_tags', '[S]earch [H]elp')
map('n', '<leader>sk', 'keymaps', '[S]earch [K]eymaps')
map('n', '<leader>sf', 'find_files', '[S]earch [F]iles')
map('n', '<leader>ss', 'builtin', '[S]earch [S]elect Telescope')
map({ 'n', 'v' }, '<leader>sw', 'grep_string', '[S]earch current [W]ord')
map('n', '<leader>sd', 'diagnostics', '[S]earch [D]iagnostics')
map('n', '<leader>sr', 'resume', '[S]earch [R]esume')
map('n', '<leader>s.', 'oldfiles', '[S]earch Recent Files ("." for repeat)')
map('n', '<leader>sc', 'commands', '[S]earch [C]ommands')
map('n', '<leader><leader>', 'buffers', '[ ] Find existing buffers')

vim.keymap.set('n', '<leader>sg', function()
  M.setup()
  require('telescope.builtin').live_grep { attach_mappings = require('custom.telescope').grep_attach_mappings() }
end, { desc = '[S]earch by [G]rep' })

vim.keymap.set('n', '<leader>/', function()
  M.setup()
  require('telescope.builtin').current_buffer_fuzzy_find(require('telescope.themes').get_dropdown {
    winblend = 10,
    previewer = false,
  })
end, { desc = '[/] Fuzzily search in current buffer' })

map('n', '<leader>s/', 'live_grep', '[S]earch [/] in Open Files', { grep_open_files = true, prompt_title = 'Live Grep in Open Files' })
vim.keymap.set('n', '<leader>sn', function()
  M.setup()
  require('telescope.builtin').find_files { cwd = vim.fn.stdpath 'config', follow = true }
end, { desc = '[S]earch [N]eovim files' })
vim.keymap.set('n', '<leader>st', function()
  M.setup()
  vim.cmd.TodoTelescope()
end, { desc = '[S]earch [T]odo comments' })

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('telescope-lsp-attach', { clear = true }),
  callback = function(event)
    local function lsp_map(lhs, picker, desc) vim.keymap.set('n', lhs, builtin(picker), { buffer = event.buf, desc = desc }) end
    lsp_map('grr', 'lsp_references', '[G]oto [R]eferences')
    lsp_map('gri', 'lsp_implementations', '[G]oto [I]mplementation')
    lsp_map('grd', 'lsp_definitions', '[G]oto [D]efinition')
    lsp_map('gO', 'lsp_document_symbols', 'Open Document Symbols')
    lsp_map('gW', 'lsp_dynamic_workspace_symbols', 'Open Workspace Symbols')
    lsp_map('grt', 'lsp_type_definitions', '[G]oto [T]ype Definition')
  end,
})

local function telescope_complete(_, line)
  M.setup()
  local builtin_list = vim.tbl_keys(require 'telescope.builtin')
  local extensions_list = vim.tbl_keys(require('telescope._extensions').manager)
  local parts = vim.split(line, '%s+')
  local n = #parts - 2
  if n == 0 then
    local commands = vim.iter({ builtin_list, extensions_list }):flatten():totable()
    table.sort(commands)
    return vim.tbl_filter(function(value) return vim.startswith(value, parts[2]) end, commands)
  end
  if n == 1 and vim.tbl_contains(extensions_list, parts[2]) then
    local commands = require('telescope.command').get_extensions_subcommand()[parts[2]] or {}
    table.sort(commands)
    return vim.tbl_filter(function(value) return vim.startswith(value, parts[3]) end, commands)
  end
  local options = vim.tbl_keys(require('telescope.config').values)
  table.sort(options)
  return vim.tbl_filter(function(value) return vim.startswith(value, parts[#parts]) end, options)
end

vim.api.nvim_create_user_command('Telescope', function(opts)
  M.setup()
  vim.cmd { cmd = 'Telescope', args = opts.fargs }
end, { nargs = '*', complete = telescope_complete, force = true, desc = 'Telescope picker (lazy)' })

vim.ui.select = function(...)
  vim.ui.select = original_ui_select
  M.setup()
  return vim.ui.select(...)
end

return M
