-- Dashboard header = the fastfetch logo text, read from ~/.config/fastfetch/art/logo.txt (braille art).
-- Its colour is SnacksDashboardHeader = the theme accent (plugins/colorscheme.lua: the wallpaper colour,
-- or red in mono), the same rule ~/.config/fastfetch/art/tint.sh uses for fastfetch.
local LOGO = vim.fn.expand("~/.config/fastfetch/art/logo.txt")

local function header()
  local ok, lines = pcall(vim.fn.readfile, LOGO)
  if not ok or #lines == 0 then return "" end
  while #lines > 0 and vim.trim(lines[#lines]) == "" do table.remove(lines) end
  return table.concat(lines, "\n")
end

return {
  "folke/snacks.nvim",
  opts = {
    dashboard = {
      preset = { header = header() },
    },
  },
}
