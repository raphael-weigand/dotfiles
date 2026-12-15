-- Load editor options
require("vim-options")
-- Load custom commands and keymaps
require("cmd")
-- Setup plugin manager
if vim.fn.has("nvim-0.13") == 1 and vim.env.NVIM_USE_LAZY ~= "1" then
    require("config.pack")
else
    require("config.lazy")
end

-- Restore and save native project sessions after plugin setup.
require("config.sessions")

vim.api.nvim_create_autocmd({ "UIEnter", "ColorScheme" }, {
  callback = function()
    local normal = vim.api.nvim_get_hl(0, { name = "Normal" })
    if not normal.bg then return end
    io.write(string.format("\027]11;#%06x\027\\", normal.bg))
  end,
})

vim.api.nvim_create_autocmd("UILeave", {
  callback = function() io.write("\027]111\027\\") end,
})
