local opts = { noremap = true, silent = true }

local term_opts = { silent = true }

-- Shorten function name
local keymap = vim.keymap.set

-- Merge a description into the shared opts table (without mutating it), so
-- which-key.nvim can show a label for keymaps below that reuse `opts`.
local function desc(text)
  return vim.tbl_extend("force", opts, { desc = text })
end

--Remap space as leader key
keymap("", "<Space>", "<Nop>", desc("Leader key (no-op)"))
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Modes
--   normal_mode = "n",
--   insert_mode = "i",
--   visual_mode = "v",
--   visual_block_mode = "x",
--   term_mode = "t",
--   command_mode = "c",

-- Resize with arrows
-- keymap("n", "<C-Up>", ":resize -2<CR>", opts)
-- keymap("n", "<C-Down>", ":resize +2<CR>", opts)
-- keymap("n", "<C-Left>", ":vertical resize -2<CR>", opts)
-- keymap("n", "<C-Right>", ":vertical resize +2<CR>", opts)

-- Navigate buffers
-- keymap("n", "<A-l>", ":bnext<CR>", opts)
-- keymap("n", "<A-h>", ":bprevious<CR>", opts)
vim.keymap.set('n', '<Tab>', ':bnext<CR>', { silent = true, desc = 'Next buffer' })
vim.keymap.set('n', '<S-Tab>', ':bprevious<CR>', { silent = true, desc = 'Previous buffer' })
-- Remap Ctrl-^ to switch to last buffer
-- vim.keymap.set('n', '<A-b>', ':b#<CR>', { noremap = true, silent = true })

-- Move between buffers (shown in bufferline)
vim.keymap.set('n', '<A-m>', function() require("diffview_tabline").cycle(-1) end, { silent = true, desc = 'Previous file tab' })
vim.keymap.set('n', '<A-,>', function() require("diffview_tabline").cycle(1) end, { silent = true, desc = 'Next file tab' })

-- Open / close buffers
vim.keymap.set('n', '<A-n>', ':enew<CR>', { silent = true, desc = 'New buffer' })
vim.keymap.set('n', '<A-w>', ':bdelete<CR>', { silent = true, desc = 'Delete buffer' })

-- Move text up and down (Normal + Visual)
keymap("n", "<A-j>", ":m .+1<CR>==", desc("Move line down"))
keymap("n", "<A-k>", ":m .-2<CR>==", desc("Move line up"))
keymap("v", "<A-j>", ":m '>+1<CR>gv=gv", desc("Move selection down"))
keymap("v", "<A-k>", ":m '<-2<CR>gv=gv", desc("Move selection up"))

-- Duplicate current line down/up, cursor follows the new copy
keymap("n", "<A-S-j>", ":t.<CR>", desc("Duplicate line below"))
keymap("n", "<A-S-k>", ":t-1<CR>", desc("Duplicate line above"))

