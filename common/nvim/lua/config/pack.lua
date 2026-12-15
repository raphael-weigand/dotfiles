-- Native package manager. Reuse the existing modular configuration functions;
-- package loading, dependency order and setup are explicit, not a lazy.nvim shim.
local function gh(name) return "https://github.com/" .. name end
local function spec(module, index)
    local s = require("plugins." .. module)
    return index and s[index] or s
end
local function setup(s, module)
    local opts = type(s.opts) == "function" and s.opts() or s.opts
    if s.config then s.config(s, opts)
    elseif module then require(module).setup(opts or {}) end
    for _, key in ipairs(s.keys or {}) do
        vim.keymap.set(key.mode or "n", key[1], key[2], { desc = key.desc, silent = true })
    end
end

-- Build hooks must be registered before the first add (including lockfile installs).
vim.api.nvim_create_autocmd("PackChanged", {
    group = vim.api.nvim_create_augroup("dotfiles-pack-build", { clear = true }),
    callback = function(ev)
        if ev.data.kind ~= "install" and ev.data.kind ~= "update" then return end
        if ev.data.spec.name == "telescope-fzf-native.nvim" then
            local result = vim.system({ "make" }, { cwd = ev.data.path, text = true }):wait()
            if result.code ~= 0 then error(result.stderr or "fzf build failed") end
        elseif ev.data.spec.name == "nvim-treesitter" then
            vim.g.dotfiles_ts_update = true
        end
    end,
})

-- Compile-mode reads its global settings during plugin loading.
local compile = spec("compile-mode")
compile.config()

vim.pack.add({
    gh("nvim-lua/plenary.nvim"),
    gh("nvim-tree/nvim-web-devicons"),
    gh("nvim-mini/mini.icons"),
    gh("blazkowolf/gruber-darker.nvim"),
    gh("nvim-lualine/lualine.nvim"),
    gh("hrsh7th/nvim-cmp"),
    gh("hrsh7th/cmp-nvim-lsp"),
    gh("hrsh7th/cmp-buffer"),
    gh("L3MON4D3/LuaSnip"),
    gh("saadparwaiz1/cmp_luasnip"),
    gh("rafamadriz/friendly-snippets"),
    gh("neovim/nvim-lspconfig"),
    gh("williamboman/mason.nvim"),
    gh("williamboman/mason-lspconfig.nvim"),
    gh("folke/lazydev.nvim"),
    { src = gh("neovim-treesitter/nvim-treesitter"), version = "main" },
    { src = gh("nvim-treesitter/nvim-treesitter-context"), version = "master" },
    gh("nvim-telescope/telescope.nvim"),
    gh("nvim-telescope/telescope-fzf-native.nvim"),
    gh("nvim-telescope/telescope-ui-select.nvim"),
    gh("sindrets/diffview.nvim"),
    gh("NeogitOrg/neogit"),
    gh("stevearc/oil.nvim"),
    { src = gh("ej-shafran/compile-mode.nvim"), version = vim.version.range("^5.0.0") },
    gh("DNLHC/glance.nvim"),
    { src = gh("nvim-mini/mini.align"), version = vim.version.range("*") },
    gh("christoomey/vim-tmux-navigator"),
})

setup(spec("colorscheme", 1))
setup(spec("lualine", 1))
setup(spec("completions", 1))
setup(spec("lsp-config", 1), "mason")
setup(spec("lsp-config", 2), "mason-lspconfig")
setup(spec("lsp-config", 3))
setup(spec("lsp-config", 3).dependencies[3], "lazydev")
setup(spec("treesitter"))
setup(spec("treesitter-context"))
if vim.g.dotfiles_ts_update then
    vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        callback = function() vim.cmd("TSUpdate") end,
    })
end
setup(spec("mini-align", 1), "mini.align")
require("mini.icons").setup({})
setup(spec("oil"), "oil")
setup(compile)
setup(spec("glance", 1), "glance")
setup(spec("nvim-tmux-navigator", 1))
setup(spec("neogit"), "neogit")
setup(spec("telescope", 1))
-- This module registers native mappings and returns no plugin specs on 0.13.
require("plugins.multiple-cursors")

-- TATR is a local working tree, not a remotely managed package.
local tatr = spec("tatr")
if vim.fn.isdirectory(tatr.dir) == 1 then
    vim.opt.rtp:prepend(tatr.dir)
    setup(tatr)
end
