local options = {
  backup = false,                          -- creates a backup file
  clipboard = "unnamedplus",               -- allows neovim to access the system clipboard
  -- cmdheight = 2,                           -- more space in the neovim command line for displaying messages
  completeopt = { "menuone", "noselect" }, -- used by blink.cmp
  conceallevel = 0,                        -- so that `` is visible in markdown files
  fileencoding = "utf-8",                  -- the encoding written to a file
  hlsearch = true,                         -- highlight all matches on previous search pattern
  ignorecase = true,                       -- ignore case in search patterns
  mouse = "a",                             -- allow the mouse to be used in neovim
  pumheight = 10,                          -- pop up menu height
  -- showmode = false,                        -- we don't need to see things like -- INSERT -- anymore
  showtabline = 2,                         -- always show tabs
  smartcase = true,                        -- smart case
  smartindent = true,                      -- make indenting smarter again
  splitbelow = true,                       -- force all horizontal splits to go below current window
  splitright = true,                       -- force all vertical splits to go to the right of current window
  swapfile = false,                        -- creates a swapfile
  termguicolors = true,                    -- set term gui colors (most terminals support this)
  timeout = false,                         -- wait forever for a mapped sequence to complete; <Esc> still cancels it
  undofile = true,                         -- enable persistent undo
  updatetime = 300,                        -- faster completion (4000ms default)
  writebackup = false,                     -- if a file is being edited by another program (or was written to file while editing with another program), it is not allowed to be edited
  expandtab = true,                        -- convert tabs to spaces
  shiftwidth = 4,                          -- the number of spaces inserted for each indentation
  tabstop = 4,                             -- insert X spaces for a tab
  cursorline = true,                       -- highlight the current line
  number = true,                           -- set numbered lines
  relativenumber = false,                 -- absolute line numbers
  numberwidth = 4,                         -- set number column width to 2 {default 4}

  signcolumn = "yes",                      -- always show the sign column, otherwise it would shift the text each time
  wrap = false,                             -- display lines as one long line
  linebreak = true,                        -- companion to wrap, don't split words
  scrolloff = 8,                           -- minimal number of screen lines to keep above and below the cursor
  sidescrolloff = 8,                       -- minimal number of screen columns either side of cursor if wrap is `false`
  guifont = "monospace:h17",               -- the font used in graphical neovim applications
  whichwrap = "bs<>[]hl",                  -- which "horizontal" keys are allowed to travel to prev/next line
  signcolumn = "no",
  foldmethod = "expr",                     -- fold code blocks (functions, ifs, loops) by syntax
  foldexpr = "v:lua.vim.treesitter.foldexpr()", -- let treesitter decide where blocks start and end
  foldlevel = 99,                          -- open files with every fold open
  foldtext = "v:lua.require'fold_text'.render()", -- show a closed fold as its first line + line count

}

for k, v in pairs(options) do
  vim.opt[k] = v
end

-- vim.opt.shortmess = "ilmnrx"                        -- flags to shorten vim messages, see :help 'shortmess'
vim.opt.shortmess:append "c"                           -- don't give |ins-completion-menu| messages
vim.opt.fillchars:append { fold = " " }                -- blank, not "-----", after a closed fold's text
vim.opt.iskeyword:append "-"                           -- hyphenated words recognized by searches
vim.opt.formatoptions:remove({ "c", "r", "o" })        -- don't insert the current comment leader automatically for auto-wrapping comments using 'textwidth', hitting <Enter> in insert mode, or hitting 'o' or 'O' in normal mode.
vim.opt.runtimepath:remove("/usr/share/vim/vimfiles")  -- separate vim plugins from neovim in case vim still in use

-- Send the system clipboard through OSC 52 instead of the default xclip
-- provider. nvim runs on a remote Linux box reached over SSH from Ghostty on
-- the Mac, and the xclip path only reaches the Mac pasteboard via ssh -X ->
-- XQuartz: it needs X forwarding to be up, it dies whenever a reconnect
-- hands out a new display number (long-lived shells keep pointing at the old,
-- now-dead localhost:10.0), and a stale selection owner can wedge a read
-- until it's killed. OSC 52 is just an escape sequence written to the
-- terminal, so it rides the same connection nvim is already drawing on:
-- no X server, nothing to go stale, nothing that can block the editor.
-- Reading back (for p) needs Ghostty's `clipboard-read = allow`.
--
-- herdr is the exception. It runs each pane in its own terminal emulator and
-- relays OSC 52 clipboard *writes* outward, but it has no code path at all for
-- answering the read query -- so asking it for the clipboard hangs nvim on
-- "waiting for OSC response from the terminal" until you press Ctrl-C. Inside
-- herdr, serve paste out of what we last copied instead of asking the
-- terminal; outside it, query for real so a Cmd+C made outside nvim is
-- reachable with p. Copy stays OSC 52 in both cases, so a yank always makes it
-- to the Mac pasteboard.
local osc52 = require("vim.ui.clipboard.osc52")
local in_herdr = vim.env.HERDR_ENV ~= nil

local osc52_copy = osc52.copy("+")
local last_copy = { { "" }, "v" }
local function copy(lines, regtype)
  last_copy = { lines, regtype }
  osc52_copy(lines, regtype)
end
local function paste_last_copy()
  return last_copy
end

vim.g.clipboard = {
  name = in_herdr and "osc52-herdr" or "osc52",
  copy = { ["+"] = copy, ["*"] = copy },
  paste = {
    ["+"] = in_herdr and paste_last_copy or osc52.paste("+"),
    ["*"] = in_herdr and paste_last_copy or osc52.paste("+"),
  },
}

-- Clear the message line once a message has sat there for 2s (the `"file"
-- 430L, 13985B written` line after :w, :echo, vim.notify, ...). The legacy
-- message line has no timeout of its own and no "message shown" event, so
-- poll the bottom screen row and clear it when it hasn't changed for 2s.
-- Errors are kept until the next keypress, like before: an error sets
-- v:errmsg, so a row that changed right after v:errmsg was set is left alone.
-- Only clears in Normal mode, so -- INSERT -- (showmode), the hit-enter
-- prompt, a : command being typed and `recording @q` are never wiped.
-- <leader>R re-sources this file; close the old timer so reloads don't stack.
if _G.clear_msg_timer then
  _G.clear_msg_timer:close()
end
local POLL_MS, CLEAR_AFTER = 250, 8 -- 8 polls = 2s
local shown, ticks, is_error, err_seen = "", 0, false, false
_G.clear_msg_timer = vim.uv.new_timer()
_G.clear_msg_timer:start(POLL_MS, POLL_MS, vim.schedule_wrap(function()
  -- Consume v:errmsg so the same error repeated later still counts as new.
  -- Carry it until the row changes, in case the error is drawn one poll
  -- after v:errmsg is set.
  if vim.v.errmsg ~= "" then
    err_seen, vim.v.errmsg = true, ""
  end
  local cells = {}
  for col = 1, vim.o.columns do
    cells[col] = vim.fn.screenstring(vim.o.lines, col)
  end
  local row = vim.trim(table.concat(cells))
  if row ~= shown then
    shown, ticks, is_error, err_seen = row, 0, err_seen, false
    return
  end
  ticks = ticks + 1
  if row ~= "" and not is_error and ticks >= CLEAR_AFTER
      and vim.fn.mode() == "n" and vim.fn.reg_recording() == "" then
    vim.cmd.echo('""')
  end
end))
