-- Native global statusline, using the existing Gruber Darker palette.
local M = {}
local modes = {
    n = { "NORMAL", "Normal" }, i = { "INSERT", "Insert" },
    v = { "VISUAL", "Visual" }, V = { "V-LINE", "Visual" },
    ["\22"] = { "V-BLOCK", "Visual" }, R = { "REPLACE", "Replace" },
    c = { "COMMAND", "Command" }, t = { "TERMINAL", "Insert" },
    s = { "SELECT", "Visual" }, S = { "S-LINE", "Visual" },
    ["\19"] = { "S-BLOCK", "Visual" },
}
local function highlights()
    local colors = { Normal = "#ffdd33", Insert = "#73c936", Visual = "#9e95c7",
        Replace = "#f43841", Command = "#96a6c8" }
    for name, color in pairs(colors) do
        vim.api.nvim_set_hl(0, "DotStatus" .. name, { fg = "#181818", bg = color, bold = true })
    end
    vim.api.nvim_set_hl(0, "DotStatusBody", { fg = "#e4e4ef", bg = "#453d41" })
    vim.api.nvim_set_hl(0, "DotStatusGitAdd", { fg = "#73c936", bg = "#453d41" })
    vim.api.nvim_set_hl(0, "DotStatusGitDelete", { fg = "#f43841", bg = "#453d41" })
    vim.api.nvim_set_hl(0, "DotStatusPositionLabel", { fg = "#95a99f", bg = "#453d41" })
    vim.api.nvim_set_hl(0, "DotStatusPositionValue", { fg = "#e4e4ef", bg = "#453d41", bold = true })
    vim.api.nvim_set_hl(0, "DotStatusMuted", { fg = "#95a99f", bg = "#181818" })
end
-- Cache Git information per buffer; never spawn Git during statusline redraw.
local git_cache, git_generation = {}, {}
local function refresh_git(buf)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local file = vim.api.nvim_buf_get_name(buf)
    git_generation[buf] = (git_generation[buf] or 0) + 1
    local generation = git_generation[buf]
    if file == "" or vim.bo[buf].buftype ~= "" or vim.fn.executable("git") ~= 1 then
        git_cache[buf] = nil
        return
    end
    local dir, name = vim.fs.dirname(file), vim.fs.basename(file)
    local prefix = { "git", "--literal-pathspecs", "-C", dir }
    local function run(args, callback)
        vim.system(vim.list_extend(vim.deepcopy(prefix), args), { text = true }, function(result)
            vim.schedule(function()
                if not vim.api.nvim_buf_is_valid(buf) or git_generation[buf] ~= generation then return end
                callback(result)
                vim.cmd("redrawstatus")
            end)
        end)
    end
    run({ "status", "--porcelain=v2", "--branch", "--", name }, function(result)
        if result.code ~= 0 then git_cache[buf] = nil; return end
        local output = result.stdout or ""
        local head = output:match("# branch.head ([^\r\n]+)")
        if not head then git_cache[buf] = nil; return end
        if head == "(detached)" then
            local oid = output:match("# branch.oid (%x+)")
            head = oid and oid:sub(1, 7) or "HEAD"
        end
        local dirty = false
        for line in output:gmatch("[^\r\n]+") do
            if line:sub(1, 1) ~= "#" then dirty = true; break end
        end
        git_cache[buf] = { branch = head, dirty = dirty }
        run({ "diff", "--numstat", "HEAD", "--", name }, function(diff)
            local state = git_cache[buf]
            if not state or diff.code ~= 0 then return end
            local added, removed = 0, 0
            for a, d in (diff.stdout or ""):gmatch("(%d+)\t(%d+)\t[^\r\n]+") do
                added, removed = added + tonumber(a), removed + tonumber(d)
            end
            state.added, state.removed = added, removed
        end)
    end)
end

local git_group = vim.api.nvim_create_augroup("dotfiles-statusline-git", { clear = true })
vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "FocusGained" }, {
    group = git_group,
    callback = function(ev) refresh_git(ev.buf) end,
})
vim.api.nvim_create_autocmd("BufWipeout", {
    group = git_group,
    callback = function(ev)
        git_cache[ev.buf], git_generation[ev.buf] = nil, nil
    end,
})
vim.schedule(function() refresh_git(vim.api.nvim_get_current_buf()) end)

local function git_status(buf)
    local state = git_cache[buf]
    if not state then return "" end
    local branch = state.branch:gsub("%%", "%%%%")
    local text = " " .. branch .. (state.dirty and "*" or "") .. " "
    if (state.added or 0) > 0 then text = text .. "%#DotStatusGitAdd# +" .. state.added end
    if (state.removed or 0) > 0 then text = text .. "%#DotStatusGitDelete# -" .. state.removed end
    return text
end

function M.render()
    local mode = modes[vim.api.nvim_get_mode().mode:sub(1, 1)] or modes.n
    local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_win_get_buf(win)
    local counts = vim.diagnostic.count(buf)
    local diagnostics = {}
    for _, item in ipairs({ {1, "E"}, {2, "W"}, {3, "I"}, {4, "H"} }) do
        if (counts[item[1]] or 0) > 0 then
            diagnostics[#diagnostics + 1] = item[2] .. ":" .. counts[item[1]]
        end
    end
    return "%#DotStatus" .. mode[2] .. "# " .. mode[1] .. " "
        .. "%#DotStatusBody#" .. git_status(buf)
        .. "%#DotStatusBody# %f %m%r "
        .. "%#DotStatusMuted# " .. table.concat(diagnostics, " ")
        .. "%= %y  %p%% "
        .. "%#DotStatusPositionLabel# Ln %#DotStatusPositionValue#%l"
        .. "%#DotStatusPositionLabel#  Col %#DotStatusPositionValue#%c "
end
highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("dotfiles-statusline", { clear = true }),
    callback = highlights,
})
vim.opt.laststatus = 3
vim.opt.statusline = "%!v:lua.require'config.statusline'.render()"
return M
