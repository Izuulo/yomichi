-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Back to the dashboard: Space D, or :Dashboard
-- Snacks.dashboard() on its own opens a floating window over the file when a file is open. Giving it the
-- current window and a fresh scratch buffer makes it take over the window like the startup dashboard
-- (your files stay open as buffers).
local function dashboard()
  Snacks.dashboard.open({ win = vim.api.nvim_get_current_win(), buf = vim.api.nvim_create_buf(false, true) })
end
vim.keymap.set("n", "<leader>D", dashboard, { desc = "Dashboard" })
vim.api.nvim_create_user_command("Dashboard", dashboard, { desc = "Open the dashboard" })
