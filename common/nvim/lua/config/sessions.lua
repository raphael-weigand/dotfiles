-- Project sessions using native :mksession. No plugin or project-local code.
local M = {}
local directory = vim.fn.stdpath("state") .. "/project-sessions"
local cwd = vim.uv.cwd()
local function canonical(path)
    return vim.uv.fs_realpath(path) or vim.fs.normalize(path)
end
local function project(path)
    local marker = vim.fs.find(".git", { path = path, upward = true })[1]
    return marker and canonical(vim.fs.dirname(marker)) or nil
end
local root = project(cwd)
local managed = false
local function session_path()
    return root and (directory .. "/" .. vim.fn.sha256(root) .. ".vim") or nil
end
local function regular_buffers()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
            return true
        end
    end
    return false
end

function M.save()
    local path = session_path()
    if not path or not regular_buffers() then return false end
    vim.fn.mkdir(directory, "p", 448)
    local temporary = path .. "." .. vim.fn.getpid() .. ".tmp"
    local ok, err = pcall(vim.cmd, "mksession! " .. vim.fn.fnameescape(temporary))
    if ok then
        local renamed, rename_error = vim.uv.fs_rename(temporary, path)
        if renamed then
            vim.v.this_session = path
            return true
        end
        err = rename_error
    end
    vim.uv.fs_unlink(temporary)
    vim.notify("Session save failed: " .. tostring(err), vim.log.levels.WARN)
    return false
end

function M.restore()
    local path = session_path()
    if not path or vim.fn.filereadable(path) ~= 1 then return false end
    if regular_buffers() then
        vim.notify("Restore sessions from an empty editor", vim.log.levels.WARN)
        return false
    end
    local ok, err = pcall(vim.cmd, "source " .. vim.fn.fnameescape(path))
    if not ok then
        vim.notify("Session restore failed: " .. tostring(err), vim.log.levels.WARN)
        return false
    end
    managed = true
    return true
end

-- Keep layout, buffers, folds and working directories, but not mappings,
-- global options or terminal jobs. Cursor positions also use native ShaDa.
vim.opt.sessionoptions = { "buffers", "curdir", "folds", "help", "tabpages", "winsize", "winpos" }

local group = vim.api.nvim_create_augroup("dotfiles-project-sessions", { clear = true })
vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    once = true,
    callback = function()
        if vim.env.NVIM_NO_SESSION == "1" or #vim.api.nvim_list_uis() == 0 then return end
        if not root or vim.fn.argc() ~= 0 or vim.v.this_session ~= "" or regular_buffers() then return end
        local args = vim.v.argv
        for _, arg in ipairs(args) do
            if arg == "-S" or arg == "-t" or arg == "-q" or arg == "-" or arg:match("^%-S") then return end
        end
        if vim.fn.filereadable(session_path()) == 1 then
            M.restore()
        else
            managed = true
        end
    end,
})
vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
        if managed and vim.env.NVIM_NO_SESSION ~= "1" then M.save() end
    end,
})

vim.api.nvim_create_user_command("SessionSave", function()
    root = root or project(vim.fn.getcwd()) or canonical(vim.fn.getcwd())
    if M.save() then
        managed = true
        vim.notify("Session saved: " .. root)
    end
end, {})
vim.api.nvim_create_user_command("SessionLoad", function()
    root = root or project(vim.fn.getcwd()) or canonical(vim.fn.getcwd())
    if not M.restore() then vim.notify("Session not restored", vim.log.levels.WARN) end
end, {})
vim.api.nvim_create_user_command("SessionStop", function()
    managed = false
    vim.notify("Automatic session saving disabled for this instance")
end, {})
return M
