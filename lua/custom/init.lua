-- Personal configuration entry point.
--
-- Keep this module as the only custom hook in init.lua.  Core settings are
-- loaded first, followed by plugins in a deterministic order and optional
-- platform integrations last.

require 'custom.options'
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
