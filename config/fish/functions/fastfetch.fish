# fastfetch inv | reg | flip -> redraw the braille art in use inverted / as drawn / the other one, then show
#                               fastfetch. Saved per art, so switching art keeps each one's look (default: as drawn).
# fastfetch art               -> show the art folder's full path, then list its art (* = in use)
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
                    # Full path first (resolved, so it names the real folder, not the ~/.config symlink)
                    printf 'art folder: %s\n' (path resolve $lib)
                    echo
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

# Real fastfetch with the art as text, in the theme accent (white in mono mode, like tint.sh) and at its own size
# (one cell per character), so braille is drawn by the font: sharp dots, the same as in an editor. Braille art is
# shown from tint.sh's copy (~/.cache/fastfetch-shown/<name>.txt, inverted if set).
# Braille art in kitty/ghostty is shown as tint.sh's image logo.png, sized like the nvim dashboard header (22 rows,
# width from the image aspect). Elsewhere it falls back to text. Nothing is added when the caller
# set their own --logo.
function __fastfetch_run --argument-names art
    set -l rest $argv[2..]
    if not test -f $art; or string match -qr -- '^(-l|--logo)' $rest
        command fastfetch $rest
        return
    end
    set -l png ~/.config/fastfetch/art/logo.png
    set -l braille (string match -qr '[\x{2801}-\x{28FF}]' -- (cat $art); and echo 1)
    # Braille art in an image terminal: show tint.sh's logo.png exactly like the nvim dashboard header
    # (config/nvim/lua/plugins/dashboard.lua): 22 rows tall, width derived from the PNG's aspect and this
    # terminal's cell size so the box fits the image exactly (no stretch, no off-centre gap).
    if test -n "$braille"; and test -f $png; and contains -- "$TERM" xterm-kitty xterm-ghostty
        set -l h 22
        set -l w (~/.config/fastfetch/art/logo-width.py $png $h 2>/dev/null)
        if test -n "$w"
            command fastfetch --logo $png --logo-type kitty --logo-width $w --logo-height $h $rest
            return
        end
    end
    set -l text $art
    if test -n "$braille"
        set text ~/.cache/fastfetch-shown/(path basename -E $art).txt
        test -f $text; or ~/.config/fastfetch/art/tint.sh >/dev/null
        test -f $text; or set text $art
    end
    set -l lines (cat $text)
    set -l hex (string match -rg '"keys": "(#[0-9a-fA-F]{6})"' <~/.config/fastfetch/config.jsonc)
    test "$(cat ~/.cache/hypr-theme-mode 2>/dev/null)" = mono; or not set -q hex[1]; and set hex '#ffffff'
    command fastfetch --logo $text --logo-type file --logo-color-1 $hex[1] \
        --logo-width (math max 1, (string length --visible -- $lines | string join ,)) \
        --logo-height (count $lines) $rest
end
