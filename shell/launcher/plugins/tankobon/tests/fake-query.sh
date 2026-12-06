#!/bin/sh
# A stand-in for tankobon-query that answers from the fixtures (live checks: TANKOBON_QUERY=<this> scripts/start.sh).
d=$(dirname "$0")/fixtures
case "$1" in
search) cat "$d/search.json" ;;
continue) cat "$d/continue.json" ;;
mal) cat "$d/mal.json" ;;
detail) cat "$d/detail-anime.json" ;;
contents) if [ "$2" = anime ]; then cat "$d/contents-anime.json"; else cat "$d/contents-manga-long.json"; fi ;;
folders) cat "$d/folders-$2.json" ;;
library) cat "$d/library-$2.json" ;;
calendar) cat "$d/calendar.json" ;;
*) printf '{"v":1,"error":{"kind":"usage","message":"bad arguments"}}'; exit 2 ;;
esac
