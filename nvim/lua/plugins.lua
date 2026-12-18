-- colorscheme config
local colortheme = {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    config = function()
        require("catppuccin").setup({
            flavour = "mocha",
            transparent_background = true,
            integrations = {
                diffview = true,
                gitsigns = true,
            },
            -- Catppuccin's flash labels are plain green text, which blends
            -- into code with the transparent background. Draw them as soft
            -- pastel badges with dark text instead.
            custom_highlights = function(C)
                return {
                    FlashLabel = { fg = C.crust, bg = C.pink, style = { "bold" } },
                    FlashCurrent = { fg = C.crust, bg = C.peach, style = { "bold" } },
                    FlashMatch = { fg = C.lavender, bg = C.surface0 },
                }
            end,
        })
        vim.cmd.colorscheme("catppuccin")
    end
}

-- The active colorscheme is set by catppuccin's config above. If catppuccin is
-- ever disabled, uncomment this to fall back to a builtin scheme.
-- vim.cmd.colorscheme("default")

-- Most colorschemes ship diff colours that are too desaturated to tell apart.
-- Vim also marks a modified line as DiffChange/DiffText on *both* sides of a
-- diff, so without the per-window overrides below a changed line renders the
-- same colour left and right instead of red-vs-green.
-- Re-applied on every ColorScheme so these survive a theme switch.
local function diff_highlights()
    local hl = {
        -- Whole-line backgrounds.
        DiffAdd    = "#1e3a2a", -- green: line exists only on the right
        DiffDelete = "#3d1f27", -- red:   line exists only on the left
        DiffChange = "#1f2b3f", -- neutral fallback (non-diffview windows)
        DiffText   = "#2f4a6b",

        -- Per-side variants used by the diffview hook. "AsDelete" = left pane,
        -- "AsAdd" = right pane. Text variants are brighter so the changed
        -- region stands out against the rest of the line.
        DiffviewDiffChangeAsDelete = "#3d1f27",
        DiffviewDiffTextAsDelete   = "#6e2a38",
        DiffviewDiffChangeAsAdd    = "#1e3a2a",
        DiffviewDiffTextAsAdd      = "#2f6b42",
    }
    for group, bg in pairs(hl) do
        vim.api.nvim_set_hl(0, group, { bg = bg })
    end
end

vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("UserDiffHighlights", { clear = true }),
    callback = diff_highlights,
})
diff_highlights()

-- vim-visual-multi's extend-mode selection (VM_Extend) should look the same
-- as Neovim's builtin visual-mode selection (Visual). Link rather than copy
-- the color so they stay in sync automatically if Visual is ever retuned.
-- Re-applied on ColorScheme since it resets highlight links too.
local function selection_highlights()
    vim.api.nvim_set_hl(0, "VM_Extend", { link = "Visual" })
end

vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("UserSelectionHighlights", { clear = true }),
    callback = selection_highlights,
})
selection_highlights()

