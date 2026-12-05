-- GitHub's official Copilot plugin. Use its bundled language server so
-- startup never needs to download or change ACLs on a native executable.

if not require('custom.toolchains').copilot_supported() then return end

vim.g.copilot_no_tab_map = true
vim.g.copilot_version = false
-- Node.js 22.11 still gates node:sqlite behind this flag.  The bundled
-- Copilot language server imports it for workspace indexing.
vim.g.copilot_node_command = { 'node', '--no-warnings', '--experimental-sqlite' }

vim.pack.add { 'https://github.com/github/copilot.vim' }

local map = vim.keymap.set

map('i', '<M-l>', 'copilot#Accept("")', { expr = true, replace_keycodes = false, silent = true, desc = 'Accept Copilot suggestion' })
map('i', '<M-w>', '<Plug>(copilot-accept-word)', { desc = 'Accept Copilot word' })
map('i', '<M-j>', '<Plug>(copilot-accept-line)', { desc = 'Accept Copilot line' })

map('n', '<leader>tc', function()
  if vim.g.copilot_enabled == false or vim.g.copilot_enabled == 0 then
    vim.cmd 'Copilot enable'
  else
    vim.cmd 'Copilot disable'
  end
end, { desc = '[T]oggle [C]opilot globally' })

map('n', '<leader>ta', function()
  local enabled = vim.b.copilot_enabled
  vim.b.copilot_enabled = enabled == false or enabled == 0
  vim.cmd 'silent! call copilot#Clear()'
  vim.notify('Copilot ' .. (vim.b.copilot_enabled and 'enabled' or 'disabled') .. ' for this buffer')
end, { desc = '[T]oggle Copilot for current buffer' })

map('n', '<leader>tp', '<cmd>Copilot panel<CR>', { desc = 'Open Copilot [P]anel' })
