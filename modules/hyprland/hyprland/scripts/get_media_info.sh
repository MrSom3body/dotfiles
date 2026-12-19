#!/usr/bin/env bash

[[ "$(playerctl status 2>/dev/null)" == Playing ]] || exit 0

# escape for pango markup, since hyprlock renders label text as markup
IFS=$'\x1f' read -r artist title < <(playerctl metadata --format $'{{markup_escape(artist)}}\x1f{{markup_escape(title)}}')

if [[ -n "$artist" ]]; then
    echo " $artist - $title"
else
    echo " $title"
fi