-- Telescope config
local telescope = {
    "nvim-telescope/telescope.nvim",
    dependencies = {
        "nvim-lua/plenary.nvim",
        -- FZF native matcher for drastically faster searching and better fuzzy matching
        { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
        -- UI select extension to replace Neovim's default vim.ui.select (code actions, etc.)
        "nvim-telescope/telescope-ui-select.nvim",
    },
    config = function()
        local telescope = require("telescope")
        local actions = require("telescope.actions")
        local action_layout = require("telescope.actions.layout")

        telescope.setup {
            defaults = {
                path_display = { "smart" },
                mappings = {
                    i = {
                        -- Toggle preview window dynamically
                        ["<M-p>"] = action_layout.toggle_preview,
                        -- Move selection up/down like j/k
                        ["<C-j>"] = actions.move_selection_next,
                        ["<C-k>"] = actions.move_selection_previous,
                    },
                },

                -- Always stacked (results on top, preview below), regardless of terminal width
                layout_strategy = "vertical",
                layout_config = {
                    -- Use nearly the whole screen, VSCode-quick-open style
                    width = 0.95,
                    height = 0.90,
                    -- preview_cutoff = 0 works around the preview not showing:
                    -- https://github.com/nvim-telescope/telescope.nvim/issues/1594#issuecomment-993447528
                    vertical = { preview_cutoff = 0, preview_height = 0.3 },
                }
            },
            extensions = {
                fzf = {
                    fuzzy = true,
                    override_generic_sorter = true,
                    override_file_sorter = true,
                    case_mode = "smart_case",
                },
                ["ui-select"] = {
                    require("telescope.themes").get_dropdown({}),
                },
            },
        }

        telescope.load_extension("fzf")
        telescope.load_extension("ui-select")

        local builtin = require("telescope.builtin")

        -- Resolve to the current file's git repo root, falling back to cwd
        -- when not inside a git repo, so pickers always search from the
        -- project root regardless of which subdirectory nvim was opened in.
        local function git_root()
            local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
            if vim.v.shell_error == 0 and root and root ~= "" then
                return root
            end
            return vim.loop.cwd()
        end

        -- Submodules are separate repos with their own (often huge) history/
        -- files; keep Telescope from descending into them by reading their
        -- paths straight out of .gitmodules, so this stays correct even as
        -- submodules are added/removed.
        local function submodule_ignore_patterns(root)
            local out = vim.fn.systemlist(
                "git -C " .. vim.fn.shellescape(root) .. " config --file .gitmodules --get-regexp path 2>/dev/null"
            )
            local patterns = {}
            for _, line in ipairs(out) do
                local path = line:match("^submodule%.%S+%.path%s+(.+)$")
                if path then
                    table.insert(patterns, "^" .. vim.pesc(path) .. "/")
                end
            end
            return patterns
        end

        -- Inside a Diffview tab, pick among the view's own changed files and let
        -- Diffview open the selection in its 2-pane layout. (<leader>ff works
        -- there too -- see DiffviewKeepTwoPanes -- but lists every file.)
        local function diffview_files_picker(view)
            local pickers = require("telescope.pickers")
            local finders = require("telescope.finders")
            local conf = require("telescope.config").values
            local actions = require("telescope.actions")
            local action_state = require("telescope.actions.state")

            local paths = {}
            for _, file in view.files:iter() do
                table.insert(paths, file.path)
            end

            pickers.new({}, {
                prompt_title = "Diffview files",
                finder = finders.new_table({ results = paths }),
                sorter = conf.generic_sorter({}),
                attach_mappings = function(prompt_bufnr)
                    actions.select_default:replace(function()
                        local entry = action_state.get_selected_entry()
                        actions.close(prompt_bufnr)
                        if entry then
                            view:set_file_by_path(entry[1], true, true)
                        end
                    end)
                    return true
                end,
            }):find()
        end

        vim.keymap.set("n", "<leader>fd", function()
            local ok, lib = pcall(require, "diffview.lib")
            local view = ok and lib.get_current_view()
            if not (view and view.set_file_by_path) then
                vim.notify("Not in a Diffview tab", vim.log.levels.WARN)
                return
            end
            diffview_files_picker(view)
        end, { desc = "Find files in Diffview" })

        -- File & text search
        vim.keymap.set("n", "<leader>ff", function()
            local root = git_root()
            builtin.find_files({ cwd = root, file_ignore_patterns = submodule_ignore_patterns(root) })
        end, { desc = "Find files" })
        vim.keymap.set("n", "<leader>fs", function()
            local root = git_root()
            builtin.live_grep({ cwd = root, file_ignore_patterns = submodule_ignore_patterns(root) })
        end, { desc = "Search text across project" })
        vim.keymap.set("n", "<leader>fb", builtin.buffers, { desc = "List open buffers" })
        vim.keymap.set("n", "<leader>fh", builtin.command_history, { desc = "Command history" })

        -- Telescope LSP symbols
        vim.keymap.set("n", "<leader>ss", builtin.lsp_document_symbols, { desc = "Document symbols" })
        vim.keymap.set("n", "<leader>sw", builtin.lsp_workspace_symbols, { desc = "Workspace symbols" })

        -- Git pickers
        vim.keymap.set("n", "<leader>pgc", builtin.git_commits, { desc = "Git commits" })
        vim.keymap.set("n", "<leader>pgs", builtin.git_status, { desc = "Git status" })
    end
}

-- Treesitter config. Uses the "main" branch: the old "master" branch only
-- supports nvim <= 0.11 and its query directives crash on 0.12 ("attempt to
-- call method 'range'"). main has no configs.setup() modules, so highlight
-- and indent are turned on per buffer in a FileType autocmd, and textobject
-- keymaps are set by hand. Installing parsers needs tree-sitter-cli, which
-- mason-tool-installer provides.
local treesitter = {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    dependencies = {
        { "nvim-treesitter/nvim-treesitter-textobjects", branch = "main" },
    },
    config = function()
        require("nvim-treesitter").install({ "lua", "vim", "vimdoc", "python", "c", "cpp", "markdown", "markdown_inline" })

        -- Start highlight + indent on any buffer whose language has a parser
        vim.api.nvim_create_autocmd("FileType", {
            callback = function(args)
                if pcall(vim.treesitter.start, args.buf) then
                    vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
                end
            end,
        })

        require("nvim-treesitter-textobjects").setup({
            select = { lookahead = true }, -- Automatically jump forward to textobj
            move = { set_jumps = true }, -- so <C-o>/<C-i> can jump back/forward through these too
        })

        local select = require("nvim-treesitter-textobjects.select")
        for key, capture in pairs({
            ["af"] = "@function.outer",
            ["if"] = "@function.inner",
            ["ac"] = "@class.outer",
            ["ic"] = "@class.inner",
        }) do
            vim.keymap.set({ "x", "o" }, key, function() select.select_textobject(capture, "textobjects") end,
                { desc = "Select " .. capture })
        end

        local move = require("nvim-treesitter-textobjects.move")
        for key, capture in pairs({ ["m"] = "@function.outer", ["<A-c>"] = "@class.outer" }) do
            vim.keymap.set({ "n", "x", "o" }, key, function() move.goto_next_start(capture, "textobjects") end,
                { desc = "Next " .. capture })
        end
        for key, capture in pairs({ ["M"] = "@function.outer", ["<A-C>"] = "@class.outer" }) do
            vim.keymap.set({ "n", "x", "o" }, key, function() move.goto_previous_start(capture, "textobjects") end,
                { desc = "Previous " .. capture })
        end
    end
}

-- Completion engine. Draws its own popup (doesn't rely on the built-in
-- ins-complete menu), pulls suggestions from LSP/path/snippets/buffer, and
-- exposes get_lsp_capabilities() so lspconfig can tell each server what the
-- client supports (snippet completions, etc). version = "1.*" pins to a
-- tagged release so lazy.nvim fetches the prebuilt Rust fuzzy-matcher binary
-- instead of requiring a local cargo/rustup toolchain to build it.
local blink_cmp = {
    "saghen/blink.cmp",
    version = "1.*",
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
        keymap = {
            preset = "default",
            -- The preset maps <C-k> to show signature help, and that always
            -- wins over keymaps.lua's insert-mode <C-k> (cursor up).
            ["<C-k>"] = false,
        },
        appearance = {
            nerd_font_variant = "mono",
        },
        completion = {
            documentation = { auto_show = true, auto_show_delay_ms = 200 },
            list = { selection = { preselect = false } },
        },
        signature = { enabled = true },
        sources = {
            default = { "lsp", "path", "snippets", "buffer" },
        },
    },
    opts_extend = { "sources.default" },
}

-- LSP configs
local lspconfig = {

    -- Mason manages external tooling like LSP servers, DAP servers, linters, and formatters
    {
        "williamboman/mason.nvim",
        lazy = false,
        config = function()
            require("mason").setup()
        end,
    },

    -- Mason LSPconfig bridges mason.nvim with the lspconfig plugin
    {
        "williamboman/mason-lspconfig.nvim",
        lazy = false,
        opts = {
            ensure_installed = { "lua_ls", "pyright", "clangd" },
            automatic_installation = true,
        },
    },

    -- Mason only auto-installs LSP servers on its own; this extension covers
    -- the non-LSP CLI tools (formatters, linters, DAP servers) mason.nvim
    -- also knows how to fetch -- here, the formatters conform.nvim shells
    -- out to.
    {
        "WhoIsSethDaniel/mason-tool-installer.nvim",
        lazy = false,
        opts = {
            ensure_installed = { "stylua", "black", "isort", "clang-format", "tree-sitter-cli" },
        },
    },

    -- LSP client config
    {
        "neovim/nvim-lspconfig",
        lazy = false,
        dependencies = { "saghen/blink.cmp" },
        config = function()
            -- Tell every LSP server that this client can render completion
            -- items with snippet expansion, resolve documentation lazily,
            -- etc -- without this, completion still works but falls back to
            -- plain-text/less capable results from the server.
            local capabilities = require("blink.cmp").get_lsp_capabilities()
            vim.lsp.config("*", { capabilities = capabilities })

            local servers = { "lua_ls", "pyright", "clangd" }
            for _, lsp in ipairs(servers) do
                if vim.lsp.config[lsp] then
                    vim.lsp.enable(lsp)
                else
                    vim.notify(lsp .. " config not found", vim.log.levels.ERROR)
                end
            end

            -- Hover documentation
            vim.keymap.set("n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" })
            
            -- Go to definition, declaration, implementation, type definition
            -- (routed through Telescope for a multi-result picker + quickfix workflow)
            vim.keymap.set("n", "<leader>gd", function() require("telescope.builtin").lsp_definitions() end,
                { noremap = true, silent = true, desc = "Go to definition (Telescope)" })
            vim.keymap.set("n", "<leader>gD", vim.lsp.buf.declaration,
                { noremap = true, silent = true, desc = "Go to declaration" })
            vim.keymap.set("n", "<leader>gi", function() require("telescope.builtin").lsp_implementations() end,
                { noremap = true, silent = true, desc = "Go to implementations (Telescope)" })
            vim.keymap.set("n", "<leader>gt", function() require("telescope.builtin").lsp_type_definitions() end,
                { noremap = true, silent = true, desc = "Go to type definition (Telescope)" })

            -- Find references
            vim.keymap.set("n", "<leader>gr", function() require("telescope.builtin").lsp_references() end,
                { noremap = true, silent = true, desc = "Find references (Telescope)" })

            -- Code actions
            vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action,
                { noremap = true, silent = true, desc = "Code action" })
            vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename,
                { noremap = true, silent = true, desc = "Rename symbol" })
        end,
    }
}

