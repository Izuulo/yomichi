# Tab completion for the fastfetch wrapper's extras (functions/fastfetch.fish). It lives here, not in
# completions/fastfetch.fish, so it adds to fastfetch's own completions instead of hiding them.
status is-interactive; or return
complete -c fastfetch -n __fish_use_subcommand -a 'inv reg flip' -d 'logo art: inverted / normal / toggle'
complete -c fastfetch -n __fish_use_subcommand -a art -d 'list or switch the logo art'
complete -c fastfetch -n '__fish_seen_subcommand_from art' -f \
    -a '(path basename -E ~/.config/fastfetch/art/library/*.txt) next pick'
