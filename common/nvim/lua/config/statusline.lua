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
    vim.api.nvim_set_hl(0, "DotStatusMuted", { fg = "#95a99f", bg = "#181818" })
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
    local clients = vim.lsp.get_clients({ bufnr = buf })
    local lsp = #clients > 0 and "LSP: ON" or "LSP: OFF"
    return "%#DotStatus" .. mode[2] .. "# " .. mode[1] .. " "
        .. "%#DotStatusBody# %f %m%r "
        .. "%#DotStatusMuted# " .. table.concat(diagnostics, " ")
        .. "%=" .. lsp .. "  %y  %p%% "
        .. "%#DotStatusBody# %l:%c "
end
highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("dotfiles-statusline", { clear = true }),
    callback = highlights,
})
vim.opt.laststatus = 3
vim.opt.statusline = "%!v:lua.require'config.statusline'.render()"
return M