local git_fugitive = {
    "tpope/vim-fugitive",
    cmd = { "Git", "Gdiff", "Gvdiffsplit", "Gread", "Gwrite" },
}
local gitsigns = {
    "lewis6991/gitsigns.nvim",
    event = "BufReadPre",  -- load on buffer read
    config = function()
        require("gitsigns").setup({
            current_line_blame = true,  -- optional: show git blame for current line
            watch_gitdir = {
                interval = 1000,
                follow_files = true
            },
        })

        vim.keymap.set("n", "<leader>gp", ":Gitsigns preview_hunk<CR>", { desc = "Preview git hunk" })
        vim.keymap.set("n", "<leader>gb", ":Gitsigns toggle_current_line_blame<CR>", { desc = "Toggle line blame" })

        vim.keymap.set("n", "<A-s>", ":Gitsigns stage_hunk<CR>", { desc = "Stage current hunk" })
        vim.keymap.set("n", "<A-u>", ":Gitsigns undo_stage_hunk<CR>", { desc = "Undo stage hunk" })
        vim.keymap.set("n", "<A-r>", ":Gitsigns reset_hunk<CR>", { desc = "Reset (discard) current hunk" })
    end,
    dependencies = { "nvim-lua/plenary.nvim" },  -- gitsigns depends on plenary
}

local copilot = {
    "github/copilot.vim"
}

-- File: lua/plugins/toggleterm.lua
local toggleterm = {
  "akinsho/toggleterm.nvim",

  config = function()
    -- Colored top border for the toggleterm window.
    --
    -- Note: WinSeparator is NOT usable here. With laststatus=2 (the default,
    -- and what lualine leaves it at since globalstatus is off) Neovim draws no
    -- horizontal separator between stacked windows at all -- the boundary is
    -- just the upper window's statusline. WinSeparator's horizontal variant
    -- only renders under laststatus=3. So the border is drawn as a winbar on
    -- the terminal window instead, which always renders and stays scoped to
    -- that window.
    local function toggleterm_border_highlights()
      vim.api.nvim_set_hl(0, "ToggleTermBorder", { fg = "#cba6f7", bold = true }) -- catppuccin mauve
    end
    vim.api.nvim_create_autocmd("ColorScheme", {
      group = vim.api.nvim_create_augroup("UserToggleTermBorder", { clear = true }),
      callback = toggleterm_border_highlights,
    })
    toggleterm_border_highlights()

    require("toggleterm").setup({

    -- size
        size = function(term)
            if term.direction == "horizontal" then
                return vim.o.lines * 0.5      -- 30% of total editor height
            elseif term.direction == "vertical" then
                return vim.o.columns * 0.5    -- 40% of total width
            else
                return 20                     -- default for float
            end
        end,
  
      open_mapping = [[<leader>t]],
      hide_numbers = true,
      shade_filetypes = {},
      shade_terminals = true,
      shading_factor = 2,
      start_in_insert = true,
      insert_mappings = false, -- only toggle from normal mode, not insert
      persist_size = true,
      direction = "horizontal",
      close_on_exit = true,
      shell = vim.o.shell,
      float_opts = {
        border = "curved",
        winblend = 0,
        highlights = {
          border = "Normal",
          background = "Normal",
        },
      },
    })

    -- Terminal settings
    function _G.set_terminal()
      local opts = { noremap = true }
      vim.api.nvim_buf_set_keymap(0, "t", "<esc>", [[<C-\><C-n>]], opts)
      vim.api.nvim_buf_set_keymap(0, "t", "<C-[>", [[<C-\><C-n>]], opts)
      vim.api.nvim_buf_set_keymap(0, "t", "<C-h>", [[<C-\><C-n><C-W>h]], opts)
      vim.api.nvim_buf_set_keymap(0, "t", "<C-j>", [[<C-\><C-n><C-W>j]], opts)
      vim.api.nvim_buf_set_keymap(0, "t", "<C-k>", [[<C-\><C-n><C-W>k]], opts)
      vim.api.nvim_buf_set_keymap(0, "t", "<C-l>", [[<C-\><C-n><C-W>l]], opts)


      vim.api.nvim_buf_set_keymap(0, "t", '<C-g>', "", {
          noremap = true,
          silent = true,
          callback = function()
              -- Exit terminal mode
              vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), 'n', true)

              -- Get terminal buffer's current working directory
              local cwd = vim.fn.getcwd()  -- or vim.fn.expand('%:p:h') if you want buffer dir

              -- Get filename under cursor
              local file = vim.fn.expand('<cword>')

              -- Combine cwd + filename and get absolute path
              local absolute_path = vim.fn.fnamemodify(cwd .. '/' .. file, ':p')

              -- Open file in current buffer
              vim.cmd('edit ' .. absolute_path)
          end,
      })

      -- enable numbers and relative numbers on this terminal buffer
      vim.api.nvim_buf_set_option(0, "number", true)
      vim.api.nvim_buf_set_option(0, "relativenumber", true)

      -- Draw the top border as a full-width rule across this window only.
      -- %{repeat()} re-evaluates on every redraw, so it tracks window resizes.
      vim.wo.winbar = "%#ToggleTermBorder#%{repeat('━', winwidth(0))}"
    end

    vim.cmd('autocmd! TermOpen term://* lua set_terminal()')
    
  end,
}

