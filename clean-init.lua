--[[
Clean 'init.lua' with minimal QoL settings for fast file editing.
In Linux, this is aliased to `vim` in .bashrc (`alias vim='nvim -u clean-init.lua'`)

'GLOBAL' items should work when running in VS Code; all others come after an 'EJECT'
  block which returns early if VS Code environment is detected.
--]]

---------- GLOBAL SETTINGS -----------------------------------------------------

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

vim.schedule(function() vim.o.clipboard = 'unnamedplus' end)

vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.timeoutlen = 300

vim.o.inccommand = 'split'

---------- GLOBAL AUTOCOMMANDS -------------------------------------------------

vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking text',
  group = vim.api.nvim_create_augroup('highlight-yank', { clear = true }),
  callback = function() vim.hl.hl_op() end,
})

---------- GLOBAL KEYMAPS ------------------------------------------------------

vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')
-- Make Control+Backspace in Insert mode work like Windows (delete word to the left)
vim.keymap.set('i', '<C-BS>', '<Space><Esc>cb<Del>')
-- Same as above, but make it work in Windows Neovim
vim.keymap.set('i', '<C-h>', '<Space><Esc>cb<Del>')

---------- VS CODE EJECT -------------------------------------------------------
-- If running in VS Code, configure custom keymaps and stop here.
if vim.g.vscode then
  local vscode = require 'vscode'

  vim.keymap.set('n', '<C-h>', function() vscode.action 'workbench.action.navigateLeft' end)
  vim.keymap.set('n', '<C-l>', function() vscode.action 'workbench.action.navigateRight' end)
  vim.keymap.set('n', '<C-j>', function() vscode.action 'workbench.action.navigateDown' end)
  vim.keymap.set('n', '<C-k>', function() vscode.action 'workbench.action.navigateUp' end)

  return
end

---------- SETTINGS ------------------------------------------------------------

vim.g.have_nerd_font = true

vim.o.breakindent = true

vim.o.updatetime = 250

---------- OPTIONS -------------------------------------------------------------

vim.o.number = true
vim.o.relativenumber = true

vim.o.mouse = ''

vim.o.undofile = true

vim.o.splitright = true
vim.o.splitbelow = true

vim.o.cursorline = false

vim.o.scrolloff = 10

vim.o.expandtab = false
vim.o.tabstop = 2
vim.o.shiftwidth = 0
vim.o.softtabstop = -1

vim.o.confirm = true

vim.cmd 'autocmd TermOpen * startinsert'

---------- MARKDOWN HIGHLIGHTS -------------------------------------------------
-- Used to colorize markdown headers with the default colorscheme

---@param source string
---@return vim.api.keyset.highlight
-- Take in the colorscheme's named style and bold it.
local function markdown_heading_style(source)
  local source_style = vim.api.nvim_get_hl(0, { name = source, link = false })

  return {
    fg = source_style.fg,
    ctermfg = source_style.ctermfg,
    bold = true,
    cterm = { bold = true },
  }
end

-- 'String' uses the default colorscheme's green color
local heading_green = markdown_heading_style 'String'
-- 'Identifier' uses the default colorscheme's blue color
local heading_blue = markdown_heading_style 'Identifier'

vim.api.nvim_set_hl(0, '@markup.heading.1.markdown', heading_green)

for level = 2, 6 do
  vim.api.nvim_set_hl(0, ('@markup.heading.%d.markdown'):format(level), heading_blue)
end

