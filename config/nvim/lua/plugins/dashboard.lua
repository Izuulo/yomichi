-- Dashboard header = the fastfetch art itself: ~/.config/fastfetch/art/logo.png (Kaguya dot art made
-- transparent by tint.sh), drawn with kitty's image protocol via snacks.image. The header is a block
-- of blank marker lines; after every dashboard render the image is laid over them.
local LOGO = vim.fn.expand("~/.config/fastfetch/art/logo.png")
local W, H = 34, 20          -- size in cells (logo.png is 711x628 Kaguya dot art; kitty cells are ~1:2.5)
local MARK = "\u{2800}"      -- blank braille cell: invisible, but lets us find the header in the buffer

local header = table.concat(vim.fn["repeat"]({ string.rep(MARK, W) }, H), "\n")

local placement
local function place()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= "snacks_dashboard" then return end
  if placement then pcall(function() placement:close() end); placement = nil end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, l in ipairs(lines) do
    local s = l:find(MARK, 1, true)
    if s then
      local e = s - 1 + #MARK * W
      placement = Snacks.image.placement.new(buf, LOGO, {
        pos = { i, s - 1 },
        range = { i, s - 1, i + H - 1, e },
        inline = true,
        conceal = true,
        width = W, min_width = W, max_width = W,
        height = H, min_height = H, max_height = H,
      })
      return
    end
  end
end

vim.api.nvim_create_autocmd("User", {
  pattern = "SnacksDashboardUpdatePost",
  callback = function() vim.schedule(place) end,
})

return {
  "folke/snacks.nvim",
  opts = {
    dashboard = {
      preset = { header = header },
    },
  },
}