-- Yazi terminal file manager, opened as a floating window inside nvim.
-- <leader>- opens it scoped to the current file's directory (cursor lands on
-- that file); picking a different file there opens it as the current nvim
-- buffer. <A-y> reopens the same session (cwd, cursor position, selection)
-- instead of starting fresh -- handy for "hop into yazi, create a file,
-- come back" without losing your place.
local yazi = {
    "mikavilpas/yazi.nvim",
    version = "*",
    event = "VeryLazy",
    dependencies = {
        { "nvim-lua/plenary.nvim", lazy = true },
    },
    keys = {
        {
            "<leader>-",
            mode = { "n", "v" },
            "<cmd>Yazi<cr>",
            desc = "Open yazi at the current file",
        },
        {
            "<A-y>",
            "<cmd>Yazi toggle<cr>",
            desc = "Resume the last yazi session",
        },
    },
    opts = {
        open_for_directories = false,
        keymaps = {
            show_help = "<f1>",
        },
    },
}

local neo_tree = {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    dependencies = {"nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons", "MunifTanjim/nui.nvim"},

    config = function()
        require("neo-tree").setup {
            filesystem = {
                -- Keep the cursor on the file you're editing while the tree is open
                follow_current_file = { enabled = true },
            },
        }

        -- Toggle the tree; when opening, jump to the current file if it lives
        -- under cwd. Files outside cwd just open the tree, with no cwd prompt.
        vim.keymap.set('n', '<leader>e', function()
            local file = vim.api.nvim_buf_get_name(0)
            local in_cwd = file ~= "" and vim.fs.relpath(vim.fn.getcwd(), file) ~= nil
            vim.cmd("Neotree filesystem toggle left" .. (in_cwd and " reveal" or ""))
        end, { desc = 'Toggle file explorer (reveal current file)' })
    end
}

local treesitter_context = {
    "nvim-treesitter/nvim-treesitter-context",
    config = function()
        require("treesitter-context").setup{
            enable = true, -- Enable this plugin (Can be enabled/disabled later via commands)
            max_lines = 0, -- How many lines the window should span. Values <= 0 mean no limit.
            trim_scope = 'outer', -- Which context lines to discard if `max_lines` is exceeded. Choices: 'inner', 'outer'
            patterns = { -- Match patterns for TS nodes. These get wrapped to match at word boundaries.
                default = {
                    'class',
                    'function',
                    'method',
                    'for',
                    'while',
                    'if',
                    'switch',
                    'case',
                },
            },
        }

        vim.keymap.set("n", "<leader>sc", function()
            local tsc = require("treesitter-context")
            tsc.toggle()
            vim.notify("Treesitter context " .. (tsc.enabled() and "enabled" or "disabled"))
        end, { desc = "Toggle sticky context (function/if header)" })
    end
}

local lazygit = {
    "kdheepak/lazygit.nvim",
    lazy = true,
    cmd = {
        "LazyGit",
        "LazyGitConfig",
        "LazyGitCurrentFile",
        "LazyGitFilter",
        "LazyGitFilterCurrentFile",
    },
    -- optional for floating window border decoration
    dependencies = {
        "nvim-lua/plenary.nvim",
    },
    -- setting the keybinding for LazyGit with 'keys' is recommended in
    -- order to load the plugin when the command is run for the first time
    keys = {
        { "<leader>lg", "<cmd>LazyGit<cr>", desc = "LazyGit" }
    }
}    

