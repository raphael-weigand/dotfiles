-- Highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
    desc = "Highlight yanked text",
    group = vim.api.nvim_create_augroup("highlight-yank", { clear = true }),
    callback = function()
        if vim.hl.hl_op then
            vim.hl.hl_op()
        else
            vim.hl.on_yank()
        end
    end,
})

-- Remove trailing whitespace before saving while preserving the cursor position.
local trim_whitespace_group = vim.api.nvim_create_augroup("trim-trailing-whitespace", { clear = true })
vim.api.nvim_create_autocmd("BufWritePre", {
    desc = "Remove trailing whitespace",
    group = trim_whitespace_group,
    pattern = { "*.c", "*.h", "*.cpp", "*.hpp", "*.cc", "*.hh", "*.lua", "*.py", "*.php", "*.js", "*.ts", "*.json", "*.css", "*.scss", "*.html", "*.md", "*.yml", "*.yaml", "*.sh" },
    callback = function()
        local cursor = vim.api.nvim_win_get_cursor(0)
        vim.cmd([[silent! keepjumps keeppatterns %s/\s\+$//e]])
        pcall(vim.api.nvim_win_set_cursor, 0, cursor)
    end,
})

-- Keep search highlighting while actively searching/navigating, but clear it
-- as soon as another Normal-mode command is used.
local search_keys = {
    ["/"] = true,
    ["?"] = true,
    ["*"] = true,
    ["#"] = true,
    ["n"] = true,
    ["N"] = true,
}

local search_highlight_ns = vim.api.nvim_create_namespace("auto-nohlsearch")
vim.on_key(function(key)
    local mode = vim.api.nvim_get_mode().mode
    if mode == "n" and vim.v.hlsearch == 1 and not search_keys[key] then
        vim.v.hlsearch = 0
    end
end, search_highlight_ns)

-- Replace the word under the cursor throughout the current buffer.
vim.keymap.set("n", "<leader>sr", function()
    local word = vim.fn.expand("<cword>")
    if word == "" then
        return
    end

    vim.ui.input({ prompt = "Replace '" .. word .. "' with: ", default = word}, function(replacement)
        if replacement == nil then
            return
        end

        local pattern = vim.fn.escape(word, [[\/]])
        local escaped_replacement = vim.fn.escape(replacement, [[\/&]])
        vim.cmd("%s/\\<" .. pattern .. "\\>/" .. escaped_replacement .. "/gc")
    end)
end, { desc = "Replace word under cursor" })

-- Move selected lines while keeping the selection
vim.keymap.set("v", "<C-k>", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })
vim.keymap.set("v", "<C-j>", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })

-- Buffers: same bindings as VsVim's previous/next document.
vim.keymap.set("n", "[b", "<cmd>bprevious<CR>", { desc = "Previous buffer" })
vim.keymap.set("n", "]b", "<cmd>bnext<CR>", { desc = "Next buffer" })

-- Documents: mirror the VsVim window/document workflow.
vim.keymap.set("n", "<leader>ww", "<cmd>write<CR>", { desc = "Save buffer" })
vim.keymap.set("n", "<leader>wa", "<cmd>wall<CR>", { desc = "Save all buffers" })

-- Build gets its own namespace; <leader>m remains reserved for multi-cursor.
local function find_makefile()
    local start_path = vim.api.nvim_buf_get_name(0)
    if start_path == "" then
        start_path = vim.fn.getcwd()
    else
        start_path = vim.fs.dirname(start_path)
    end

    return vim.fs.find({ "Makefile", "makefile", "GNUmakefile" }, {
        path = start_path,
        upward = true,
        type = "file",
    })[1]
end

local function make_target()
    local makefile = find_makefile()
    if not makefile then
        vim.notify("No Makefile found", vim.log.levels.WARN)
        return
    end

    local targets = {}
    local seen = {}

    for line in io.lines(makefile) do
        if not line:match("^%s") and not line:match("^#") then
            local colon = line:find(":", 1, true)
            if colon and line:sub(colon + 1, colon + 1) ~= "=" then
                local lhs = line:sub(1, colon - 1):match("^%s*(.-)%s*$")
                if lhs and lhs ~= "" then
                    for target in lhs:gmatch("%S+") do
                        if not target:match("^%.")
                            and not target:find("%%", 1, true)
                            and not target:find("$", 1, true)
                            and not seen[target]
                        then
                            seen[target] = true
                            table.insert(targets, target)
                        end
                    end
                end
            end
        end
    end

    if #targets == 0 then
        vim.notify("No Make targets found", vim.log.levels.WARN)
        return
    end

    table.sort(targets)

    vim.ui.select(targets, { prompt = "Make target:" }, function(target)
        if not target then
            return
        end

        local make_dir = vim.fs.dirname(makefile)
        vim.cmd("make -C " .. vim.fn.fnameescape(make_dir) .. " " .. vim.fn.fnameescape(target))
    end)
end

vim.keymap.set("n", "<leader>bt", make_target, { desc = "Select Make target" })
vim.keymap.set("n", "<leader>bb", "<cmd>make<CR>", { desc = "Build with :make" })

-- Quickfix
vim.keymap.set("n", "]q", "<cmd>cnext<CR>", { desc = "Next quickfix item" })
vim.keymap.set("n", "[q", "<cmd>cprevious<CR>", { desc = "Previous quickfix item" })

local function toggle_quickfix()
    for _, win in ipairs(vim.fn.getwininfo()) do
        if win.quickfix == 1 and win.loclist == 0 then
            vim.cmd.cclose()
            return
        end
    end

    vim.cmd.copen()
end

vim.keymap.set("n", "<leader>q", toggle_quickfix, { desc = "Toggle quickfix" })

-- Native terminal in a bottom split
local terminal_buf = nil

local function toggle_terminal()
    if terminal_buf and vim.api.nvim_buf_is_valid(terminal_buf) then
        local terminal_win = vim.fn.bufwinid(terminal_buf)
        if terminal_win ~= -1 then
            vim.api.nvim_win_close(terminal_win, true)
            return
        end

        vim.cmd("botright split")
        vim.cmd("resize 12")
        vim.api.nvim_win_set_buf(0, terminal_buf)
        vim.cmd("startinsert")
        return
    end

    vim.cmd("botright 12split")
    vim.cmd("terminal")
    terminal_buf = vim.api.nvim_get_current_buf()
    vim.bo[terminal_buf].buflisted = false
    vim.cmd("startinsert")
end

vim.keymap.set({ "n", "t" }, "<leader>ö", toggle_terminal, { desc = "Toggle terminal" })

-- Show whitespace only while selecting text
local visual_list_group = vim.api.nvim_create_augroup("VisualListChars", { clear = true })

vim.api.nvim_create_autocmd("ModeChanged", {
    group = visual_list_group,
    pattern = "*:[vV\22]*",
    callback = function()
        vim.opt_local.list = true
    end,
})

vim.api.nvim_create_autocmd("ModeChanged", {
    group = visual_list_group,
    pattern = "[vV\22]*:*",
    callback = function()
        vim.opt_local.list = false
    end,
})

vim.opt.listchars = {
    space = "·",
    tab = "» ",
    trail = "·",
}

-- CTRL-Backspace is like normal delete
vim.keymap.set("i", "<C-BS>", "<C-w>", {
  desc = "Delete previous word",
})

-- Paste ohne Yank zu zerstören
vim.keymap.set("x", "<leader>p", [["_dP]])

-- Delete ohne Yank zu zerstören
vim.keymap.set({ "n", "v" }, "<leader>d", [["_d]])

-- Beim Scrollen Cursor zentrieren
vim.keymap.set("n", "<C-d>", "<C-d>zz")
vim.keymap.set("n", "<C-u>", "<C-u>zz")

