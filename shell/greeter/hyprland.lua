-- Minimal Hyprland that only hosts the Quickshell login screen (greetd greeter, runs as `greeter`).
-- Installed to /etc/greetd/qs-greeter/hyprland.lua by install.sh. Same monitor layout as the real session.
hl.monitor({ output = "DP-3", mode = "2560x1440@359.98", position = "0x984", scale = 1 })
hl.monitor({ output = "DP-1", mode = "2560x1440@240.08", position = "2560x0", scale = 1, transform = 3 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.config({
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
    animations = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
})

hl.on("hyprland.start", function()
    -- qs exits 0 after handing the session to greetd; then leave so greetd can start it
    hl.exec_cmd("qs -p /var/lib/qs-greeter/shell.qml && touch \"$XDG_RUNTIME_DIR/qs-greeter.ok\"; hyprctl dispatch 'hl.dsp.exit()'")
end)