local diffview = {
    "sindrets/diffview.nvim",

    config = function()
        local actions = require("diffview.actions")

        -- "X" only restores the entry under the cursor. This is the bulk
        -- version: reset every tracked file (staged and unstaged) back to HEAD.
        -- Untracked files are left alone -- add a "git clean" if you ever want
        -- those gone too. There is no undo, hence the confirm prompt.
        local function discard_all()
            local view = require("diffview.lib").get_current_view()
            if not view then return end
            if vim.fn.confirm("Discard ALL working-tree changes?", "&Yes\n&No", 2) ~= 1 then
                return
            end

            vim.system(
                { "git", "-C", view.adapter.ctx.toplevel,
                    "restore", "--source=HEAD", "--staged", "--worktree", "--", "." },
                {},
                vim.schedule_wrap(function(res)
                    if res.code ~= 0 then
                        vim.notify(res.stderr, vim.log.levels.ERROR)
                        return
                    end
                    vim.cmd("DiffviewRefresh")
                end)
            )
        end

        -- Opening/closing the file panel equalizes every window ("wincmd =" on
        -- open, 'equalalways' on close), wiping out any custom split between
        -- the diff panes (e.g. the 80/20 from <A-.>). Remember the ratio of the
        -- side-by-side panes before toggling and restore it afterwards.
        local function toggle_files_keep_ratio()
            local view = require("diffview.lib").get_current_view()
            local wins = {}
            for _, w in ipairs(view and view.cur_layout and view.cur_layout.windows or {}) do
                if w:is_valid() then table.insert(wins, w.id) end
            end

            local ratio
            if #wins == 2
                and vim.api.nvim_win_get_position(wins[1])[1] == vim.api.nvim_win_get_position(wins[2])[1] then
                local w1 = vim.api.nvim_win_get_width(wins[1])
                ratio = w1 / (w1 + vim.api.nvim_win_get_width(wins[2]))
            end

            actions.toggle_files()

            -- Diffview only moves the panel cursor while the panel is open, and
            -- saving a file re-renders the list, so a reopened panel lands on a
            -- stale line. Put the cursor back on the file (or, in file
            -- history, the commit) being diffed.
            local panel = view and view.panel
            if panel and panel:is_open() then
                if panel.highlight_cur_file then
                    panel:highlight_cur_file()
                elseif panel.highlight_item and panel:cur_file() then
                    panel:highlight_item(panel:cur_file())
                end
            end

            if not ratio then return end
            if not (vim.api.nvim_win_is_valid(wins[1]) and vim.api.nvim_win_is_valid(wins[2])) then return end
            local total = vim.api.nvim_win_get_width(wins[1]) + vim.api.nvim_win_get_width(wins[2])
            vim.api.nvim_win_set_width(wins[1], math.floor(total * ratio + 0.5))
        end

        -- <CR> on a file opens its diff and hides the panel to give the diff
        -- the full width. On a folder it still just expands/collapses it.
        local function open_entry_close_panel()
            local view = require("diffview.lib").get_current_view()
            local item = view and view.panel:get_item_at_cursor()
            if not item or type(item.collapsed) == "boolean" then
                actions.select_entry()
                return
            end
            actions.focus_entry()
            toggle_files_keep_ratio()
        end

        require("diffview").setup {
            enhanced_diff_hl = true,
            view = {
                -- Merge conflicts open as a single pane: just the working file
                -- with its conflict markers. ]x/[x and <leader>co/ct/cb/ca/dx
                -- still resolve them. g<C-x> cycles to the 3/4-way layouts
                -- when you need to see OURS/THEIRS side by side.
                merge_tool = {
                    layout = "diff1_plain",
                    disable_diagnostics = true,
                },
            },
            keymaps = {
                -- Toggle the file panel (sidebar) with opt+b instead of the
                -- default <leader>b, in every context that has that mapping.
                view = {
                    { "n", "<leader>b", false },
                    { "n", "<A-b>", toggle_files_keep_ratio, { desc = "Toggle the file panel" } },
                    { "n", "<leader>X", discard_all, { desc = "Discard all changes" } },
                },
                file_panel = {
                    { "n", "<leader>b", false },
                    { "n", "<cr>", open_entry_close_panel, { desc = "Open the diff and close the file panel" } },
                    { "n", "<A-b>", toggle_files_keep_ratio, { desc = "Toggle the file panel" } },
                    { "n", "<leader>X", discard_all, { desc = "Discard all changes" } },
                },
                file_history_panel = {
                    { "n", "<leader>b", false },
                    { "n", "<A-b>", toggle_files_keep_ratio, { desc = "Toggle the file panel" } },
                },
            },
            hooks = {
                -- Vim highlights a modified line as DiffChange/DiffText on both
                -- sides, so it reads the same colour left and right. Repaint the
                -- left pane ("a") in reds and the right pane ("b") in greens.
                diff_buf_win_enter = function(_, winid, ctx)
                    vim.schedule(function() vim.cmd("redrawtabline") end)
                    -- Use syntax folds in diff panes too, so zf toggles the
                    -- function/block under the cursor just like normal editing.
                    vim.wo[winid].foldmethod = "expr"
                    vim.wo[winid].foldexpr = "v:lua.vim.treesitter.foldexpr()"
                    vim.wo[winid].foldlevel = 99

                    if not ctx.layout_name:match("^diff2") then return end

                    if ctx.symbol == "a" then
                        vim.wo[winid].winhl = table.concat({
                            "DiffAdd:DiffviewDiffAddAsDelete",
                            "DiffDelete:DiffviewDiffDeleteDim",
                            "DiffChange:DiffviewDiffChangeAsDelete",
                            "DiffText:DiffviewDiffTextAsDelete",
                        }, ",")
                    elseif ctx.symbol == "b" then
                        vim.wo[winid].winhl = table.concat({
                            "DiffDelete:DiffviewDiffDeleteDim",
                            "DiffAdd:DiffAdd",
                            "DiffChange:DiffviewDiffChangeAsAdd",
                            "DiffText:DiffviewDiffTextAsAdd",
                        }, ",")
                    end
                end,
            },
        }
        
        -- automatically close (hide) the file panel when you open Diffview, by calling
        -- vim.keymap.set("n", "<leader>do", function()
        --     vim.cmd("DiffviewOpen")
        --     vim.cmd("DiffviewToggleFiles") -- automatically close the file panel
        -- end, { desc = "Open Diffview (no file panel)" })

        -- Switch tabs instead of closing views, keeping each command's opened files.
        local function toggle_diffview(command)
            local lib = require("diffview.lib")
            local view = lib.get_current_view()
            local tab = vim.api.nvim_get_current_tabpage()
            if view then
                local normal_tab = lib.get_prev_non_view_tabpage()
                if not normal_tab then
                    vim.cmd("tabnew")
                    normal_tab = vim.api.nvim_get_current_tabpage()
                end
                command = vim.t[tab].diffview_toggle_command or command
                local saved = vim.t[normal_tab].saved_diffview_tabs or {}
                saved[command] = tab
                vim.t[normal_tab].saved_diffview_tabs = saved
                vim.t[tab].diffview_toggle_command = command
                vim.api.nvim_set_current_tabpage(normal_tab)
                return
            end
            local saved = vim.t[tab].saved_diffview_tabs or {}
            local target = saved[command]
            if target and vim.api.nvim_tabpage_is_valid(target) then
                vim.api.nvim_set_current_tabpage(target)
                return
            end
            vim.cmd(command)
            view = lib.get_current_view()
            if view then
                saved[command] = view.tabpage
                vim.t[tab].saved_diffview_tabs = saved
                vim.t[view.tabpage].diffview_toggle_command = command
            end
        end

        vim.keymap.set('n', '<A-d>', function()
            toggle_diffview("DiffviewOpen -uno")
        end, { noremap = true, silent = true, desc = "Diffview Toggle" })
        -- Review the last commit without resetting it: the right side is still
        -- the real file on disk, so it stays editable.
        vim.keymap.set('n', '<A-D>', function()
            toggle_diffview("DiffviewOpen HEAD~1 -uno")
        end, { noremap = true, silent = true, desc = "Diffview last commit Toggle" })
        vim.keymap.set("n", "<A-f>", function()
            toggle_diffview("DiffviewFileHistory " .. vim.fn.fnameescape(vim.fn.expand("%:p")))
        end, { noremap = true, silent = true, desc = "Toggle file history of current file" })
        vim.keymap.set("n", "<A-F>", function()
            toggle_diffview("DiffviewFileHistory")
        end, { noremap = true, silent = true, desc = "Toggle history of whole repo" })

        -- Keep the 2-pane before/after layout whenever a file gets opened into
        -- a Diffview pane by other means (<leader>ff, <leader>gd, :e, ...).
        -- Files already in the change list are handed to Diffview. Any other
        -- file is added to the list as an extra entry (status " ", or "?" if
        -- untracked) so Diffview renders it like the rest -- identical panes
        -- if it's unmodified. Extras stay listed until the view is closed.
        local dv_async = require("diffview.async")
        local FileEntry = require("diffview.scene.file_entry").FileEntry
        local DiffView = require("diffview.scene.views.diff.diff_view").DiffView

        local function make_extra_entry(view, rel, status)
            return FileEntry.with_layout(DiffView.get_default_layout(), {
                adapter = view.adapter,
                path = rel,
                status = status,
                kind = "working",
                revs = { a = view.left, b = view.right },
            })
        end

        local function find_entry(files, rel)
            for _, f in files:iter() do
                if f.path == rel then return f end
            end
        end

        -- Insert in path order, matching git's, so that when an extra becomes
        -- modified, the refresh sees the same entry at the same spot rather
        -- than a delete + insert (which would jump away to another file).
        local function insert_sorted(list, entry)
            local i = #list + 1
            for j, f in ipairs(list) do
                if f.path > entry.path then i = j break end
            end
            table.insert(list, i, entry)
        end

        -- Diffview rebuilds its file list from git on every refresh (save,
        -- index change, tab enter). Re-add the extras each time so they stay.
        local function extras_of(view)
            if view._extra_paths then return view._extra_paths end
            view._extra_paths = {}
            local orig = view.get_updated_files
            view.get_updated_files = dv_async.wrap(function(self, callback)
                orig(self, function(err, files)
                    if not err and files then
                        for rel, status in pairs(self._extra_paths) do
                            if not find_entry(files, rel) then
                                insert_sorted(files.working, make_extra_entry(self, rel, status))
                            end
                        end
                    end
                    callback(err, files)
                end)
            end, 2)
            return view._extra_paths
        end

        local function open_in_diffview(view, rel, cursor)
            local entry = find_entry(view.files, rel)
            if not entry then
                -- Looked up here, not in the refresh: that runs in a fast
                -- event where blocking calls like :wait() aren't allowed.
                local tracked = vim.system(
                    { "git", "-C", view.adapter.ctx.toplevel, "ls-files", "--error-unmatch", "--", rel }
                ):wait().code == 0
                local status = tracked and " " or "?"
                entry = make_extra_entry(view, rel, status)
                extras_of(view)[rel] = status
                insert_sorted(view.files.working, entry)
                view.files:update_file_trees()
                view.panel:update_components()
                view.panel:render()
                view.panel:redraw()
            end

            view.emitter:once("file_open_post", function()
                vim.schedule(function()
                    local main = view.cur_layout:get_main_win().id
                    vim.api.nvim_set_current_win(main)
                    pcall(vim.api.nvim_win_set_cursor, main, cursor)
                    vim.cmd("normal! zz")
                end)
            end)
            view:set_file(entry, true, true)
        end

        local function layout_owns(layout, buf)
            for _, w in ipairs(layout.windows) do
                if w.file and w.file.bufnr == buf then return true end
            end
            return false
        end

        vim.api.nvim_create_autocmd("BufWinEnter", {
            group = vim.api.nvim_create_augroup("DiffviewKeepTwoPanes", { clear = true }),
            callback = function(ev)
                if vim.bo[ev.buf].buftype ~= "" then return end
                local view = require("diffview.lib").get_current_view()
                if not (view and view.class == DiffView and view.cur_layout) then return end
                local win = vim.api.nvim_get_current_win()
                if not vim.tbl_contains(vim.tbl_map(function(w) return w.id end, view.cur_layout.windows), win) then
                    return
                end
                if layout_owns(view.cur_layout, ev.buf) then return end

                -- Let the jump finish first (LSP sets the cursor after loading).
                vim.schedule(function()
                    if not (vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == ev.buf) then return end
                    if view ~= require("diffview.lib").get_current_view() then return end
                    if layout_owns(view.cur_layout, ev.buf) then return end

                    local rel = vim.fs.relpath(vim.fn.resolve(view.adapter.ctx.toplevel),
                        vim.fn.resolve(vim.api.nvim_buf_get_name(ev.buf)))
                    if not rel then return end -- outside the repo
                    open_in_diffview(view, rel, vim.api.nvim_win_get_cursor(win))
                end)
            end,
        })

    end,
}

