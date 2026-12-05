#!/bin/sh
# matugen post_hook for the Brave theme: Brave caches a compiled copy of an unpacked theme
# ("Cached Theme.pak" next to manifest.json). Deleting it makes Brave rebuild the theme from the
# new manifest.json on its next start (or straight away via the reload arrow in brave://extensions).
rm -f "$HOME/.config/brave-theme/Cached Theme.pak"
