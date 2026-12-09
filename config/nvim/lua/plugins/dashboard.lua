-- Dashboard header = the fastfetch logo, drawn the way fastfetch draws it (the fish function's __fastfetch_run in
-- ~/.config/fish/functions/fastfetch.fish):
--   * the art in use is ~/.config/fastfetch/art/library/<name>.txt (<name> from ~/.cache/fastfetch-art, default yoru)
--   * braille art is shown as text from tint.sh's copy ~/.cache/fastfetch-shown/<name>.txt (padded, inverted if
--     set), in the theme accent (SnacksDashboardHeader, plugins/colorscheme.lua): the font draws sharp dots
--   * plain-text art is shown as is, in the same accent
--   * art with a library/<name>.size file ("49x22", width x height in cells) is shown as tint.sh's image logo.png
--     in a box of that size instead (kitty image protocol via snacks.image), like fastfetch's config.jsonc logo
local ART = vim.fn.expand("~/.config/fastfetch/art")
local LOGO = ART .. "/logo.png"
local MARK = "\u{2800}" -- blank braille cell: invisible, but lets us find the image header in the buffer

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- The art in use, as fastfetch picks it: { text = "<lines>" } or { image = true, w = W, h = H }.
local function current_art()
  local name = vim.trim(read(vim.fn.expand("~/.cache/fastfetch-art")) or "")
  if name == "" or vim.fn.filereadable(ART .. "/library/" .. name .. ".txt") == 0 then name = "yoru" end
  local src = ART .. "/library/" .. name .. ".txt"
  local size = read(ART .. "/library/" .. name .. ".size")
  local w, h = (size or ""):match("^%s*(%d+)%s*x%s*(%d+)")
  if w and vim.fn.filereadable(LOGO) == 1 then return { image = true, w = tonumber(w), h = tonumber(h) } end
  local text = read(src) or ""
  if vim.fn.match(text, "[\\u2801-\\u28ff]") >= 0 then -- braille: show tint.sh's copy
    text = read(vim.fn.expand("~/.cache/fastfetch-shown/" .. name .. ".txt")) or text
  end
  local lines = vim.split((text:gsub("\n+$", "")), "\n", { plain = true })
  -- pad to one width so centring each line keeps the art's columns lined up
  local width = 0
  for _, l in ipairs(lines) do width = math.max(width, vim.fn.strdisplaywidth(l)) end
  for i, l in ipairs(lines) do lines[i] = l .. string.rep(" ", width - vim.fn.strdisplaywidth(l)) end
  return { text = table.concat(lines, "\n"), width = width }
end

local art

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

-- Image art only: after every dashboard render, lay logo.png over the block of blank marker lines.
local placement
local function place()
  if not (art and art.image) then return end
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= "snacks_dashboard" then return end
  if placement then pcall(function() placement:close() end); placement = nil end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, l in ipairs(lines) do
    local s = l:find(MARK, 1, true)
    if s then
      drop_stale_info()
      placement = Snacks.image.placement.new(buf, LOGO, {
        pos = { i, s - 1 },
        range = { i, s - 1, i + art.h - 1, s - 1 + #MARK * art.w },
        inline = true,
        conceal = true,
        width = art.w, min_width = art.w, max_width = art.w,
        height = art.h, min_height = art.h, max_height = art.h,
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
    art = current_art()
    opts.dashboard = opts.dashboard or {}
    opts.dashboard.preset = opts.dashboard.preset or {}
    if art.image then
      opts.dashboard.preset.header = table.concat(vim.fn["repeat"]({ string.rep(MARK, art.w) }, art.h), "\n")
    else
      opts.dashboard.preset.header = art.text
      -- the dashboard column is 60 wide by default; wider art would be cut off
      opts.dashboard.width = math.max(opts.dashboard.width or 60, art.width)
    end
  end,
}
