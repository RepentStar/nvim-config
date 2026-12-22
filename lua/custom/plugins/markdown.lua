-- Markdown rendering stays in the terminal; Treesitter handles fenced languages.
local gh = require('custom.util').gh
local M = {}
local initialized = false

function M.setup()
  if initialized then return end

  -- Set Vimscript options before vim.pack sources the plugins.
  vim.g.bullets_enabled_file_types = { 'markdown' }
  vim.g.bullets_enable_in_empty_buffers = 0
  vim.g.bullets_set_mappings = 0
  vim.g.bullets_custom_mappings = {
    { 'imap', '<CR>', '<Plug>(bullets-newline)' },
    { 'nmap', 'o', '<Plug>(bullets-newline)' },
    { 'imap', '<C-t>', '<Plug>(bullets-demote)' },
    { 'imap', '<C-d>', '<Plug>(bullets-promote)' },
  }
  vim.g.bullets_delete_last_bullet_if_empty = 1
  vim.g.bullets_renumber_on_change = 1
  vim.g.bullets_checkbox_markers = ' x'

  -- The default <leader>tm belongs to mini.map. Use explicit local mappings.
  vim.g.table_mode_map_prefix = '<leader>mt'
  vim.g.table_mode_disable_mappings = 1
  vim.g.table_mode_disable_tableize_mappings = 1
  vim.g.table_mode_corner = '|'
  -- Route idle alignment through the same GFM normalization as manual alignment.
  vim.g.table_mode_auto_align = 0

  local state_dir = vim.fn.stdpath 'state'
  local latex_disabled_file = vim.fs.joinpath(state_dir, 'markdown-latex-disabled')

  -- The plugin script configures and attaches the current buffer during pack.add.
  vim.g.render_markdown_config = {
    file_types = { 'markdown' },
    render_modes = { 'n', 'c', 'i' },
    debounce = 100,
    change_events = { 'BufWinEnter' }, -- Refresh buffers that were hidden when LaTeX was toggled.
    anti_conceal = { enabled = true },
    latex = {
      enabled = not vim.uv.fs_stat(latex_disabled_file),
      converter = { 'utftex', 'latex2text' },
      inline = true,
      block = true,
      highlight = 'RenderMarkdownMath',
      position = 'above',
      top_pad = 0,
      bottom_pad = 0,
    },
    code = { sign = false, style = 'full', width = 'block', left_pad = 1, right_pad = 1 },
    heading = { enabled = false }, -- Keep # markers visible at every heading level.
    -- Table mode edits the source; rendering keeps the same rows and columns.
    pipe_table = { style = 'normal' },
    win_options = { conceallevel = { default = vim.o.conceallevel, rendered = 2 } },
  }

  vim.pack.add {
    gh 'MeanderingProgrammer/render-markdown.nvim',
    gh 'bullets-vim/bullets.vim',
    gh 'dhruvasagar/vim-table-mode',
  }

  local image_preview_enabled = vim.env.WT_SESSION ~= nil and vim.fn.executable 'chafa' == 1
  if image_preview_enabled then
    vim.pack.add { gh 'ACupofAir/markdown-image-preview.nvim' }
    require('markdown-image-preview').setup { keymap = false }
  end

  vim.api.nvim_create_user_command('TableModeRealign', function() require('custom.markdown').realign() end, { force = true })
  vim.keymap.set('i', '<Plug>(custom-markdown-tableize)', '|<Esc><Cmd>lua require("custom.markdown").tableize()<CR>a')

  local renderer = require 'render-markdown'
  local function toggle_latex()
    local state = require 'render-markdown.state'
    local enabled = not state.config.latex.enabled
    local ok, err = pcall(function()
      if enabled then
        local removed, message, code = vim.uv.fs_unlink(latex_disabled_file)
        if not removed and code ~= 'ENOENT' then error(message, 0) end
      else
        vim.fn.mkdir(state_dir, 'p')
        if vim.fn.writefile({}, latex_disabled_file) ~= 0 then error(latex_disabled_file, 0) end
      end
    end)
    if not ok then
      vim.notify('保存 LaTeX 渲染状态失败：' .. err, vim.log.levels.ERROR)
      return
    end

    -- Update the default and cached configs in place to preserve each buffer's renderer state.
    state.config.latex.enabled = enabled
    for buf, config in pairs(state.cache) do
      config.latex.enabled = enabled
      if config.enabled and vim.api.nvim_buf_is_loaded(buf) then
        local debounce = config.debounce
        config.debounce = 0 -- Apply the toggle even during a pending debounced update.
        renderer.render { buf = buf }
        config.debounce = debounce
      end
    end
    vim.notify('LaTeX 渲染已' .. (enabled and '开启' or '关闭'))
  end

  local function setup_buffer(buf)
    local function map(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = 'Markdown: ' .. desc }) end
    map('n', '<leader>mr', '<Cmd>RenderMarkdown toggle<CR>', 'Toggle rendering')
    map('n', '<leader>ml', toggle_latex, 'Toggle LaTeX rendering')
    if image_preview_enabled then map('n', '<leader>mi', '<Cmd>MarkdownImagePreview<CR>', 'Preview image') end
    map('n', '<leader>mt', '<Cmd>TableModeToggle<CR>', 'Toggle table editing')
    map('n', '<leader>ma', '<Cmd>TableModeRealign<CR>', 'Align table')
    map('x', '<leader>mc', ':Tableize<CR>', 'Convert CSV selection to table')
    map('n', '<leader>mx', '<Plug>(bullets-toggle-checkbox)', 'Toggle checkbox')
    map({ 'n', 'x' }, '<leader>mn', '<Plug>(bullets-renumber)', 'Renumber list')
    map('i', '<C-CR>', '<CR>', 'Insert plain newline')
  end

  local group = vim.api.nvim_create_augroup('custom-markdown', { clear = true })
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = { 'TableModeEnabled', 'TableModeDisabled' },
    callback = function(event)
      if vim.bo.filetype ~= 'markdown' then return end
      if event.match == 'TableModeEnabled' then
        vim.keymap.set(
          'i',
          '|',
          function() return require('custom.markdown').insert_pipe() end,
          { buffer = true, expr = true, desc = 'Markdown: Align table separator' }
        )
      elseif vim.fn.maparg('|', 'i', false, true).desc == 'Markdown: Align table separator' then
        vim.keymap.del('i', '|', { buffer = true })
      end
    end,
  })
  vim.api.nvim_create_autocmd('CursorHold', {
    group = group,
    callback = function()
      if vim.bo.filetype == 'markdown' and vim.bo.modified and vim.fn['tablemode#IsActive']() == 1 then require('custom.markdown').realign() end
    end,
  })
  vim.api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = 'markdown',
    callback = function(event) setup_buffer(event.buf) end,
  })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == 'markdown' then
      vim.api.nvim_buf_call(buf, function() pcall(vim.cmd, 'doautocmd TextBulletsMappings FileType markdown') end)
      setup_buffer(buf)
    end
  end

  require('which-key').add { { '<leader>m', group = '[M]arkdown', mode = { 'n', 'x' } } }
  initialized = true
end

local bootstrap = vim.api.nvim_create_augroup('custom-markdown-bootstrap', { clear = true })
vim.api.nvim_create_autocmd('FileType', {
  group = bootstrap,
  pattern = 'markdown',
  callback = M.setup,
})
for _, buf in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == 'markdown' then
    M.setup()
    break
  end
end

return M
