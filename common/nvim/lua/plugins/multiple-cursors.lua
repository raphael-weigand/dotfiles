-- Native multicursor on Nvim 0.13; retain the plugin on older versions.
if vim.fn.has("nvim-0.13") == 1 then
    local map = vim.keymap.set
    local ns = vim.api.nvim_create_namespace("nvim.multicursor")
    local function step(backward, add)
        local pos = vim.api.nvim_win_get_cursor(0)
        if #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { limit = 1 }) == 0 then
            local word = vim.fn.expand("<cword>")
            if word == "" then return end
            vim.fn.setreg("/", [[\<\V]] .. vim.fn.escape(word, [[\]]) .. [[\m\>]])
        end
        local found = vim.fn.searchpos(vim.fn.getreg("/"), backward and "bn" or "n")
        if found[1] == 0 or (found[1] == pos[1] and found[2] == pos[2] + 1) then return end
        if add then
            vim.api.nvim_buf_set_extmark(0, ns, pos[1] - 1, pos[2], {})
        end
        vim.api.nvim_win_set_cursor(0, { found[1], found[2] - 1 })
    end
    map("n", "<M-.>", function() step(false, true) end, { desc = "Multi-cursor: add and advance" })
    map("n", "<M-,>", function() step(true, true) end, { desc = "Multi-cursor: add and go back" })
    map("n", "<M-S-.>", function() step(false, false) end, { desc = "Multi-cursor: skip next match" })
    map("n", "<leader>ms", function() step(false, false) end, { desc = "Multi-cursor: skip next match" })
    map("n", "<leader>mS", function() step(true, false) end, { desc = "Multi-cursor: skip previous match" })
    map("n", "<leader>ma", "zq*", { desc = "Multi-cursor: all word matches" })
    map("n", "<leader>md", "Q", { desc = "Multi-cursor: add/remove cursor" })
    map("x", "<leader>mv", "Q", { desc = "Multi-cursor: visual lines" })
    map("n", "<leader>ml", "q=", { desc = "Multi-cursor: toggle follow" })
    map("n", "<M-j>", "1Qj", { desc = "Multi-cursor: add below" })
    map("n", "<M-k>", "1Qk", { desc = "Multi-cursor: add above" })
    return {}
end

-- Keep the existing implementation on older Neovim versions.
return {
    {
        "brenton-leighton/multiple-cursors.nvim",
        version = "*",
        opts = {
            -- Add matches across the whole buffer, not only the visible window.
            match_visible_only = false,

            -- Completion popups and multi-cursor insert mode don't mix well.
            pre_hook = function()
                local ok, cmp = pcall(require, "cmp")
                if ok then
                    cmp.setup({ enabled = false })
                end
            end,
            post_hook = function()
                local ok, cmp = pcall(require, "cmp")
                if ok then
                    cmp.setup({ enabled = true })
                end
            end,
        },
        keys = {
            {
                "<leader>ma",
                "<cmd>MultipleCursorsAddMatches<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: all matches",
            },
            {
                "<M-.>",
                "<cmd>MultipleCursorsAddJumpNextMatch<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: add next match",
            },
            {
                "<M-,>",
                "<cmd>MultipleCursorsAddJumpPrevMatch<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: add previous match",
            },
            {
                "<leader>ms",
                "<cmd>MultipleCursorsJumpNextMatch<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: skip next match",
            },
            {
                "<leader>mS",
                "<cmd>MultipleCursorsJumpPrevMatch<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: skip previous match",
            },
            {
                "<leader>md",
                "<cmd>MultipleCursorsAddDelete<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: add/remove cursor",
            },
            {
                "<leader>mv",
                "<cmd>MultipleCursorsAddVisualArea<CR>",
                mode = "x",
                desc = "Multi-cursor: visual lines",
            },
            {
                "<leader>ml",
                "<cmd>MultipleCursorsLockToggle<CR>",
                mode = { "n", "x" },
                desc = "Multi-cursor: toggle lock",
            },
            {
                "<M-k>",
                "<cmd>MultipleCursorsAddUp<CR>",
                mode = { "n", "i", "x" },
                desc = "Multi-cursor: add above",
            },
            {
                "<M-j>",
                "<cmd>MultipleCursorsAddDown<CR>",
                mode = { "n", "i", "x" },
                desc = "Multi-cursor: add below",
            },
        },
    },
}