local visual_multi = {
    "mg979/vim-visual-multi",
    branch = "master",
    event = "VeryLazy",
    init = function()
        local maps = {
            -- Visual Cursors (\\c default): from a visual selection, drops one
            -- cursor per line at the column where the selection started, and
            -- (for linewise/V selections, via VM_autoremove_empty_lines which
            -- defaults on) automatically skips lines with no character there.
            -- Exactly the "cursor per selected line, skip empty lines" behavior.
            ["Visual Cursors"] = "<M-I>",
        }
        -- nvim 0.13 adds cursors natively with these keys (keymaps.lua)
        -- (Fill a local table: vim.g.VM_maps[...] = ... would edit a copy.)
        if vim.fn.has("nvim-0.13") == 0 then
            maps["Add Cursor Down"] = "<D-A-j>"
            maps["Add Cursor Up"] = "<D-A-k>"
            -- \\A default: "Select All" selects all occurrences of the word
            -- under the cursor (normal mode), "Visual All" does the same for
            -- the current visual selection (visual mode). Both share \\A by
            -- default, so both need remapping to keep <M-CR> working in
            -- either mode.
            maps["Select All"] = "<M-CR>"
            maps["Visual All"] = "<M-CR>"
        else
            -- VM always maps <C-n>; "" frees it for nvim's own cursors
            maps["Find Under"] = ""
            maps["Find Subword Under"] = ""
        end
        vim.g.VM_maps = maps

        -- Match the global H/L remap (keymaps.lua: H -> ^, L -> $) inside VM's
        -- own motion handling, since VM intercepts h/j/k/l/etc. itself while
        -- multiple cursors are active and doesn't fall back to normal buffer
        -- mappings for them.
        vim.g.VM_custom_motions = {
            H = "^",
            L = "$",
        }

        -- VM hijacks the whole statusline by default (g:VM_set_statusline == 2),
        -- which blanks out lualine entirely while multi-cursor is active. Turn
        -- that off so lualine keeps rendering (see the VM-aware component in
        -- the lualine config below) instead of VM's own statusline.
        vim.g.VM_set_statusline = 0

        -- VM_maps only accepts one key per action, and "Exit" already owns <Esc>.
        -- Add <C-c> as a second exit key by hooking the autocmd VM fires right
        -- after it sets up its buffer-local mappings, and remove it again on
        -- exit -- VM only unmaps its own buffer-local keys, not ours, so
        -- leaving this mapped after exit calls <Plug>(VM-Exit) against a
        -- buffer whose VM state has already been torn down (E716: Key not
        -- present in Dictionary: "Vars").
        local buf
        vim.api.nvim_create_autocmd("User", {
            pattern = "visual_multi_mappings",
            callback = function()
                buf = vim.api.nvim_get_current_buf()
                vim.keymap.set("n", "<C-c>", "<Plug>(VM-Exit)",
                    { buffer = buf, desc = "Exit visual-multi" })
            end,
        })
        vim.api.nvim_create_autocmd("User", {
            pattern = "visual_multi_exit",
            callback = function()
                if buf and vim.api.nvim_buf_is_valid(buf) then
                    pcall(vim.keymap.del, "n", "<C-c>", { buffer = buf })
                end
            end,
        })
    end,
}

