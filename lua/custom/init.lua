-- Personal configuration entry point.
--
-- Personal options and autocommands load before plugins in init.lua. The
-- remaining personal configuration loads here, with platform integrations last.

require 'custom.keymaps'
require 'custom.hex'

local toolchains = require 'custom.toolchains'

vim.api.nvim_create_user_command(
  'ToolchainInfo',
  function() vim.notify(table.concat(toolchains.summary(), '\n'), vim.log.levels.INFO, { title = 'ToolchainInfo' }) end,
  { desc = 'Show detected language toolchains and automatic installs' }
)

-- You can add your own plugins here or in other files in this directory!
-- See the kickstart.nvim README for more information.
-- Upstream's convenience loader iterates over all Lua files in the plugins directory.
-- `vim.fs.dir()` iteration order is unspecified and must not be relied upon.
-- Keep explicit ordering and toolchain selection here instead.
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
