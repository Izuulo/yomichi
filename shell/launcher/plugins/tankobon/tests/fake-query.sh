#!/bin/sh
# A stand-in for tankobon-query that answers from the fixtures (live checks: TANKOBON_QUERY=<this> scripts/start.sh).
d=$(dirname "$0")/fixtures
case "$1" in
search) cat "$d/search.json" ;;
continue) cat "$d/continue.json" ;;
mal) cat "$d/mal.json" ;;
detail) printf '{"v":1,"item":{"kind":"anime","id":-42,"title":"Frieren: Beyond Journey'"'"'s End","subtitle":"Sousou no Frieren","cover":null,"progress":{"done":12,"total":28},"onServer":true,"next":{"route":"tankobon://resume/anime/-42","label":"S2 E3 · 12:40 left"},"malId":52991,"lastActivity":1733480000,"synopsis":"An elf mage outlives her party.","score":9.3,"myStatus":"watching","myScore":10,"airing":null,"genres":["Adventure","Drama","Fantasy"],"coverLarge":null}}' ;;
*) printf '{"v":1,"error":{"kind":"usage","message":"bad arguments"}}'; exit 2 ;;
esac
