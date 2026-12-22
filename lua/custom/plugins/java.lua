-- Java IDE support: project-aware jdtls, DAP main classes and JUnit/TestNG.

local gh = require('custom.util').gh
local java_runtime = require 'custom.java'
local toolchains = require 'custom.toolchains'
-- Current jdtls/Eclipse bundles require JavaSE 25 even though the launcher
-- still accepts Java 21. Project source/target versions are independent.
local jdtls_minimum = 25

local mason_packages = vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'packages')
local root_markers = {
  'gradlew',
  'gradlew.bat',
  'mvnw',
  'mvnw.cmd',
  'pom.xml',
  'build.gradle',
  'build.gradle.kts',
  'settings.gradle',
  'settings.gradle.kts',
  '.git',
}

local function add_glob(results, pattern)
  for _, path in ipairs(vim.split(vim.fn.glob(pattern, true), '\n', { trimempty = true })) do
    results[#results + 1] = path
  end
end

local function extension_bundles()
  local bundles = {}
  add_glob(bundles, vim.fs.joinpath(mason_packages, 'java-debug-adapter', 'extension', 'server', 'com.microsoft.java.debug.plugin-*.jar'))

  -- Recent java-test packages ship dependencies already provided by jdtls
  -- (notably ASM). Installing the same bundle/version from a second path fails.
  local builtin_jars, provided = {}, {}
  add_glob(builtin_jars, vim.fs.joinpath(mason_packages, 'jdtls', 'plugins', '*.jar'))
  for _, path in ipairs(builtin_jars) do
    provided[vim.fs.basename(path)] = true
  end

  local excluded = {
    ['com.microsoft.java.test.runner-jar-with-dependencies.jar'] = true,
    ['jacocoagent.jar'] = true,
  }
  local test_jars = {}
  add_glob(test_jars, vim.fs.joinpath(mason_packages, 'java-test', 'extension', 'server', '*.jar'))
  for _, path in ipairs(test_jars) do
    local name = vim.fs.basename(path)
    if not excluded[name] and not provided[name] then bundles[#bundles + 1] = path end
  end
  return bundles
end

local function java_root(buf)
  local root = vim.fs.root(buf, root_markers)
  if root then return vim.fs.normalize(root) end

  local name = vim.api.nvim_buf_get_name(buf)
  local directory = vim.fs.normalize(name ~= '' and vim.fs.dirname(name) or vim.fn.getcwd())
  if name == '' then return directory end

  -- Unmanaged projects have no build markers. Infer their source root from
  -- the package, but only when every directory component actually matches.
  local source = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
  source = source:gsub('/%*.-%*/', ' '):gsub('//[^\n]*', '')
  local package_name = source:match '^%s*package%s+([%w_$.%s]+)%s*;'
  if package_name then
    local parts = vim.split((package_name:gsub('%s+', '')), '.', { plain = true })
    local candidate = directory
    for index = #parts, 1, -1 do
      if not parts[index]:match '^[%a_$][%w_$]*$' or vim.fs.basename(candidate) ~= parts[index] then return directory end
      candidate = vim.fs.dirname(candidate)
    end
    return candidate, true
  end
  return directory
end

local function workspace_dir(root)
  local project = vim.fs.basename(root)
  local hash = vim.fn.sha256(root):sub(1, 12)
  return vim.fs.joinpath(vim.fn.stdpath 'cache', 'jdtls-workspaces', project .. '-' .. hash)
end

local function map_java(buf, keys, action, desc) vim.keymap.set('n', keys, action, { buffer = buf, desc = 'Java: ' .. desc }) end

local function save_buffer()
  if vim.bo.modified and vim.bo.modifiable and vim.api.nvim_buf_get_name(0) ~= '' then vim.cmd.write() end
end

local function install_hint()
  if vim.fn.has 'win32' == 1 then return '可执行：winget install EclipseAdoptium.Temurin.25.JDK' end
  if vim.fn.has 'macunix' == 1 then return '可执行：brew install openjdk@25' end
  return '请使用系统包管理器安装 OpenJDK 25（例如 openjdk-25-jdk）。'
end

local function missing_runtime_message(minimum)
  return table.concat({
    ('未找到 JDK %d+；较旧的 JDK 不满足此操作。'):format(minimum),
    install_hint(),
    '请安装 JDK 25+，然后设置 JDTLS_JAVA_HOME（推荐）或 JAVA_HOME，',
    '也可以把 <JDK>/bin 加入 PATH；完成后重开 Java 文件。',
    '执行 :JavaHealth 可查看探测结果。',
  }, '\n')
end

local function java_health()
  local lines = { 'Java 支持检查：' }
  local jdtls = vim.fn.executable 'jdtls' == 1
  lines[#lines + 1] = ('  jdtls: %s'):format(jdtls and vim.fn.exepath 'jdtls' or '未安装（运行 :JavaSetup）')

  local runtimes = java_runtime.runtimes()
  local jdtls_runtime = java_runtime.find_runtime(jdtls_minimum, runtimes)
  if #runtimes == 0 then
    lines[#lines + 1] = '  JDK: 未找到（需要 JDK 25+ 才能启动 jdtls）'
  else
    for _, runtime in ipairs(runtimes) do
      lines[#lines + 1] = ('  JDK %s [%s]: %s'):format(runtime.major or '?', runtime.source, runtime.home)
    end
    lines[#lines + 1] = '  jdtls runtime (JDK 25+): ' .. (jdtls_runtime and jdtls_runtime.home or '缺少 JDK 25+')
  end
  local clients = vim.lsp.get_clients { bufnr = 0, name = 'jdtls' }
  if vim.bo.filetype == 'java' then
    lines[#lines + 1] = '  当前缓冲区 jdtls: ' .. (#clients > 0 and '已连接' or '未连接（启动中或启动失败）')
    lines[#lines + 1] = '  workspace: ' .. workspace_dir(java_root(0))
  end
  lines[#lines + 1] = '  LSP log: ' .. vim.lsp.log.get_filename()
  lines[#lines + 1] = ('  debug/test bundles: %d'):format(#extension_bundles())
  local ready = jdtls and jdtls_runtime ~= nil and #extension_bundles() >= 2
  if vim.bo.filetype == 'java' and #clients == 0 then ready = false end
  vim.notify(table.concat(lines, '\n'), ready and vim.log.levels.INFO or vim.log.levels.WARN, { title = 'JavaHealth' })
end

local function java_setup()
  if vim.fn.executable 'jdtls' ~= 1 or #extension_bundles() < 2 then
    local ok, err = pcall(function() vim.cmd.MasonInstall { args = toolchains.java_tools() } end)
    if ok then
      vim.notify('正在安装 Java 工具；完成后请重开 Java 文件', vim.log.levels.INFO)
    else
      vim.notify(':MasonInstall 不可用，请检查 Mason 配置：' .. tostring(err), vim.log.levels.ERROR)
    end
  end
  if not java_runtime.find_runtime(jdtls_minimum) then vim.notify(missing_runtime_message(jdtls_minimum), vim.log.levels.WARN, { title = 'JavaSetup' }) end
  java_health()
end

local function refresh_java()
  java_runtime.clear_cache()
  toolchains.clear_cache()
end

vim.api.nvim_create_user_command('JavaHealth', function()
  refresh_java()
  java_health()
end, { desc = 'Check Java/JDTLS runtime and extensions' })
vim.api.nvim_create_user_command('JavaSetup', function()
  refresh_java()
  java_setup()
end, { desc = 'Install/check the tools required for Java development' })

local function run_source_file()
  if not java_runtime.find_runtime(11) then
    vim.notify(missing_runtime_message(11), vim.log.levels.ERROR, { title = 'Java' })
    return
  end
  require('custom.plugins.runner').setup()
  vim.cmd.RunFile()
end

local function dap_main(no_debug)
  save_buffer()
  require('custom.plugins.debug').setup()
  local ok, jdtls_dap = pcall(require, 'jdtls.dap')
  if not ok then
    vim.notify('Java 调试组件尚未加载；请运行 :JavaSetup 后重启 Neovim', vim.log.levels.ERROR)
    return
  end

  jdtls_dap.setup_dap_main_class_configs {
    config_overrides = { noDebug = no_debug },
    on_ready = function() require('dap').continue() end,
  }
end

local function setup_fallback_maps(buf)
  map_java(buf, '<leader>Jr', function()
    vim.notify('jdtls 不可用，回退到当前 Java 源文件运行', vim.log.levels.WARN)
    run_source_file()
  end, '[R]un source file (fallback)')
  map_java(buf, '<leader>Jh', java_health, '[H]ealth')
  map_java(buf, '<leader>Js', java_setup, '[S]etup')
  local needs_jdtls = function() vim.notify('此操作需要 jdtls；执行 :JavaSetup 后重开 Java 文件', vim.log.levels.WARN) end
  map_java(buf, '<leader>Jo', needs_jdtls, '[O]rganize imports (requires jdtls)')
  map_java(buf, '<leader>Ju', needs_jdtls, '[U]pdate project config (requires jdtls)')
  map_java(buf, '<leader>Jv', needs_jdtls, 'Select project runtime (requires jdtls)')
end

local function setup_java(buf, runtimes)
  local root, inferred_source_root = java_root(buf)
  local clients = vim.lsp.get_clients { bufnr = buf, name = 'jdtls' }
  if #clients > 0 and vim.iter(clients):all(function(client) return client.config.root_dir == root end) then return end
  setup_fallback_maps(buf)

  if vim.fn.executable 'jdtls' ~= 1 then
    vim.notify('jdtls 尚未安装；可先用 <leader>rf 运行单文件，执行 :JavaSetup 安装完整支持', vim.log.levels.WARN)
    return
  end

  local runtime = java_runtime.find_runtime(jdtls_minimum, runtimes)
  if not runtime then
    vim.notify(
      '未找到 JDK 25+，jdtls 未启动；<leader>rf 仍可使用已有 Java 11+ 运行单文件。执行 :JavaHealth 查看详情',
      vim.log.levels.WARN
    )
    return
  end

  -- A new file may acquire its package after FileType has already fired.
  -- Move only this buffer; other files may still need the old client.
  for _, client in ipairs(clients) do
    if client.config.root_dir ~= root then
      vim.lsp.buf_detach_client(buf, client.id)
      if next(client.attached_buffers) == nil then client:stop() end
    end
  end
  vim.pack.add { gh 'mfussenegger/nvim-jdtls' }
  local jdtls = require 'jdtls'
  local config = {
    name = 'jdtls',
    cmd = {
      vim.fn.exepath 'jdtls',
      '-data',
      workspace_dir(root),
      -- Keep Equinox's writable state out of the installation and user.home.
      '-configuration',
      vim.fs.joinpath(workspace_dir(root), 'configuration'),
    },
    capabilities = require('blink.cmp').get_lsp_capabilities(),
    cmd_env = {
      JAVA_HOME = runtime.home,
      PATH = vim.fs.joinpath(runtime.home, 'bin') .. (vim.fn.has 'win32' == 1 and ';' or ':') .. (vim.env.PATH or ''),
    },
    root_dir = root,
    -- Full snapshots avoid accumulating a server/client document mismatch.
    flags = { allow_incremental_sync = false },
    handlers = {
      ['textDocument/publishDiagnostics'] = function(err, result, ctx, opts)
        -- The old server can finish a validation after this buffer moves.
        local buf = result and vim.fn.bufnr(vim.uri_to_fname(result.uri)) or -1
        if buf ~= -1 and not vim.lsp.buf_is_attached(buf, ctx.client_id) then return end
        return vim.lsp.handlers['textDocument/publishDiagnostics'](err, result, ctx, opts)
      end,
    },
    on_init = function(client) require('custom.java_formatting').attach(client) end,
    settings = {
      java = {
        configuration = { updateBuildConfiguration = 'interactive' },
        eclipse = { downloadSources = true },
        implementationsCodeLens = { enabled = true },
        inlayHints = { parameterNames = { enabled = 'all' } },
        maven = { downloadSources = true },
        -- Do not let jdtls infer each package directory as a source folder.
        project = inferred_source_root and { sourcePaths = { '.' } } or nil,
        referencesCodeLens = { enabled = true },
        signatureHelp = { enabled = true },
      },
    },
    init_options = { bundles = extension_bundles() },
    on_attach = function(_, attached_buf)
      -- Java-specific execution. The generic <leader>r mappings stay untouched.
      map_java(attached_buf, '<leader>Jr', function() dap_main(true) end, '[R]un main class')
      map_java(attached_buf, '<leader>Jt', function()
        save_buffer()
        jdtls.test_nearest_method { config_overrides = { noDebug = true } }
      end, 'Run nearest [T]est')
      map_java(attached_buf, '<leader>JT', function()
        save_buffer()
        jdtls.test_class { config_overrides = { noDebug = true } }
      end, 'Run [T]est class')

      -- Debug group.
      map_java(attached_buf, '<leader>dj', function() dap_main(false) end, 'Debug main class')
      map_java(attached_buf, '<leader>dt', function()
        save_buffer()
        jdtls.test_nearest_method()
      end, 'Debug nearest test')
      map_java(attached_buf, '<leader>dT', function()
        save_buffer()
        jdtls.test_class()
      end, 'Debug test class')

      -- Java maintenance group.
      map_java(attached_buf, '<leader>Jo', jdtls.organize_imports, '[O]rganize imports')
      map_java(attached_buf, '<leader>Ju', '<cmd>JdtUpdateConfig<CR>', '[U]pdate project config')
      map_java(attached_buf, '<leader>Jv', '<cmd>JdtSetRuntime<CR>', 'Select project runtime')
    end,
  }
  jdtls.start_or_attach(config, { dap = { hotcodereplace = 'auto' } })
end

local function start_java(args)
  local buf = args.buf
  if vim.bo[buf].filetype ~= 'java' then return end
  if #vim.lsp.get_clients { bufnr = buf, name = 'jdtls' } == 0 then setup_fallback_maps(buf) end
  if not toolchains.enabled 'java' then return end
  if vim.fn.executable 'jdtls' ~= 1 then
    setup_java(buf, {})
    return
  end
  local name = vim.api.nvim_buf_get_name(buf)
  java_runtime.runtimes_async(function(runtimes)
    if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].filetype ~= 'java' or vim.api.nvim_buf_get_name(buf) ~= name then return end
    vim.api.nvim_buf_call(buf, function() setup_java(buf, runtimes) end)
  end)
end

local java_group = vim.api.nvim_create_augroup('custom-java-jdtls', { clear = true })
vim.api.nvim_create_autocmd('FileType', {
  group = java_group,
  pattern = 'java',
  callback = start_java,
  desc = 'Start or attach jdtls for Java projects',
})
vim.api.nvim_create_autocmd('BufWritePost', {
  group = java_group,
  pattern = '*.java',
  callback = start_java,
  desc = 'Recheck Java project root after saving a package declaration',
})

pcall(function()
  local is_java_buffer = function() return vim.bo.filetype == 'java' end
  require('which-key').add {
    { '<leader>J', group = '[J]ava', cond = is_java_buffer },
    { '<leader>dj', desc = 'Java: Debug main class', cond = is_java_buffer },
    { '<leader>dt', desc = 'Java: Debug nearest test', cond = is_java_buffer },
    { '<leader>dT', desc = 'Java: Debug test class', cond = is_java_buffer },
    { '<leader>Jh', desc = '[H]ealth', cond = is_java_buffer },
    { '<leader>Jo', desc = '[O]rganize imports', cond = is_java_buffer },
    { '<leader>Jr', desc = '[R]un main class', cond = is_java_buffer },
    { '<leader>Js', desc = '[S]etup', cond = is_java_buffer },
    { '<leader>Jt', desc = 'Run nearest [T]est', cond = is_java_buffer },
    { '<leader>JT', desc = 'Run [T]est class', cond = is_java_buffer },
    { '<leader>Ju', desc = '[U]pdate project config', cond = is_java_buffer },
    { '<leader>Jv', desc = 'Select project runtime', cond = is_java_buffer },
  }
end)

return {
  extension_bundles = extension_bundles,
  java_root = java_root,
  workspace_dir = workspace_dir,
}