---------- MARKDOWN TABLES -----------------------------------------------------
-- Add display-only padding. Leave the source visible while editing a table.
do
  local api = vim.api
  local ns = api.nvim_create_namespace 'markdown-tables'
  local group = api.nvim_create_augroup('markdown-tables', { clear = true })
  local query

  local function pad(buf, row, col, count, char)
    if count <= 0 then return end
    api.nvim_buf_set_extmark(buf, ns, row, col, {
      virt_text = { { (char or ' '):rep(count), 'Normal' } },
      virt_text_pos = 'inline',
    })
  end

  local function render_table(buf, first, last)
    local rows, widths, align = {}, {}, {}
    local origin = 0
    for i, line in ipairs(api.nvim_buf_get_lines(buf, first, last, false)) do
      if line:find '\t' then return end -- Tab widths change as virtual padding shifts the text.
      -- Keep empty cells and existing spaces, which the parser can omit.
      local start = #line:match '^[ >]*'
      if line:sub(start + 1, start + 1) == '|' then start = start + 1 end
      origin = math.max(origin, start)
      local cells = {}
      rows[i] = cells
      local function add_cell(stop)
        local raw = line:sub(start + 1, stop)
        local text = vim.trim(raw)
        local col = #cells + 1
        local left = #raw:match '^ *'
        local right = #raw - left - #text
        local width = api.nvim_strwidth(raw)
        local required = width
        if i == 2 then
          align[col] = text
        else
          if left == 0 then required = required + 1 end
          if right == 0 then required = required + 1 end
        end
        widths[col] = math.max(widths[col] or 3, required)
        cells[col] = { start = start, stop = stop, left = left, right = right, width = width }
        start = stop + 1
      end
      -- Mask escaped bytes without shifting the byte offsets used by extmarks.
      for pipe in line:gsub('\\.', '  '):gmatch '()|' do
        if pipe > start then add_cell(pipe - 1) end
      end
      if line:find('%S', start + 1) then add_cell(#line) end
    end

    for i, cells in ipairs(rows) do
      local row = first + i - 1
      if cells[1] then pad(buf, row, 0, origin - cells[1].start) end
      for col, cell in ipairs(cells) do
        local extra = widths[col] - cell.width
        if i == 2 then
          pad(buf, row, cell.start + cell.left + 1, extra, '-')
        else
          local marker = align[col] or ''
          local space = extra + cell.left + cell.right
          local left = 1
          if marker:sub(-1) == ':' then
            left = marker:sub(1, 1) == ':' and math.floor(space / 2) or space - 1
          end
          local before = math.max(0, math.min(left - cell.left, extra))
          pad(buf, row, cell.start, before)
          pad(buf, row, cell.stop, extra - before)
        end
      end
    end
  end

  api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = 'markdown',
    callback = function(ev)
      local buf = ev.buf
      local ok, parser = pcall(vim.treesitter.get_parser, buf, 'markdown')
      if not ok or not parser then return end
      if not query then
        local valid, compiled = pcall(vim.treesitter.query.parse, 'markdown', '(pipe_table) @table')
        if not valid then return end
        query = compiled
      end
      local tick, ranges
      local function refresh()
        if tick == vim.b[buf].changedtick then return end
        local tree = parser:parse()[1]
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        ranges = {}
        for _, node in query:iter_captures(tree:root(), buf) do
          local first, _, last = node:range()
          ranges[first] = last
          render_table(buf, first, last)
        end
        tick = vim.b[buf].changedtick
      end

      api.nvim_clear_autocmds({ group = group, buf = buf })
      api.nvim_create_autocmd('FileType', {
        group = group,
        buf = buf,
        callback = function()
          api.nvim_buf_clear_namespace(buf, ns, 0, -1)
          api.nvim_clear_autocmds({ group = group, buf = buf })
        end,
      })
      api.nvim_create_autocmd('InsertEnter', {
        group = group,
        buf = buf,
        callback = function()
          local row = api.nvim_win_get_cursor(0)[1] - 1
          for first, last in pairs(ranges) do
            if row >= first and row < last then
              api.nvim_buf_clear_namespace(buf, ns, first, last)
              tick = nil
              break
            end
          end
        end,
      })
      -- ModeChanged also covers Ctrl-C, which skips InsertLeave.
      api.nvim_create_autocmd({ 'ModeChanged', 'TextChanged', 'BufWinEnter' }, {
        group = group,
        buf = buf,
        callback = function(event)
          if event.event ~= 'ModeChanged' or vim.v.event.new_mode == 'n' then refresh() end
        end,
      })
      refresh()
    end,
  })
end

---------- BLACK BACKGROUND ----------------------------------------------------

-- Set pure black background for colorscheme by default
vim.api.nvim_set_hl(0, 'Normal', { bg = '#000000', update = true })

---------- AUTOCOMMANDS --------------------------------------------------------

-- When 'clean-init.lua' is saved, auto-sync it to the Windows Neovim 'init.lua'
-- `pcall` to silently fail when running on Windows where the script doesn't exist
pcall(require, 'scripts.windows-init-sync')

