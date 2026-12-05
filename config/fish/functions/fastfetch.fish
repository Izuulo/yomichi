# fastfetch inv | reg | flip -> redraw the braille logo inverted / normal / the other one, then show fastfetch.
# State: ~/.cache/fastfetch-invert (read by ~/.config/fastfetch/art/tint.sh). Anything else goes to real fastfetch.
function fastfetch --wraps fastfetch --description 'fastfetch, plus inv/reg/flip to switch the logo art'
    set -l state ~/.cache/fastfetch-invert
    switch "$argv[1]"
        case inv invert
            echo 1 >$state
        case reg normal
            echo 0 >$state
        case flip toggle cycle
            set -l cur (cat $state 2>/dev/null; or echo 1)
            test "$cur" = 1; and echo 0 >$state; or echo 1 >$state
        case '*'
            command fastfetch $argv
            return
    end
    ~/.config/fastfetch/art/tint.sh >/dev/null
    command fastfetch $argv[2..]
end
