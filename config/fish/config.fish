source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end


# Added by Antigravity CLI installer
set -gx PATH "~/.local/bin" $PATH

# zoxide (smarter cd): z <dir>, zi for interactive
if command -q zoxide
    zoxide init fish | source
end

# starship prompt — kitty only, so Plasma's Ghostty keeps the stock CachyOS prompt
if test "$TERM" = xterm-kitty; and command -q starship
    starship init fish | source
end

# greeting: fastfetch with the art in ~/.config/fastfetch/art/logo.png (tinted to the wallpaper by tint.sh);
# falls back to a random picture from ~/Pictures/fastfetch-art, then to plain fastfetch
function fish_greeting
    if contains -- "$TERM" xterm-kitty xterm-ghostty
        set -l logo ~/.config/fastfetch/art/logo.png
        if not test -f $logo
            set -l imgs ~/Pictures/fastfetch-art/*.png ~/Pictures/fastfetch-art/*.jpg ~/Pictures/fastfetch-art/*.webp
            test (count $imgs) -gt 0; and set logo (random choice $imgs)
        end
        if test -f "$logo"
            fastfetch --logo $logo --logo-type kitty --logo-width 26 --logo-height 18
            return
        end
    end
    fastfetch
end

# ff -> fastfetch (abbreviation: expands when you press space/enter)
abbr -a ff fastfetch
