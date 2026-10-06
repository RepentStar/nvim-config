-- Personal configuration entry point.
--
-- Personal options load before plugins in init.lua. The remaining personal
-- configuration is loaded here, with platform integrations last.

require 'custom.keymaps'
require 'custom.autocmds'
require 'custom.hex'

local toolchains = require 'custom.toolchains'

vim.api.nvim_create_user_command(
  'ToolchainInfo',
  function() vim.notify(table.concat(toolchains.summary(), '\n'), vim.log.levels.INFO, { title = 'ToolchainInfo' }) end,
  { desc = 'Show detected language toolchains and automatic installs' }
)

local plugins = {
  'buffers',
  'debug',
  'editing',
  'formatting',
  'git',
  'lint',
  'markdown',
  'minimap',
  'motion',
  'terminal',
  'runner',
  'spectre',
}

if toolchains.enabled 'node' then plugins[#plugins + 1] = 'copilot' end
if toolchains.enabled 'java' then plugins[#plugins + 1] = 'java' end
if toolchains.enabled 'python' then plugins[#plugins + 1] = 'notebook' end
if toolchains.enabled 'rust' then plugins[#plugins + 1] = 'rust' end

for _, plugin in ipairs(plugins) do
  require('custom.plugins.' .. plugin)
end

require 'custom.platform.rime'
