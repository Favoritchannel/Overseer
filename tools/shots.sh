#!/bin/sh
# shots.sh lua game_fonts game_icons output_folder [languages] [font] : pictures of every screen in every language
for l in ${5:-en de fr es pt it pl uk ru}; do "$1" tests/screens.lua $l "$4" $6 & done; wait
ls "$4"/*.json | xargs -P 8 -I{} sh -c 'python tools/paint.py "!Overseer" "$1" "$2" "$3" "${3%.json}.png"' _ "$2" "$3" {}
