-- A cut-down hyprland.lua for tests/guide.test.mjs.
local function bind(keys, action, flags) hl.bind(keys, action, flags) end
local exec = hl.dsp.exec_cmd
local locked = { locked = true }
bind("SUPER + O", exec("obsidian"))

-- Keybinds intro: a plain comment, not a header

-- ## Apps
if not pcall(dofile, home .. "/.config/hypr/spotlight-binds.lua") then
    bind("SUPER + SUPER_L", exec(scripts .. "spotlight.sh"), { release = true })   -- tap Super: Spotlight
    bind("SUPER + Space",   exec(scripts .. "spotlight.sh"))
end
bind("SUPER + T", exec(terminal))
bind("CTRL + SHIFT + Escape", exec("kitty --class sysmon -e btop"))
bind("SUPER + L", exec(scripts .. "lock.sh"))   -- lock the screen
bind("SUPER + V", exec("pkill fuzzel || cliphist list | fuzzel --dmenu --prompt '--' | wl-copy"))
bind("SUPER + X", exec("echo '-- not a comment'"))   -- echo test
-- bind("SUPER + Z", exec("commented out"))

-- ## Windows
bind("SUPER + P", hl.dsp.window.pin())
bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + J", hl.dsp.layout("togglesplit"))
bind("SUPER + B", function() toggle_lg_bottom() end)
bind("SUPER + TAB", hl.dsp.global("quickshell:overview"))
bind("SUPER + K", toggle_link)
bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
for _, d in ipairs({ "left", "right", "up", "down" }) do
    bind("SUPER + " .. d, hl.dsp.focus({ direction = d }))
end
bind(key_var, exec("skipped"))

-- ## Workspaces
for i = 1, 10 do
    local k = i % 10
    if i <= LINK then
        bind("SUPER + " .. k,         function() hl.dispatch(hl.dsp.focus({ workspace = pair_ws(i) })) end)   -- go to workspace
    else
        bind("SUPER + " .. k,         hl.dsp.focus({ workspace = i }))   -- go to workspace
    end
end
bind("SUPER + Page_Down", hl.dsp.focus({ workspace = "m+1" }))   -- next workspace
bind("SUPER + mouse_down", function() step_workspace(1) end)   -- next workspace

-- ## Media
bind("XF86AudioRaiseVolume", exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
bind("XF86AudioMute",  exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), locked)
bind("CTRL + SUPER + Minus",  exec("playerctl previous"), locked)
hl.bind("SUPER + SHIFT + M", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))   -- mute
