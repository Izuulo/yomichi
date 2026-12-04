-- Match kitty: Catppuccin Mocha (= kitty's fixed ANSI colours) with the background, text and accent
-- swapped for the matugen wallpaper palette in lua/matugen_colors.lua. Transparent so kitty's own
-- background (and its 0.92 opacity) shows through, exactly like the shell.
-- Old theme (0x96f, to match cmux): re-add the "0x96f-org/0x96f.nvim" spec (lazy = false,
-- priority = 1000, config = require("0x96f").setup()) and set colorscheme = "0x96f" to go back.
local function palette()
  package.loaded["matugen_colors"] = nil
  local ok, c = pcall(require, "matugen_colors")
  c = ok and c or {}
  -- backgrounds/greys follow the wallpaper; accents stay Catppuccin Mocha's own (blue, mauve, peach, teal, ...)
  for _, k in ipairs({ "blue", "lavender", "rosewater", "sapphire" }) do c[k] = nil end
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
        SnacksDashboardHeader = { fg = c.blue },
        SnacksDashboardIcon = { fg = c.blue },
        SnacksDashboardKey = { fg = c.subtext0 },
        SnacksDashboardDesc = { fg = c.text },
        SnacksDashboardFooter = { fg = c.overlay1, italic = true },
        SnacksDashboardSpecial = { fg = c.blue },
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
