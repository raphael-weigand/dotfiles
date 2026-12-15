-- Nvim 0.13: native multicursor, no external cursor engine.
if vim.fn.has("nvim-0.13") == 1 then
    local map = vim.keymap.set
    local ns = vim.api.nvim_create_namespace("nvim.multicursor")
    local function active()
        return #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { limit = 1 }) > 0
    end
    local function match(direction)
        if not active() then
            local word = vim.fn.expand("<cword>")
            if word == "" then return end
            vim.fn.setreg("/", [[\<]] .. vim.fn.escape(word, [[\]]) .. [[\>]])
        end
        local pos = vim.api.nvim_win_get_cursor(0)
        local found = vim.fn.searchpos(vim.fn.getreg("/"), "n" .. (direction < 0 and "b" or ""))
        if found[1] == 0 or (found[1] == pos[1] and found[2] == pos[2] + 1) then return end
        vim.cmd("normal! 1Q")
        vim.api.nvim_win_set_cursor(0, { found[1], found[2] - 1 })
    end
    map("n", "<M-.>", function() match(1) end, { desc = "Multi-cursor: add next match" })
    map("n", "<M-,>", function() match(-1) end, { desc = "Multi-cursor: add previous match" })
    map("n", "<leader>ma", "zq*", { desc = "Multi-cursor: all word matches" })
    map("n", "<M-S-.>", "q=n", { desc = "Multi-cursor: skip next match" })
    map("n", "<leader>ms", "q=n", { desc = "Multi-cursor: skip next match" })
    map("n", "<leader>mS", "q=N", { desc = "Multi-cursor: skip previous match" })
    map("n", "<leader>md", "Q", { desc = "Multi-cursor: add/remove cursor" })
    map("x", "<leader>mv", "Q", { desc = "Multi-cursor: visual lines" })
    map("n", "<leader>ml", "q=", { desc = "Multi-cursor: toggle follow" })
    local function vertical(delta)
        local pos = vim.api.nvim_win_get_cursor(0)
        local row = pos[1] + delta
        if row < 1 or row > vim.api.nvim_buf_line_count(0) then return end
        vim.cmd("normal! 1Q")
        vim.cmd("normal! " .. (delta > 0 and "j" or "k"))
    end
    map("n", "<M-j>", function() vertical(1) end, { desc = "Multi-cursor: add below" })
    map("n", "<M-k>", function() vertical(-1) end, { desc = "Multi-cursor: add above" })
    -- Native Ctrl-L clears cursors; visual Q places cursors on selected lines.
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
