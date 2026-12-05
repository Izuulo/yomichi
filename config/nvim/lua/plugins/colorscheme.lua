-- Match kitty: Catppuccin Mocha (= kitty's fixed ANSI colours) with the background, text and accent
-- swapped for the matugen wallpaper palette in lua/matugen_colors.lua. Transparent so kitty's own
-- background (and its 0.92 opacity) shows through, exactly like the shell.
-- Old theme (0x96f, to match cmux): re-add the "0x96f-org/0x96f.nvim" spec (lazy = false,
-- priority = 1000, config = require("0x96f").setup()) and set colorscheme = "0x96f" to go back.
-- Dashboard accent = the fastfetch art's accent (~/.config/fastfetch/art/tint.sh uses the same rule):
-- the wallpaper's primary colour, or white when theme-mode is mono / the primary is grey.
local WHITE = "#ffffff"
local accent = WHITE
local function pick_accent(primary)
  local f = io.open(vim.fn.expand("~/.cache/hypr-theme-mode"))
  local mode = f and vim.trim(f:read("*a")) or ""
  if f then f:close() end
  if mode == "mono" or type(primary) ~= "string" then return WHITE end
  local r, g, b = tonumber(primary:sub(2, 3), 16) / 255, tonumber(primary:sub(4, 5), 16) / 255, tonumber(primary:sub(6, 7), 16) / 255
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local l, d = (mx + mn) / 2, mx - mn
  local sat = d == 0 and 0 or d / (1 - math.abs(2 * l - 1))
  return sat < 0.08 and WHITE or primary
end

local function palette()
  package.loaded["matugen_colors"] = nil
  local ok, c = pcall(require, "matugen_colors")
  c = ok and c or {}
  accent = pick_accent(c.blue)
  -- backgrounds/greys follow the wallpaper; Catppuccin's UI accents (blue = statusline, borders, functions,
  -- lavender = line number, rosewater = cursor, sapphire) take the theme accent, same as the dashboard icons.
  -- Syntax colours (mauve, peach, green, teal, ...) stay Catppuccin Mocha's own.
  for _, k in ipairs({ "blue", "lavender", "rosewater", "sapphire" }) do c[k] = accent end
  c.on_primary = nil
  return c
end

local function opts()
  return {
    flavour = "mocha",
    transparent_background = true,
    float = { transparent = false, solid = false },
    color_overrides = { mocha = palette() },
    custom_highlights = function(c)
      return {
        SnacksDashboardHeader = { fg = accent },
        SnacksDashboardIcon = { fg = accent },
        SnacksDashboardKey = { fg = c.subtext0 },
        SnacksDashboardDesc = { fg = c.text },
        SnacksDashboardFooter = { fg = c.overlay1, italic = true },
        SnacksDashboardSpecial = { fg = accent },
        CursorLine = { bg = c.surface0 },
        Visual = { bg = c.surface1 },
        NormalFloat = { bg = c.mantle },
        FloatBorder = { fg = c.blue, bg = c.mantle },
      }
    end,
  }
end

-- called by ~/.config/nvim/matugen-reload.sh when the wallpaper (and so the palette) changes
function _G.MatugenReload()
  require("catppuccin").setup(opts())
  vim.cmd.colorscheme("catppuccin")
  return true
end

return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = opts,
    -- LazyVim can apply the colorscheme before this setup runs; re-apply so the overrides always win
    config = function(_, o)
      require("catppuccin").setup(o)
      vim.cmd.colorscheme("catppuccin")
    end,
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "catppuccin" } },
}
