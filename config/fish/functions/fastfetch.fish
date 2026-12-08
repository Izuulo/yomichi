# fastfetch inv | reg | flip -> redraw the braille art in use inverted / as drawn / the other one, then show
#                               fastfetch. Saved per art, so switching art keeps each one's look (default: as drawn).
# fastfetch art               -> list the art in ~/.config/fastfetch/art/library (* = in use)
# fastfetch art <name>|next   -> switch to library/<name>.txt (or the next one), then show fastfetch
# fastfetch art pick          -> choose with fzf (preview shows the file)
# Braille art is drawn into logo.png by ~/.config/fastfetch/art/tint.sh (theme accent, kitty image); any other
# .txt is shown as plain text art (fastfetch --logo-type file). Drop a .txt into the library to add one.
# State: ~/.cache/fastfetch-art (name) and ~/.cache/fastfetch-invert.d/<name> (1/0). Anything else goes to
# real fastfetch.
function fastfetch --wraps fastfetch --description 'fastfetch, plus inv/reg/flip and art to switch the logo art'
    set -l artstate ~/.cache/fastfetch-art
    set -l lib ~/.config/fastfetch/art/library
    set -l names (path basename -E $lib/*.txt)
    set -l cur (cat $artstate 2>/dev/null; or echo yoru)
    contains -- $cur $names; or set cur yoru
    set -l state ~/.cache/fastfetch-invert.d/$cur
    switch "$argv[1]"
        case inv invert
            mkdir -p (path dirname $state); and echo 1 >$state
        case reg normal
            mkdir -p (path dirname $state); and echo 0 >$state
        case flip toggle cycle
            set -l inv (cat $state 2>/dev/null; or echo 0)
            mkdir -p (path dirname $state)
            test "$inv" = 1; and echo 0 >$state; or echo 1 >$state
        case art
            set -l pick $argv[2]
            switch "$pick"
                case '' list ls
                    for n in $names
                        set -l kind text
                        string match -qr '[\x{2801}-\x{28FF}]' -- (cat $lib/$n.txt); and set kind braille
                        if test "$n" = "$cur"
                            printf '* %s  (%s)\n' $n $kind
                        else
                            printf '  %s  (%s)\n' $n $kind
                        end
                    end
                    return
                case next
                    set -l i (contains -i -- $cur $names; or echo 0)
                    set pick $names[(math "$i % "(count $names)" + 1")]
                case pick
                    set pick (printf '%s\n' $names | command fzf --prompt 'fastfetch art> ' --query "$argv[3]" \
                        --preview "cat $lib/{}.txt" --preview-window 'right,70%')
                    test -n "$pick"; or return 1
            end
            if not contains -- $pick $names
                echo "fastfetch art: no $lib/$pick.txt (have: $names)" >&2
                return 1
            end
            echo $pick >$artstate
            set cur $pick
            set argv $argv[2] # so $argv[3..] below is empty: `art <name>` takes no fastfetch flags
        case '*'
            __fastfetch_run $lib/$cur.txt $argv
            return
    end
    ~/.config/fastfetch/art/tint.sh >/dev/null
    __fastfetch_run $lib/$cur.txt $argv[2..]
end

# Real fastfetch; plain-text (non-braille) art is passed as --logo unless the caller set their own logo.
# It gets the theme accent (white in mono mode, like tint.sh) and its own size, not the image's 49x22 box.
function __fastfetch_run --argument-names art
    set -l rest $argv[2..]
    set -l lines (cat $art 2>/dev/null)
    if test -f $art; and not string match -qr '[\x{2801}-\x{28FF}]' -- $lines
        and not string match -qr -- '^(-l|--logo)' $rest
        set -l hex (string match -rg '"keys": "(#[0-9a-fA-F]{6})"' <~/.config/fastfetch/config.jsonc)
        test "$(cat ~/.cache/hypr-theme-mode 2>/dev/null)" = mono; or not set -q hex[1]; and set hex '#ffffff'
        command fastfetch --logo $art --logo-type file --logo-color-1 $hex[1] \
            --logo-width (math max 1, (string length --visible -- $lines | string join ,)) \
            --logo-height (count $lines) $rest
    else
        command fastfetch $rest
    end
end
