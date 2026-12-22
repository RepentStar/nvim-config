local sessions = require 'mini.sessions'

sessions.setup {
  autoread = false,
  autowrite = true,
  directory = vim.fs.joinpath(vim.fn.stdpath 'data', 'session'),
  file = '',
}

local function save_session()
  vim.ui.input({ prompt = 'Global session name: ' }, function(name)
    name = name and vim.trim(name) or ''
    if name == '' then return end
    if name:find '[/\\]' then
      vim.notify('Session name must be a file name', vim.log.levels.WARN)
      return
    end
    if not name:lower():match '%.vim$' then name = name .. '.vim' end
    sessions.write(name)
  end)
end

vim.keymap.set('n', '<leader>ws', save_session, { desc = 'Write named session' })
vim.keymap.set('n', '<leader>wr', function() sessions.select 'read' end, { desc = 'Read session' })
vim.keymap.set('n', '<leader>wd', function() sessions.select 'delete' end, { desc = 'Delete session' })
require('which-key').add { { '<leader>w', group = '[W]orkspace sessions' } }
