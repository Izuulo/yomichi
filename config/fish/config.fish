source /usr/share/cachyos-fish-config/cachyos-config.fish

# ls: clean icon grid (no permissions/owner/size/date columns, screenshot-friendly).
# ll: the full detailed listing CachyOS's ls used to give.
alias ls='eza -a --color=always --group-directories-first --icons=always'
alias ll='eza -al --color=always --group-directories-first --icons=always'

# cat -> bat: syntax colours, no pager, no line numbers/borders (plain when piped).
# The "ansi" theme uses the terminal's own (matugen) colours, so it follows the wallpaper.
set -gx BAT_THEME ansi
alias cat='bat --paging=never --style=plain'

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end


# Added by Antigravity CLI installer
set -gx PATH "$HOME/.local/bin" $PATH

# zoxide (smarter cd): z <dir>, zi for interactive
if command -q zoxide
    zoxide init fish | source
end

# starship prompt — kitty only, so Plasma's Ghostty keeps the stock CachyOS prompt
if test "$TERM" = xterm-kitty; and command -q starship
    starship init fish | source
end

# greeting: plain fastfetch, so it matches `ff` (logo + size come from ~/.config/fastfetch/config.jsonc,
# art made by ~/.config/fastfetch/art/tint.sh). If that art is missing, a random picture from
# ~/Pictures/fastfetch-art instead.
function fish_greeting
    if contains -- "$TERM" xterm-kitty xterm-ghostty; and not test -f ~/.config/fastfetch/art/logo.png
        set -l imgs ~/Pictures/fastfetch-art/*.png ~/Pictures/fastfetch-art/*.jpg ~/Pictures/fastfetch-art/*.webp
        if test (count $imgs) -gt 0
            fastfetch --logo (random choice $imgs) --logo-type kitty --logo-width 26 --logo-height 18
            return
        end
    end
    fastfetch
end

# ff -> fastfetch (abbreviation: expands when you press space/enter)
abbr -a ff fastfetch