local nvim_autopairs = {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    config = function()
        require("nvim-autopairs").setup {}
    end,
}

local devicons = {
    "nvim-tree/nvim-web-devicons",
}

local commentor =
{
    'numToStr/Comment.nvim',
    config = function()
        require('Comment').setup(
            {
                toggler = {
                    line = '<leader>/',  -- line comment toggle
                    block = '<leader>.', -- block comment toggle
                },
                opleader = {
                    line = '<leader>/',  -- visual mode line comment
                    block = '<leader>.', -- visual mode block comment
                },
            }
        )
    end
}

local bufferline = {
    "akinsho/bufferline.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
        -- Paint the focused buffer as a raised catppuccin "surface1" tab with
        -- lavender text. Every *_selected part (icon, diagnostics, modified
        -- dot, slant edges...) needs the same bg or the tab looks patchy.
        local C = require("catppuccin.palettes").get_palette("mocha")
        local selected = {}
        for _, group in ipairs({
            "numbers", "diagnostic", "modified", "duplicate", "pick",
            "close_button", "indicator",
            "hint", "hint_diagnostic", "info", "info_diagnostic",
            "warning", "warning_diagnostic", "error", "error_diagnostic",
        }) do
            selected[group .. "_selected"] = { bg = C.surface1 }
        end
        selected.buffer_selected = { fg = C.lavender, bg = C.surface1, bold = true, italic = false }
        selected.separator_selected = { fg = "#292c33", bg = C.surface1 }
        selected.separator = { fg = "#292c33" }
        selected.separator_visible = { fg = "#292c33" }

        require("bufferline").setup({
            options = {
                mode = "buffers",
                numbers = "none",
                diagnostics = "nvim_lsp",
                show_buffer_close_icons = false,
                show_close_icon = false,
                separator_style = "slant",
            },
            highlights = selected,
        })
        require("diffview_tabline").setup()
    end,
}

local render_markdown = {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
    ft = { "markdown" },
    config = function()
        require("render-markdown").setup({})
    end,
}

