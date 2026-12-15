return {
    {
        "williamboman/mason.nvim",
        opts = {
            ui = {
                icons = {
                    package_installed = "✓",
                    package_pending = "➜",
                    package_uninstalled = "○",
                },
            },
        },
    },
    {
        "williamboman/mason-lspconfig.nvim",
        dependencies = { "williamboman/mason.nvim" },
        opts = {},
    },
    {
        "neovim/nvim-lspconfig",
        dependencies = {
            "williamboman/mason-lspconfig.nvim",
            { "hrsh7th/cmp-nvim-lsp", enabled = vim.fn.has("nvim-0.13") == 0 },
            {
                "folke/lazydev.nvim",
                ft="lua", -- only load on lua files
                opts = {
                    library = {
                        { path = "${3rd}/luv/library", words = { "vim%.uv" }},
                    }
                }
            }
        },
        config = function()
            if vim.fn.has("nvim-0.13") == 0 then
                vim.lsp.config("*", {
                    capabilities = require("cmp_nvim_lsp").default_capabilities(),
                })
            else
                vim.lsp.config("*", {
                    capabilities = { textDocument = { completion = {
                        completionItem = { snippetSupport = true },
                    } } },
                })
            end

            -- Lua-specific settings. Installed Mason servers are enabled by
            -- mason-lspconfig automatically.
            vim.lsp.config("lua_ls", {
                settings = {
                    Lua = {
                        diagnostics = {
                            globals = { "vim" },
                        },
                    },
                },
            })

            -- Buffer-local mappings only exist while an LSP client is attached.
            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("lsp-keymaps", { clear = true }),
                callback = function(event)
                    local opts = { buffer = event.buf, silent = true }
                    local map = function(lhs, rhs, desc)
                        vim.keymap.set("n", lhs, rhs, vim.tbl_extend("force", opts, { desc = desc }))
                    end

                    -- Code navigation: keep IDE-style actions grouped under <leader>g.
                    -- map("<leader>gd", vim.lsp.buf.definition, "LSP: Go to definition")
                    -- map("<leader>gi", vim.lsp.buf.implementation, "LSP: Go to implementation")
                    -- map("<leader>gr", vim.lsp.buf.references, "LSP: References")
                    -- map("K", vim.lsp.buf.hover, "LSP: Hover")

                    -- map("<leader>ca", vim.lsp.buf.code_action, "LSP: Code action")
                    -- map("<leader>rn", vim.lsp.buf.rename, "LSP: Rename")
                    map("<leader>gf", function()
                        vim.lsp.buf.format({ async = true })
                    end, "LSP: Format buffer")

                    -- Tsoding formats whole C-family buffers with astyle. Keep
                    -- the same workflow, but use the attached LSP/clangd so
                    -- project .clang-format settings are respected.
                    if vim.bo[event.buf].filetype == "c" or vim.bo[event.buf].filetype == "cpp" then
                        map("<leader>cf", function()
                            vim.lsp.buf.format({
                                async = false,
                                bufnr = event.buf,
                                filter = function(client)
                                    return client.name == "clangd"
                                end,
                            })
                        end, "C/C++: Format buffer")
                    end
                end,
            })
        end,
    },
}
