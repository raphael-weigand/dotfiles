-- Native insert completion on Nvim 0.13; keep the old stack on 0.12.
if vim.fn.has("nvim-0.13") == 1 then
    vim.opt.completeopt = { "menuone", "noselect", "popup" }
    vim.opt.autocomplete = true
    vim.opt.complete = { ".", "w", "b" }
    local group = vim.api.nvim_create_augroup("native-completion", { clear = true })
    vim.api.nvim_create_autocmd("LspAttach", {
        group = group,
        callback = function(ev)
            local client = vim.lsp.get_client_by_id(ev.data.client_id)
            if client and client:supports_method("textDocument/completion", ev.buf) then
                vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
                vim.bo[ev.buf].omnifunc = "v:lua.vim.lsp.omnifunc"
                vim.opt_local.complete:prepend("o")
            end
        end,
    })
    vim.keymap.set("i", "<C-Space>", function()
        if vim.fn.pumvisible() == 1 then return end
        vim.lsp.completion.get()
    end, { desc = "LSP completion" })
    vim.keymap.set("i", "<CR>", function()
        if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected >= 0 then
            return "<C-y>"
        end
        return "<CR>"
    end, { expr = true, desc = "Confirm selected completion or newline" })
    for _, entry in ipairs({ { "<Tab>", 1 }, { "<S-Tab>", -1 } }) do
        vim.keymap.set({ "i", "s" }, entry[1], function()
            if vim.fn.pumvisible() == 1 then
                return entry[2] == 1 and "<C-n>" or "<C-p>"
            end
            if vim.snippet.active({ direction = entry[2] }) then
                return "<Cmd>lua vim.snippet.jump(" .. entry[2] .. ")<CR>"
            end
            return entry[1]
        end, { expr = true, desc = "Completion or snippet navigation" })
    end
    return {}
end

return {
    {
        "hrsh7th/nvim-cmp",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
            "L3MON4D3/LuaSnip",
            "saadparwaiz1/cmp_luasnip",
            "rafamadriz/friendly-snippets",
        },
        config = function()
            local cmp = require("cmp")
            local luasnip = require("luasnip")

            require("luasnip.loaders.from_vscode").lazy_load()

            cmp.setup({
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                window = {
                    completion = {
                        border = "none",
                        winhighlight = "Normal:Pmenu,FloatBorder:Pmenu,CursorLine:PmenuSel,Search:None",
                    },
                    documentation = {
                        border = "none",
                        winhighlight = "Normal:NormalFloat,FloatBorder:NormalFloat,CursorLine:Visual,Search:None",
                    },
                },
                mapping = cmp.mapping.preset.insert({
                    ["<C-b>"] = cmp.mapping.scroll_docs(-4),
                    ["<C-f>"] = cmp.mapping.scroll_docs(4),
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<C-e>"] = cmp.mapping.abort(),
                    ["<CR>"] = cmp.mapping.confirm({ select = false }),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" },
                    { name = "luasnip" },
                }, {
                    { name = "buffer" },
                    { name = "path" },
                }),
            })
        end,
    },
}