-- Add a blank line below/above and stay in Normal mode, like o/O without
-- insert. Reuses nvim's built-in ]<Space>/[<Space> (remap), which take a
-- count (3go) and dot-repeat. Replaces the rarely used go (jump to byte) and
-- gO (outline in help/LSP buffers).
vim.keymap.set('n', 'go', ']<Space>', { remap = true, desc = 'Add blank line below' })
vim.keymap.set('n', 'gO', '[<Space>', { remap = true, desc = 'Add blank line above' })
-- The opposite of J: split the line at the space under the cursor (that
-- space goes away), or right before the cursor if it's not on a space. The
-- new line keeps this line's indent, unlike r<CR>, which re-indents it.
vim.keymap.set('n', 'g<CR>', function()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local indent = line:match('^%s*')
  local left = line:sub(1, col):gsub('%s+$', '')
  local right = indent .. line:sub(col + 1):gsub('^%s+', '')
  vim.api.nvim_buf_set_lines(0, row - 1, row, false, { left, right })
  vim.api.nvim_win_set_cursor(0, { row + 1, #indent })
end, { desc = 'Split line at cursor' })

-- Insert --
-- Press jk fast to exit insert mode
keymap("i", "jk", "<ESC>", desc("Exit insert mode"))
keymap("i", "kj", "<ESC>", desc("Exit insert mode"))

-- p/P deliberately left unmapped. They used to be '"0p'/'"0P' ("paste what I
-- explicitly yanked"), but register 0 is only ever written by Vim's own yank
-- -- a copy made outside the editor (Cmd+C on the Mac) lands in "+ and never
-- in "0, so that mapping made an outside copy impossible to paste with p.
-- The intent behind it is already covered by the black hole mappings below:
-- d/c/x can't clobber the paste source any more, so plain p (which is "+p
-- under clipboard=unnamedplus) pastes the last yank *and* the system
-- clipboard, which is the same thing here.

-- clipboard=unnamedplus (options.lua) links the unnamed register to the
-- system clipboard, so d/c normally overwrite it too. Route delete/change
-- through the black hole register so they only delete, never copy.
-- s/S are left out: flash.nvim (plugins.lua) uses them for jumping.
for _, lhs in ipairs({ "d", "D", "c", "C", "x", "X" }) do
  keymap({ "n", "v" }, lhs, '"_' .. lhs, desc(lhs .. ' (no yank, black hole register)'))
end

-- Visual --
-- Stay in indent mode
keymap("v", "<", "<gv^", desc("Dedent and reselect"))
keymap("v", ">", ">gv^", desc("Indent and reselect"))

-- Visual y leaves the cursor where it was, not at the selection's start:
-- gv reselects with the cursor back in place, <Esc> then drops the selection.
keymap("x", "y", "ygv<Esc>", desc("Yank, keep cursor in place"))

-- Yank to system clipboard with Cmd+C (requires terminal to forward <D-c> to nvim)
keymap("v", "<D-c>", '"+y', desc("Yank to system clipboard"))

-- Cut: x in visual mode is the real d (noremap skips the black hole remap
-- above), so the selection is deleted *and* lands in the system clipboard.
-- Overrides the visual x from that loop; normal-mode x still copies nothing.
-- "x" not "v": select mode (snippet placeholders) must still type a literal x.
keymap("x", "x", "d", desc("Cut to system clipboard"))

-- Wrap the visual selection with a bracket/quote pair. Unlike the old
-- "c()<Esc>P" trick (which only made sense charwise), this edits the buffer at
-- the selection's exact byte positions, so it works for charwise (v), linewise
-- (V) and blockwise (<C-v>) selections: the opening char lands at the start of
-- the selection, the closing one right after its last character.
local function wrap_selection(open, close)
  return function()
    local mode = vim.fn.mode()
    vim.cmd('normal! \27') -- leave visual so the '< and '> marks are set

    local sr, sc = unpack(vim.api.nvim_buf_get_mark(0, '<'))
    local er, ec = unpack(vim.api.nvim_buf_get_mark(0, '>'))
    sr, er = sr - 1, er - 1 -- marks are 1-indexed rows, 0-indexed cols

    local function line(row)
      return vim.api.nvim_buf_get_lines(0, row, row + 1, true)[1]
    end
    -- Byte index just past the character that starts at byte `col`, so a
    -- multibyte last character isn't split by the closing char.
    local function past(row, col)
      local l = line(row)
      if col >= #l then return #l end
      return col + vim.str_utf_end(l, col + 1) + 1
    end
    local function put(row, col, text)
      vim.api.nvim_buf_set_text(0, row, col, row, col, { text })
    end

    local cur_row, cur_col = sr, sc
    if mode == 'V' then
      -- Linewise: keep the leading indent outside the wrapper.
      local indent = line(sr):find('%S')
      cur_col = indent and indent - 1 or 0
      put(er, #line(er), close)
      put(sr, cur_col, open)
    elseif mode == '\22' then -- blockwise
      local lo, hi = math.min(sc, ec), math.max(sc, ec)
      cur_col = lo
      for row = er, sr, -1 do -- bottom-up: earlier rows keep their positions
        local len = #line(row)
        if lo < len then
          put(row, math.min(past(row, hi), len), close)
          put(row, lo, open)
        end
      end
    else -- charwise
      -- '> can sit past the end of the line (e.g. selection extended with $).
      put(er, past(er, math.min(ec, math.max(#line(er) - 1, 0))), close)
      put(sr, sc, open)
    end

    vim.api.nvim_win_set_cursor(0, { cur_row + 1, cur_col })
  end
end

for _, pair in ipairs({ '()', '[]', '{}', '""', "''", '``' }) do
  local open, close = pair:sub(1, 1), pair:sub(2, 2)
  keymap('x', open, wrap_selection(open, close),
    { noremap = true, silent = true, desc = 'Wrap selection with ' .. pair })
end

-- Bracket Select: select text between the nearest enclosing (), {}, [], ""
-- or '' pair; press again to expand to the next enclosing pair.
keymap({ 'n', 'x' }, '<A-a>', require('bracket_select').select,
  { noremap = true, silent = true, desc = 'Select inside nearest brackets/quotes (repeat to expand)' })

-- Visual Block --
-- Move text up and down
keymap("x", "J", ":m '>+1<CR>gv=gv", desc("Move selection down"))
keymap("x", "K", ":m '<-2<CR>gv=gv", desc("Move selection up"))

-- Move cursor in insert mode with Ctrl + hjkl
vim.keymap.set('i', '<C-h>', '<Left>', { noremap = true, silent = true, desc = 'Cursor left' })
vim.keymap.set('i', '<C-j>', '<Down>', { noremap = true, silent = true, desc = 'Cursor down' })
vim.keymap.set('i', '<C-k>', '<Up>', { noremap = true, silent = true, desc = 'Cursor up' })
vim.keymap.set('i', '<C-b>', '<C-o>b', { noremap = true, silent = true, desc = 'Cursor back one word' })
vim.keymap.set('i', '<C-e>', '<C-o>w', { noremap = true, silent = true, desc = 'Cursor forward one word' })
-- VSCode-style Option+Left/Right word jump. Ghostty unbinds alt+left/right, so
-- they arrive as <M-Left>/<M-Right>. <S-Left>/<S-Right> are insert mode's
-- native word motions: no <C-o> round-trip, and they wrap across lines.
vim.keymap.set('i', '<M-Left>', '<S-Left>', { noremap = true, silent = true, desc = 'Cursor back one word' })
vim.keymap.set('i', '<M-Right>', '<S-Right>', { noremap = true, silent = true, desc = 'Cursor forward one word' })
-- Ghostty sends Cmd+Left/Right as <Home>/<End>. Like VSCode, <Home> stops at
-- the first non-blank instead of column 0; <End> already goes to line end.
vim.keymap.set('i', '<Home>', '<C-o>^', { noremap = true, silent = true, desc = 'Move to first non-blank' })
vim.keymap.set('i', '<C-l>', '<Right>', { noremap = true, silent = true, desc = 'Cursor right' })
vim.keymap.set('i', '<C-u>', '<C-o>10k', { noremap = true, silent = true, desc = 'Cursor up 10 lines' })
vim.keymap.set('i', '<C-d>', '<C-o>10j', { noremap = true, silent = true, desc = 'Cursor down 10 lines' })
vim.keymap.set('i', '<C-S-h>', '<C-o>^', { noremap = true, silent = true, desc = 'Move to start of line' })
vim.keymap.set('i', '<C-S-l>', '<C-o>$', { noremap = true, silent = true, desc = 'Move to end of line' })

-- Jump up/down/left/right 5 lines (overrides default half-page scroll)
vim.keymap.set({ "n", "v" }, "<C-j>", "5j", { noremap = true, silent = true, desc = "Jump down 5 lines" })
vim.keymap.set({ "n", "v" }, "<C-k>", "5k", { noremap = true, silent = true, desc = "Jump up 5 lines" })
vim.keymap.set({ "n", "v" }, "<C-h>", "5h", { noremap = true, silent = true, desc = "Jump left 5 lines" })
vim.keymap.set({ "n", "v" }, "<C-l>", "5l", { noremap = true, silent = true, desc = "Jump right 5 lines" })

-- nvim 0.13's built-in multicursor (older nvim has none)
if vim.fn.has("nvim-0.13") == 1 then
    -- The cursors are extmarks in this namespace (:help mcursor-api)
    local mcursor_ns = vim.api.nvim_create_namespace("nvim.multicursor")

    -- <Esc> and <C-c> clear the cursors when any are placed, and act as
    -- usual otherwise.
    local function clear_cursors_or(key)
        return function()
            if #vim.api.nvim_buf_get_extmarks(0, mcursor_ns, 0, -1, { limit = 1 }) == 0 then
                return key
            end
            -- Not inside the expr mapping itself, where buffer changes are blocked
            vim.schedule(function() vim.api.nvim_buf_clear_namespace(0, mcursor_ns, 0, -1) end)
            return ""
        end
    end
    for _, key in ipairs({ "<Esc>", "<C-c>" }) do
        vim.keymap.set("n", key, clear_cursors_or(key), { expr = true, silent = true, desc = "Clear multicursors" })
    end

    -- Follow mode on by default: w, j, fx and other moves carry every cursor.
    -- q= still toggles it.
    vim.o.follow = true
    -- Runs keys with follow mode off ("2q="), so their moves don't drag the
    -- other cursors along, then turns it back on ("1q=") if it was on. Q
    -- would also turn it off for good.
    local function keep_follow(keys)
        return function()
            if not vim.bo.follow then
                return keys
            end
            return "2q=" .. keys .. "1q="
        end
    end
    vim.keymap.set("n", "Q", keep_follow("Q"), { expr = true, silent = true, desc = "Toggle a cursor, keep follow mode" })

    -- Opt+Cmd+j/k: leave a cursor here and move to the line below/above.
    -- "1Q" only adds, never removes, a cursor, and keeps the j/k from moving
    -- the other cursors.
    vim.keymap.set("n", "<D-A-j>", keep_follow("1Qj"), { expr = true, silent = true, desc = "Add cursor, move down" })
    vim.keymap.set("n", "<D-A-k>", keep_follow("1Qk"), { expr = true, silent = true, desc = "Add cursor, move up" })

    -- Ctrl+n and Opt+Enter end with :nohlsearch: the search highlight would
    -- cover the cursors' highlight (MCursor), so they'd look like they're gone.

    -- Opt+Enter: a cursor on every match of the word under the cursor, or of
    -- the selected text. "zqn" places one at each match of the last search.
    vim.keymap.set("n", "<M-CR>", "zq*<Cmd>nohlsearch<CR>", { noremap = true, silent = true, desc = "Cursor on every match of word" })
    vim.keymap.set("x", "<M-CR>", function()
        local text = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
        -- Very nomagic (\V): match the text literally, newlines included
        vim.fn.setreg("/", "\\V" .. table.concat(vim.tbl_map(function(l)
            return vim.fn.escape(l, "\\")
        end, text), "\\n"))
        return "<Esc>zqn<Cmd>nohlsearch<CR>"
    end, { expr = true, silent = true, desc = "Cursor on every match of selection" })

    -- Ctrl+n: leave a cursor here and jump to the next match, like VS Code's
    -- Cmd+d. The first press searches for the word under the cursor ("*N"
    -- lands on its start); later presses reuse that search.
    vim.keymap.set("n", "<C-n>", function()
        if #vim.api.nvim_buf_get_extmarks(0, mcursor_ns, 0, -1, { limit = 1 }) == 0 then
            return keep_follow("*N1Qn")() .. "<Cmd>nohlsearch<CR>"
        end
        return keep_follow("1Qn")() .. "<Cmd>nohlsearch<CR>"
    end, { expr = true, silent = true, desc = "Add cursor, go to next match" })
end

-- Move to first non-blank character (Normal + Visual)
vim.keymap.set({ "n", "v" }, "H", "^", { noremap = true, silent = true, desc = "Go to line start (non-blank)" })

-- Move to end of line (Normal + Visual)
vim.keymap.set({ "n", "v" }, "L", "$", { noremap = true, silent = true, desc = "Go to line end" })

-- Vertical and horizontal splits
vim.keymap.set("n", "<A-\\>", ":vsplit<CR>", { noremap = true, silent = true, desc = "Vertical Split" })

-- Navigate between window panes
vim.keymap.set("n", "<A-h>", "<C-w>h", { noremap = true, silent = true, desc = "Go to left window" })
vim.keymap.set("n", "<A-l>", "<C-w>l", { noremap = true, silent = true, desc = "Go to right window" })
vim.keymap.set("n", "<A-p>", "<C-w>w", { noremap = true, silent = true, desc = "Cycle to next window" })
vim.keymap.set("n", "<A-;>", "<C-w>p", { noremap = true, silent = true, desc = "Go to last window" })
vim.keymap.set("n", "<A-1>", "1<C-w>w", { noremap = true, silent = true, desc = "Go to window 1" })
vim.keymap.set("n", "<A-2>", "2<C-w>w", { noremap = true, silent = true, desc = "Go to window 2" })

-- Toggle wrap option in all windows (across all tabs) together
vim.keymap.set("n", "<A-x>", function()
  local new_wrap = not vim.wo.wrap
  for _, tabpage in ipairs(vim.api.nvim_list_tabpages()) do
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
      vim.wo[win].wrap = new_wrap
    end
  end
  print("Wrap " .. (new_wrap and "enabled" or "disabled"))
end, { desc = "Toggle text wrap in all windows" })

-- Toggle the fold under the cursor with zf instead of za. zf's own job
-- (create a fold by hand) is useless here: folds come from treesitter
-- (options.lua's foldmethod=expr), and zf just errors under that.
keymap("n", "zf", "za", desc("Toggle fold under cursor"))

-- zF toggles every fold in the file: close all (zM) or open all (zR).
-- zM sets 'foldlevel' to 0 and zR raises it, so 0 means "last did close all".
keymap("n", "zF", function()
  vim.cmd("normal! " .. (vim.wo.foldlevel == 0 and "zR" or "zM"))
end, desc("Toggle all folds in file"))

-- Resize splits easily with arrow keys.
--
-- A window with nothing above/below it (e.g. either pane of a side-by-side
-- Diffview) has no neighbour to trade rows with, so ":resize" hands them to
-- the command line instead, growing 'cmdheight' and leaving a big blank band
-- at the bottom of the screen. Only resize height when there's a neighbour.
local function resize_height(delta)
  local cur = vim.fn.winnr()
  if vim.fn.winnr('j') == cur and vim.fn.winnr('k') == cur then return end
  vim.cmd('resize ' .. delta)
end
vim.keymap.set("n", "<C-Up>",    function() resize_height('+5') end, { silent = true, desc = "Increase window height" })
vim.keymap.set("n", "<C-Down>",  function() resize_height('-5') end, { silent = true, desc = "Decrease window height" })
vim.keymap.set("n", "<C-Left>",  ":vertical resize -5<CR>", { silent = true, desc = "Decrease window width" })
vim.keymap.set("n", "<C-Right>", ":vertical resize +5<CR>", { silent = true, desc = "Increase window width" })

-- Dragging the bottom statusline with the mouse grows 'cmdheight' the same
-- way. Snap it back after any resize.
vim.api.nvim_create_autocmd('WinResized', {
  group = vim.api.nvim_create_augroup('KeepCmdheight', { clear = true }),
  callback = function()
    if vim.o.cmdheight > 1 then
      vim.o.cmdheight = 1
    end
  end,
})

-- Enlarge the focused window to 80% of the screen, shrinking the other pane
-- to 20%. Works for exactly two windows in the current tab, whether they're
-- split top/bottom or side by side (detected from window position).
--
-- Only normal (non-floating) windows count: plugins like
-- nvim-treesitter-context show the enclosing function/class in a floating
-- window that also shows up in nvim_tabpage_list_wins(), which would
-- otherwise push the count past 2 as soon as one is visible.
local function list_normal_wins()
  local wins = {}
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(w).relative == '' then
      table.insert(wins, w)
    end
  end
  return wins
end

local function focus_pane(ratio)
  ratio = ratio or 0.8
  local win = vim.api.nvim_get_current_win()
  local wins = list_normal_wins()
  if #wins ~= 2 then
    vim.notify('Focus pane: needs exactly 2 windows', vim.log.levels.WARN)
    return
  end
  -- The current window must be one of the two panes. From a float (e.g.
  -- Telescope's prompt) this would otherwise resize the float itself to 80%
  -- and squash the real pane, pushing the freed rows into 'cmdheight'.
  if not vim.tbl_contains(wins, win) then return end
  local other = wins[1] == win and wins[2] or wins[1]
  local row_cur = vim.api.nvim_win_get_position(win)[1]
  local row_other = vim.api.nvim_win_get_position(other)[1]

  if row_cur ~= row_other then
    -- Stacked top/bottom: split the combined height.
    local total = vim.api.nvim_win_get_height(win) + vim.api.nvim_win_get_height(other)
    local cur_size = math.floor(total * ratio)
    vim.api.nvim_win_set_height(win, cur_size)
    vim.api.nvim_win_set_height(other, total - cur_size)
  else
    -- Side by side: split the combined width.
    local total = vim.api.nvim_win_get_width(win) + vim.api.nvim_win_get_width(other)
    local cur_size = math.floor(total * ratio)
    vim.api.nvim_win_set_width(win, cur_size)
    vim.api.nvim_win_set_width(other, total - cur_size)
  end
end

local pane_focused = false
vim.keymap.set('n', '<A-.>', function()
  pane_focused = not pane_focused
  focus_pane(pane_focused and 0.8 or 0.5)
end, { noremap = true, silent = true, desc = 'Focus pane: toggle 80/20 <-> 50/50' })

-- While focus mode is on, keep the 80/20 split glued to whichever window has
-- the cursor: jumping to the other pane (<A-h>/<A-l>/<C-w>w/...) re-applies
-- 80% there instead of leaving the old split in place.
vim.api.nvim_create_autocmd('WinEnter', {
  group = vim.api.nvim_create_augroup('FocusPaneAutoResize', { clear = true }),
  callback = function()
    if not pane_focused then return end
    if vim.api.nvim_win_get_config(0).relative ~= '' then return end
    if #list_normal_wins() ~= 2 then return end
    focus_pane(0.8)
  end,
})

-- Jump to prev/next diff chunk. ]c/[c stop at the first/last chunk instead of
-- wrapping -- 'wrapscan' doesn't apply to them, only to searches and ]s/[s.
-- They also don't throw a catchable error when they can't move: the error is
-- swallowed inside :normal!, so pcall always reports success. Detect "didn't
-- move" by comparing the cursor position instead, and if it didn't, retry
-- from the opposite end of the file to wrap around.
local function diff_jump(motion, wrap_to)
  local before = vim.api.nvim_win_get_cursor(0)
  vim.cmd('normal! ' .. motion)
  local after = vim.api.nvim_win_get_cursor(0)
  if before[1] == after[1] and before[2] == after[2] then
    vim.cmd('normal! ' .. wrap_to .. motion)
  end
end

-- In a file with merge-conflict markers, jump between conflicts instead:
-- Diffview's 1-pane merge layout isn't in diff mode, so ]c/[c find nothing.
local conflict_start = [[^<<<<<<< ]]

local function diff_or_conflict_jump(motion, wrap_to, search_flags)
  if vim.fn.search(conflict_start, 'nw') > 0 then
    vim.fn.search(conflict_start, search_flags)
  else
    diff_jump(motion, wrap_to)
  end
end

vim.keymap.set('n', '<A-[>', function() diff_or_conflict_jump(']c', 'gg', 'w') end,
  { noremap = true, silent = true, desc = 'Next diff chunk / conflict (wraps)' })
vim.keymap.set('n', '<A-]>', function() diff_or_conflict_jump('[c', 'G', 'bw') end,
  { noremap = true, silent = true, desc = 'Previous diff chunk / conflict (wraps)' })

-- Pull ("obtain") the current diff chunk from the other window, then save.
-- Skips the write when the current buffer is read-only (e.g. Diffview's
-- synthetic index/commit panes), since "do" has nothing to apply there.
vim.keymap.set('n', "<A-'>", function()
  if not vim.bo.modifiable then
    return
  end
  vim.cmd('normal! do')
  vim.cmd('silent! write')
end, { noremap = true, silent = true, desc = 'Diff obtain (pull chunk from other pane) and save' })

-- Same, but for every chunk in the file at once: makes this file identical to
-- the other pane, then saves. ":%diffget" is deliberately not used -- its range
-- can't reach a hunk that sits *above* line 1 (lines the other side adds at the
-- top), so it silently leaves that one behind. Copying the other buffer wholesale
-- has no such blind spot.
local function diff_obtain_all()
  if not vim.wo.diff then
    vim.notify('Not in diff mode', vim.log.levels.WARN)
    return
  end
  if not vim.bo.modifiable then
    return
  end

  local cur = vim.api.nvim_get_current_win()
  local others = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if win ~= cur and vim.wo[win].diff then
      table.insert(others, win)
    end
  end
  -- A 3-way diff (merge conflict) is ambiguous: no single "other side" to pull.
  if #others ~= 1 then
    vim.notify(
      #others == 0 and 'No other diff window' or 'More than two diff windows',
      vim.log.levels.WARN
    )
    return
  end

  local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(others[1]), 0, -1, false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.api.nvim_win_set_cursor(0, { math.min(row, math.max(#lines, 1)), 0 })
  vim.cmd('silent! write')
  vim.cmd('diffupdate')

  -- Saving makes the file identical to the other side, so Diffview drops the
  -- entry and swaps this window to the next file -- which would hide the buffer
  -- (and its undo history) right after the edit. Hold this file in place so "u"
  -- still undoes the pull (":w" then re-applies it). Diffview swaps more than
  -- once, hence a standing autocmd rather than a one-shot; it lifts after 1.5s
  -- so deliberate navigation is only ever fought for that instant.
  local buf, win = vim.api.nvim_get_current_buf(), cur
  local group = vim.api.nvim_create_augroup('DiffObtainAllKeepBuf', { clear = true })

  vim.api.nvim_create_autocmd({ 'BufWinEnter', 'WinEnter' }, {
    group = group,
    callback = function()
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(win) and vim.api.nvim_buf_is_valid(buf)
          and vim.api.nvim_win_get_buf(win) ~= buf then
          pcall(vim.api.nvim_win_set_buf, win, buf)
        end
      end)
    end,
  })
  vim.defer_fn(function() pcall(vim.api.nvim_del_augroup_by_id, group) end, 1500)
end

vim.keymap.set('n', '<A-">', diff_obtain_all,
  { noremap = true, silent = true, desc = 'Diff obtain all chunks in file and save' })
vim.keymap.set('n', "<A-S-'>", diff_obtain_all,
  { noremap = true, silent = true, desc = 'Diff obtain all chunks in file and save' })

-- Quick save and quit
vim.keymap.set('n', '<leader>q', ':q!', { noremap = true, desc = 'Quit (discard changes)' })
vim.keymap.set('n', '<leader>a', ':qa!', { noremap = true, desc = 'Quit all (discard changes)' })
vim.keymap.set('n', '<leader>w', ':w', { noremap = true, desc = 'Save file' })

-- Reload options + keymaps without restarting nvim. Can't just ":source $MYVIMRC" --
-- that re-runs require("lazy").setup(...) in init.lua, which lazy.nvim refuses
-- ("Resourcing your config is not supported"). Plugin spec changes still need
-- :Lazy reload or a restart.
vim.keymap.set('n', '<leader>R', function()
  local config = vim.fn.stdpath('config')
  vim.cmd('luafile ' .. config .. '/lua/options.lua')
  vim.cmd('luafile ' .. config .. '/lua/keymaps.lua')
  vim.notify('Reloaded options.lua and keymaps.lua')
end, { noremap = true, silent = true, desc = 'Reload options & keymaps' })

-- Copy absolute file path (system clipboard + yank register, for the p/P remap above)
vim.keymap.set('n', '<leader>yp', function()
  local path = vim.fn.expand('%:p')
  vim.fn.setreg('+', path)
  vim.fn.setreg('0', path)
  vim.notify('Copied: ' .. path)
end, { noremap = true, silent = true, desc = 'Copy absolute file path' })

-- Copy absolute file path with line number, e.g. /abs/path/file.lua:42
vim.keymap.set('n', '<leader>yl', function()
  local path = vim.fn.expand('%:p') .. ':' .. vim.fn.line('.')
  vim.fn.setreg('+', path)
  vim.fn.setreg('0', path)
  vim.notify('Copied: ' .. path)
end, { noremap = true, silent = true, desc = 'Copy absolute file path with line number' })

-- Open a file at a line, e.g. paste a path copied with <leader>yl:
-- /abs/path/file.lua:42 or just a bare path with no line.
vim.keymap.set('n', '<leader>o', function()
  vim.ui.input({ prompt = 'Open file:line > ' }, function(input)
    if not input or input == '' then return end
    local path, line = input:match('^(.-):(%d+)$')
    path = vim.fn.expand(path or input)
    vim.cmd('edit ' .. vim.fn.fnameescape(path))
    if line then
      vim.api.nvim_win_set_cursor(0, { tonumber(line), 0 })
      vim.cmd('normal! zz')
    end
  end)
end, { noremap = true, silent = true, desc = 'Open file:line' })

-- Copy file path relative to the current git repo root, e.g. nvim/lua/keymaps.lua
vim.keymap.set('n', '<leader>yr', function()
  local abs_path = vim.fn.expand('%:p')
  local dir = vim.fn.expand('%:p:h')
  local root = vim.fn.systemlist('git -C ' .. vim.fn.shellescape(dir) .. ' rev-parse --show-toplevel')[1]
  if vim.v.shell_error ~= 0 or not root then
    vim.notify('Not inside a git repo', vim.log.levels.WARN)
    return
  end
  local rel_path = abs_path:sub(#root + 2)
  vim.fn.setreg('+', rel_path)
  vim.fn.setreg('0', rel_path)
  vim.notify('Copied: ' .. rel_path)
end, { noremap = true, silent = true, desc = 'Copy file path relative to repo root' })

