-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Back to the dashboard: Space D, or :Dashboard
-- Like starting nvim fresh: closes the explorer and any splits, closes the open files (asks first about
-- unsaved changes; cancelling stops it), then shows the dashboard full-window. Plain Snacks.dashboard()
-- would only open it as a float on top of whatever is open.
local function dashboard()
  for _, picker in ipairs(Snacks.picker.get()) do picker:close() end   -- explorer sidebar, open pickers
  Snacks.bufdelete.all()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[b].buflisted and vim.bo[b].modified then return end      -- you chose Cancel on unsaved changes
  end
  pcall(vim.cmd, "silent! only")
  Snacks.dashboard.open({ win = vim.api.nvim_get_current_win(), buf = vim.api.nvim_get_current_buf() })
end
vim.keymap.set("n", "<leader>D", dashboard, { desc = "Dashboard" })
vim.api.nvim_create_user_command("Dashboard", dashboard, { desc = "Back to the dashboard" })