---------- PLUGINS -------------------------------------------------------------

vim.pack.add {
  { src = 'https://github.com/folke/which-key.nvim', name = 'which-key' },
}

require('which-key').setup {
  preset = 'helix',
  delay = 0,
  win = { border = 'none' },
  spec = {
    -- Numbered list of current buffers
    { '<leader>b', group = 'buffers', expand = function() return require('which-key.extras').expand.buf() end },
    { '<leader>p', group = 'plugins' },
  },
}

---------- SIDEBAR -------------------------------------------------------------
local function is_sidebar(win)
  return vim.w[win].sidebar and vim.bo[vim.api.nvim_win_get_buf(win)].filetype == 'directory'
end

-- If sidebar is the last window, close it
vim.api.nvim_create_autocmd('WinEnter', {
  callback = function()
    if vim.fn.winnr('$') == 1 and is_sidebar(0) then vim.cmd.quit() end
  end,
})

-- Directory buffers can be shared with ordinary windows. Check the window at keypress.
local function open_entry(cmd, action)
  local path = vim.fs.joinpath(vim.api.nvim_buf_get_name(0), vim.api.nvim_get_current_line())
  if not vim.w.sidebar or vim.fn.isdirectory(path) == 1 then
    local native = vim.w.sidebar and 'open' or action
    vim.api.nvim_feedkeys(vim.keycode('<Plug>(nvim-dir-' .. native .. ')'), 'm', false)
    return
  end

  -- Focus the editor on the right so any new split also gets focus.
  local target = vim.fn.win_getid(vim.fn.winnr('l'))
  if target == vim.api.nvim_get_current_win() then return end
  vim.api.nvim_set_current_win(target)
  vim.api.nvim_cmd({ cmd = cmd, args = { path }, magic = { file = false, bar = false } }, {})
end

-- Wait for dir.lua to install its default mappings.
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'directory',
  callback = vim.schedule_wrap(function(ev)
    if not vim.api.nvim_buf_is_valid(ev.buf) then return end
    local opts = { buffer = ev.buf }
    vim.keymap.set('n', '<CR>', function() open_entry('edit', 'open') end, opts)
    vim.keymap.set('n', '<M-v>', function() open_entry('vsplit', 'vsplit') end, opts)
    vim.keymap.set('n', '<M-h>', function() open_entry('split', 'split') end, opts)
  end),
})

-- Create the sidebar
local function create_sidebar()
  -- Close if already open
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_sidebar(win) then
      vim.api.nvim_win_close(win, false)
      return
    end
  end

  local win = vim.api.nvim_open_win(0, false, {
    split = 'left',
    width = 30,
    style = 'minimal',
  })
  vim.api.nvim_win_call(win, function() vim.cmd.edit('.') end)
  vim.wo[win].winfixwidth = true
  vim.w[win].sidebar = true
end

-- Create the sidebar by default, but after Neovim launches
vim.api.nvim_create_autocmd('VimEnter', {
  callback = function()
    -- Only auto-open the sidebar if a file was passed at launch
    if vim.fn.argc() > 0 then vim.schedule(create_sidebar) end
  end,
  once = true,
})

---------- KEYMAPS -------------------------------------------------------------

vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'quickfix list' })

vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

-- Open the Neovim config directory in dir.lua
vim.keymap.set('n', '<leader>n', function() vim.cmd.edit(vim.fn.stdpath 'config') end, { desc = 'neovim files' })

-- Toggle the sidebar
vim.keymap.set('n', '<leader>s', function() create_sidebar() end, { desc = 'toggle sidebar' })

-- Package management
vim.keymap.set('n', '<leader>pl', function() vim.pack.update(nil, { offline = true }) end, { desc = 'list installed' })
vim.keymap.set('n', '<leader>pu', function() vim.pack.update() end, { desc = 'update all' })

-- Toggle text wrap, which is mainly for markdown tables.
vim.keymap.set('n', '<leader>w', function() vim.wo.wrap = not vim.wo.wrap
  if vim.wo.wrap then
    print 'text wrap enabled'
  else
    print 'text wrap disabled'
  end
end, { desc = 'toggle wordwrap' })

-- vim: ts=2 sts=-1 sw=2 et