local lualine = {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
        require("lualine").setup({
            options = {
                theme = "catppuccin-mocha",
            },
            sections = {
                lualine_a = {
                    "mode",
                    -- vim-visual-multi never leaves normal mode (mode()
                    -- stays "n" the whole time you have multiple cursors),
                    -- so the plain "mode" component above is stuck on
                    -- NORMAL and can't tell extend/cursor/insert apart.
                    -- Read VM's own state instead.
                    function()
                        if not vim.b.visual_multi then
                            return ""
                        end
                        local m = vim.fn.mode()
                        if m:match("^[iR]") then
                            return "VM-INSERT"
                        end
                        return (vim.g.Vm and vim.g.Vm.extend_mode == 1) and "VM-EXTEND" or "VM-CURSOR"
                    end,
                },
                lualine_b = {},
                lualine_c = {},
                lualine_x = {},
                lualine_y = {},
                lualine_z = {
                    -- "[2/10]" in a diff: current chunk / total chunks.
                    function() return require("diff_position").label() end,
                    "searchcount", "selectioncount", "progress",
                },
            },
            inactive_sections = {
                lualine_a = {},
                lualine_b = {},
                lualine_c = {},
                lualine_x = {},
                lualine_y = {},
                lualine_z = {},
            },
        })
    end,
}

local which_key = {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
}

-- Formatting. Shells out to each filetype's standalone formatter (not the
-- LSP server) so formatting is decoupled from whichever LSP happens to be
-- attached and deterministic. Manual-only: no format_on_save, so ":w" never
-- touches the buffer -- format explicitly with <leader>cf.
local conform = {
    "stevearc/conform.nvim",
    cmd = { "ConformInfo" },
    keys = {
        {
            "<leader>cf",
            function()
                require("conform").format({ async = true, lsp_format = "fallback" })
            end,
            mode = { "n", "v" },
            desc = "Format buffer/selection",
        },
    },
    opts = {
        formatters_by_ft = {
            lua = { "stylua" },
            python = { "isort", "black" },
            c = { "clang_format" },
            cpp = { "clang_format" },
        },
    },
}

-- Harpoon2: mark a handful of files (typically the ones you're actively
-- bouncing between in a task) and jump straight to them by slot, skipping
-- the fuzzy-find/tree-navigate step entirely.
local harpoon = {
    "ThePrimeagen/harpoon",
    branch = "harpoon2",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
        local harpoon = require("harpoon")
        harpoon:setup()

        vim.keymap.set("n", "<leader>ha", function() harpoon:list():add() end,
            { desc = "Harpoon: add file" })
        vim.keymap.set("n", "<leader>he", function() harpoon.ui:toggle_quick_menu(harpoon:list()) end,
            { desc = "Harpoon: toggle quick menu" })

        for i = 1, 4 do
            vim.keymap.set("n", "<A-S-" .. i .. ">", function() harpoon:list():select(i) end,
                { desc = "Harpoon: jump to file " .. i })
        end

        vim.keymap.set("n", "<A-S-n>", function() harpoon:list():next({ ui_nav_wrap = true }) end,
            { desc = "Harpoon: cycle to next file (wraps)" })
        vim.keymap.set("n", "<A-S-p>", function() harpoon:list():prev({ ui_nav_wrap = true }) end,
            { desc = "Harpoon: cycle to previous file (wraps)" })

        -- Route the quick menu through Telescope instead of harpoon's floating
        -- window, so it gets fuzzy filtering, preview, and the same <C-j>/<C-k>
        -- selection-move mappings as every other picker (see telescope config
        -- above). <CR> opens the file, <C-d> removes it from the list.
        local function toggle_telescope(list)
            local conf = require("telescope.config").values
            local paths = {}
            for _, item in ipairs(list.items) do
                table.insert(paths, item.value)
            end

            require("telescope.pickers").new({}, {
                prompt_title = "Harpoon",
                finder = require("telescope.finders").new_table({ results = paths }),
                previewer = conf.file_previewer({}),
                sorter = conf.generic_sorter({}),
                attach_mappings = function(prompt_bufnr, map)
                    local function remove_from_list()
                        local state = require("telescope.actions.state")
                        local selection = state.get_selected_entry()
                        list:remove_at(selection.index)
                        state.get_current_picker(prompt_bufnr):refresh(
                            require("telescope.finders").new_table({ results = paths }))
                    end
                    map("i", "<C-d>", remove_from_list)
                    map("n", "<C-d>", remove_from_list)
                    return true
                end,
            }):find()
        end
        vim.keymap.set("n", "<leader>hh", function() toggle_telescope(harpoon:list()) end,
            { desc = "Harpoon: list (Telescope)" })
    end,
}

-- Highlights TODO/FIXME/HACK/etc. comments and lists them via Telescope.
local todo_comments = {
    "folke/todo-comments.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    event = "BufReadPost",
    config = function()
        require("todo-comments").setup({
            -- Catppuccin mocha's pink, softer than the plugin's default
            -- saturated red/blue so TODO stands out without being harsh.
            colors = {
                pink = { "#f5c2e7" },
            },
            keywords = {
                TODO = { icon = " ", color = "pink" },
            },
        })

        vim.keymap.set("n", "<leader>ft", "<cmd>TodoTelescope<CR>", { desc = "Find TODOs" })
        vim.keymap.set("n", "]t", function() require("todo-comments").jump_next() end,
            { desc = "Next TODO comment" })
        vim.keymap.set("n", "[t", function() require("todo-comments").jump_prev() end,
            { desc = "Previous TODO comment" })
    end,
}

-- Label-based jumps: press s, type a few chars, then the label shown next to
-- the match you want. S selects a whole Treesitter node (function, block, ...).
-- Also adds jump labels to the built-in f/F/t/T motions.
local flash = {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {},
    keys = {
        { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
        { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash Treesitter" },
    },
}

return {
    commentor,
    devicons,
    colortheme,
    lualine,
    bufferline,
    telescope,
    treesitter,
    blink_cmp,
    lspconfig,
    which_key,
    conform,
    gitsigns,
    git_fugitive,
    lazygit,
    copilot,
    toggleterm,
    yazi,
    neo_tree,
    treesitter_context,
    diffview,
    harpoon,
    nvim_autopairs,
    visual_multi,
    render_markdown,
    todo_comments,
    flash,
}
