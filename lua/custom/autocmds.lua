-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

vim.api.nvim_create_autocmd('PackChanged', {
  group = group,
  callback = function(ev)
    if ev.data.spec.name ~= 'molten-nvim' then return end
    local kind = ev.data.kind
    if kind ~= 'install' and kind ~= 'update' then return end
    if not ev.data.active then vim.cmd.packadd 'molten-nvim' end

    local function update_remote_plugins()
      local ok, err = pcall(vim.cmd.UpdateRemotePlugins)
      if not ok then
        vim.notify(
          'Molten remote plugin registration failed. Install the notebook Python dependencies, then run :UpdateRemotePlugins.\n' .. tostring(err),
          vim.log.levels.ERROR
        )
      end
    end
    if vim.v.vim_did_enter == 1 then
      vim.schedule(update_remote_plugins)
    else
      vim.api.nvim_create_autocmd('VimEnter', { once = true, callback = update_remote_plugins })
    end
  end,
})

if vim.fn.has 'win32' == 1 then
  -- Only Qoder's Ctrl+X scratch file needs a console input handoff.
  local file = vim.v.vim_did_enter == 0 and vim.fn.argc() == 1 and vim.fn.argv(0)
  if file and file:match '[/\\]qoder%-cli%-edit%-[^/\\]+[/\\]buffer%.md$' then require('custom.platform.qoder').release_input() end

  -- Codex may leave Win32 key reports enabled in the Windows Terminal pane.
  -- Use VT keys while editing and leave them enabled for the next TUI.
  if vim.env.WT_SESSION then
    vim.api.nvim_create_autocmd({ 'UIEnter', 'VimLeavePre' }, {
      group = group,
      desc = 'Disable Win32 key reports in Windows Terminal',
      callback = function()
        if vim.api.nvim_ui_send then vim.api.nvim_ui_send '\027[?9001l' end
      end,
    })
  end
end

-- Remember where regular files were being read without involving a session
-- plugin.  ShaDa supplies the last cursor mark, while views also preserve the
-- window's scroll position and manual folds on subsequent visits.
vim.opt.viewoptions = { 'folds', 'cursor' }

local is_win = vim.fn.has 'win32' == 1
local skip_view_filetypes = {
  gitcommit = true,
  gitrebase = true,
  hgcommit = true,
  svn = true,
}

local function normalize_path(path)
  path = vim.fs.normalize(vim.uv.fs_realpath(path) or path):gsub('/+$', '')
  return is_win and path:lower() or path
end

