-- Dashboard header = the fastfetch logo image ~/.config/fastfetch/art/logo.png (the selected library/<name>.txt braille dots drawn
-- in the theme accent by tint.sh), shown with kitty's image protocol via snacks.image so it can be smaller than
-- text. The header is a block of blank marker lines; after every dashboard render the image is laid over them.
local LOGO = vim.fn.expand("~/.config/fastfetch/art/logo.png")
local H = 22                 -- height in cells; width W is derived so the box matches the image's aspect
local IMG_W, IMG_H = 768, 924 -- logo.png pixels (fallback; read from the file in calc_width, it changes with the art)

-- PNG width/height from its IHDR chunk (bytes 17-24, big-endian).
local function png_size(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local b = f:read(24)
  f:close()
  if not b or #b < 24 or b:sub(2, 4) ~= "PNG" then return nil end
  local function u32(i) local a, c, d, e = b:byte(i, i + 3); return ((a * 256 + c) * 256 + d) * 256 + e end
  return u32(17), u32(21)
end
local W = 37                  -- fallback; recomputed from the real cell size in opts()
local MARK = "\u{2800}"      -- blank braille cell: invisible, but lets us find the header in the buffer

-- A box wider than the image leaves the image left-aligned inside it (off-centre), so W must fit exactly.
local function calc_width()
  local ok, sz = pcall(function() return Snacks.image.terminal.size() end)
  if ok and sz and sz.cell_width and sz.cell_width > 0 then
    local w, h = png_size(LOGO)
    if w and h and h > 0 then IMG_W, IMG_H = w, h end
    return math.floor(H * sz.cell_height / sz.cell_width * IMG_W / IMG_H + 0.5)
  end
  return W
end

-- snacks caches each image's size (<hash>-logo.png.info) and never re-checks it, so after tint.sh rewrites
-- logo.png at a new size snacks keeps fitting the OLD aspect into the box (squeezed, off-centre). Drop the
-- cached info whenever logo.png is newer than it.
local function drop_stale_info()
  local stat = vim.uv.fs_stat(LOGO)
  if not stat then return end
  local dir = vim.fn.stdpath("cache") .. "/snacks/image"
  for _, f in ipairs(vim.fn.glob(dir .. "/*-logo.png.info", false, true)) do
    local s = vim.uv.fs_stat(f)
    if s and s.mtime.sec < stat.mtime.sec then os.remove(f) end
  end
end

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
      drop_stale_info()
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
  opts = function(_, opts)
    W = calc_width()
    opts.dashboard = opts.dashboard or {}
    opts.dashboard.preset = opts.dashboard.preset or {}
    opts.dashboard.preset.header = table.concat(vim.fn["repeat"]({ string.rep(MARK, W) }, H), "\n")
  end,
}