local function is_ephemeral_path(path)
  local normalized = normalize_path(path)
  for _, pattern in ipairs {
    '/%.git/commit_editmsg$',
    '/%.git/merge_msg$',
    '/%.git/squash_msg$',
    '/%.git/tag_editmsg$',
    '/%.git/rebase%-merge/',
    '/%.git/rebase%-apply/',
    '/%.codex/editor/',
    '/qoder%-cli%-edit%-',
  } do
    if normalized:match(pattern) then return true end
  end
  if vim.g.custom_view_allow_temp then return false end
  local tmpdir = vim.uv.os_tmpdir()
  if tmpdir and tmpdir ~= '' then
    local root = normalize_path(tmpdir)
    if normalized == root or normalized:sub(1, #root + 1) == root .. '/' then return true end
  end
  if not is_win and (normalized:sub(1, 5) == '/tmp/' or normalized:sub(1, 13) == '/private/tmp/') then return true end
  return false
end

local function is_regular_file(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return false end
  if skip_view_filetypes[vim.bo[buf].filetype] then return false end
  local name = vim.api.nvim_buf_get_name(buf)
  return name ~= '' and not is_ephemeral_path(name)
end

local function save_view(win)
  local buf = vim.api.nvim_win_get_buf(win)
  if not is_regular_file(buf) then return end
  vim.api.nvim_win_call(win, function() pcall(vim.cmd.mkview, { mods = { silent = true } }) end)
end

vim.api.nvim_create_autocmd('BufWinLeave', {
  group = group,
  desc = 'Save file cursor, scroll and fold view',
  callback = function(args)
    -- BufWinLeave can refer to a buffer other than the current one, notably
    -- during shutdown. Never write the current file's view for that event.
    local win = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_buf(win) ~= args.buf then win = vim.fn.win_findbuf(args.buf)[1] end
    if win then save_view(win) end
  end,
})

local function restore_view(buf)
  if not is_regular_file(buf) or vim.api.nvim_get_current_buf() ~= buf then return end

  -- Load after modelines and filetype setup. A missing or broken view must
  -- not discard ShaDa's position, even if sourcing it already moved us.
  local mark = vim.api.nvim_buf_get_mark(buf, '"')
  local ok = pcall(vim.cmd.loadview, { mods = { silent = true } })
  if not ok and mark[1] > 0 then
    local row = math.min(mark[1], vim.api.nvim_buf_line_count(buf))
    pcall(vim.api.nvim_win_set_cursor, 0, { row, mark[2] })
    vim.cmd 'silent! normal! zv'
  end
  -- Mark the attempt itself: the VimEnter fallback must skip this buffer even
  -- when loadview failed or restored the cursor to (1, 0).
  vim.b[buf].custom_view_restored = true
end

vim.api.nvim_create_autocmd('BufWinEnter', {
  group = group,
  desc = 'Restore file cursor, scroll and fold view',
  callback = function(args) restore_view(args.buf) end,
})

vim.api.nvim_create_autocmd('VimEnter', {
  group = group,
  once = true,
  desc = 'Restore command-line files loaded before file autocommands',
  callback = function()
    -- Explicit startup commands and sessions own their requested position.
    for _, arg in ipairs(vim.v.argv) do
      if arg:sub(1, 1) == '+' or arg == '-c' or arg == '-S' or arg:match '^%-c.' or arg:match '^%-S.' then return end
    end
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local buf = vim.api.nvim_win_get_buf(win)
      local cursor = vim.api.nvim_win_get_cursor(win)
      if not vim.b[buf].custom_view_restored and cursor[1] == 1 and cursor[2] == 0 then vim.api.nvim_win_call(win, function() restore_view(buf) end) end
    end
  end,
})

vim.api.nvim_create_autocmd('VimLeavePre', {
  group = group,
  desc = 'Save every visible file view before shutdown',
  callback = function()
    local current = vim.api.nvim_get_current_win()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if win ~= current then save_view(win) end
    end
    -- If a file has several windows, remember the one being used at exit.
    save_view(current)
  end,
})

-- Parse Markdown structure instead of guessing where nested code and links end.
-- Only inject the inline grammar: prose formatting does not need code parsers.
local function protected_spans(lines)
  assert(vim.treesitter.language.add 'markdown_inline', 'Markdown inline parser unavailable')
  local source = table.concat(lines, '\n')
  local parser = vim.treesitter.get_string_parser(source, 'markdown', {
    injections = {
      markdown = '([(inline) (pipe_table_cell)] @injection.content (#set! injection.language "markdown_inline"))',
      markdown_inline = '',
    },
  })
  local blocks = {
    fenced_code_block = true,
    indented_code_block = true,
    link_reference_definition = true,
    html_block = true,
    minus_metadata = true,
    plus_metadata = true,
  }
  local inlines = {
    code_span = true,
    inline_link = true,
    image = true,
    full_reference_link = true,
    collapsed_reference_link = true,
    uri_autolink = true,
    email_autolink = true,
  }
  local spans, references = {}, {}
  local function label(node)
    local text = vim.treesitter.get_node_text(node, source):sub(2, -2)
    return vim.fn.tolower(vim.trim(text:gsub('%s+', ' ')))
  end
  local function protect(node, whole_lines)
    local first, col, last, end_col = node:range()
    for row = first, last do
      local line = lines[row + 1]
      if line and (row < last or end_col > 0) then
        local a = whole_lines and 1 or (row == first and col + 1 or 1)
        local b = whole_lines and #line or (row == last and end_col or #line)
        if b >= a then
          spans[row + 1] = spans[row + 1] or {}
          table.insert(spans[row + 1], { a, b })
        end
      end
    end
  end
  local function visit(node, block)
    if block and node:type() == 'link_reference_definition' then
      for child in node:iter_children() do
        if child:type() == 'link_label' then references[label(child)] = true end
      end
    end
    if block and blocks[node:type()] or not block and (inlines[node:type()] or node:type() == 'shortcut_link' and references[label(node)]) then
      protect(node, block)
    else
      for child in node:iter_children() do
        visit(child, block)
      end
    end
  end
  local trees = parser:parse(true)
  visit(trees[1]:root(), true)
  parser:for_each_tree(function(tree, language)
    if language:lang() == 'markdown_inline' then visit(tree:root(), false) end
  end)
  return spans
end

local function pangu_prose(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  -- Reserved placeholders or unavailable grammars must never risk rewriting code.
  for _, line in ipairs(lines) do
    if line:find '[\1\2]' then return end
  end
  local ok, spans = pcall(protected_spans, lines)
  if not ok then return end

  local hidden, masked = {}, {}
  for row, line in ipairs(lines) do
    local ranges = spans[row] or {}
    -- Preserve draft links with empty destinations even when the grammar treats
    -- nested labels as plain text instead of a valid inline_link.
    for col, link in line:gmatch '()(%b[]%b())' do
      ranges[#ranges + 1] = { col, col + #link - 1 }
    end
    -- Pangu also rewrites backslashes after CJK characters.
    for col in line:gmatch '()\\' do
      ranges[#ranges + 1] = { col, col }
    end
    table.sort(ranges, function(a, b) return a[1] < b[1] end)
    local merged = {}
    for _, range in ipairs(ranges) do
      local previous = merged[#merged]
      if previous and range[1] <= previous[2] + 1 then
        previous[2] = math.max(previous[2], range[2])
      else
        merged[#merged + 1] = { range[1], range[2] }
      end
    end
    local parts, cursor = {}, 1
    for _, range in ipairs(merged) do
      hidden[#hidden + 1] = line:sub(range[1], range[2])
      parts[#parts + 1] = line:sub(cursor, range[1] - 1)
      parts[#parts + 1] = '\1' .. #hidden .. '\2'
      cursor = range[2] + 1
    end
    parts[#parts + 1] = line:sub(cursor)
    masked[row] = table.concat(parts)
  end

  -- Run Pangu in an isolated scratch buffer so unchanged saves or midway
  -- errors never touch the user's buffer or leak placeholder characters.
  local scratch = vim.api.nvim_create_buf(false, true)
  local ran, formatted = pcall(vim.api.nvim_buf_call, scratch, function()
    vim.api.nvim_buf_set_lines(scratch, 0, -1, false, masked)
    vim.cmd '%call PanGuSpacingCore("RANGE")'
    return vim.api.nvim_buf_get_lines(scratch, 0, -1, false)
  end)
  if vim.api.nvim_buf_is_valid(scratch) then vim.api.nvim_buf_delete(scratch, { force = true }) end
  if not ran then error(formatted) end

  if next(hidden) then
    for row, line in ipairs(formatted) do
      formatted[row] = line:gsub('\1(%d+)\2', function(index) return assert(hidden[tonumber(index)], 'Pangu lost a protected Markdown span') end)
    end
  end
  if vim.deep_equal(formatted, lines) then return end

  local view = vim.fn.winsaveview()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, formatted)
  vim.fn.winrestview(view)
end

-- Apply Pangu spacing to Markdown prose on save.
vim.api.nvim_create_autocmd('BufWritePre', {
  group = group,
  desc = 'Normalize CJK and Latin spacing in Markdown',
  callback = function(event)
    local opts = vim.bo[event.buf]
    if opts.filetype ~= 'markdown' or opts.buftype ~= '' or opts.binary or not opts.modifiable then return end
    if vim.api.nvim_buf_get_name(event.buf):lower():match '%.ipynb$' then return end
    if vim.fn.exists '*PanGuSpacingCore' ~= 1 then return end
    pangu_prose(event.buf)
  end,
})
