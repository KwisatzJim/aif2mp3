#!/bin/bash

# Convert AIFF files in the current directory and remove each source after publication.
shopt -s nullglob

convert_file() (
    source_file="$1"
    destination_dir="${source_file%/*}"
    output_name="${source_file##*/}"
    output_name="${output_name%.*}.mp3"
    output_file="$destination_dir/$output_name"

    if [[ -e "$output_file" || -L "$output_file" ]]; then
        printf 'Output already exists: %s\n' "$output_file" >&2
        return 1
    fi

    staging_dir=$(mktemp -d "$destination_dir/.aif2mp3.XXXXXXXX") || return 1
    staged_file="$staging_dir/$output_name"
    trap 'rm -f -- "$staged_file"; rmdir -- "$staging_dir"' EXIT
    trap 'exit 1' HUP INT TERM

    if ! ffmpeg -nostdin -hide_banner -v error -xerror -i "$source_file" -codec:a libmp3lame -qscale:a 2 "$staged_file" ||
       [[ ! -s "$staged_file" ]] ||
       ! ffmpeg -nostdin -v error -xerror -i "$staged_file" -map 0:a:0 -f null -; then
        printf 'Could not create a valid MP3 for %s\n' "$source_file" >&2
        return 1
    fi

    # Link into the parent directory by basename. An existing entry is never replaced.
    if ! ln -- "$staged_file" "$destination_dir/"; then
        printf 'Could not publish %s\n' "$output_file" >&2
        return 1
    fi

    rm -- "$source_file"
)

status=0
for file in ./*.aif; do
    [[ -f "$file" ]] || continue
    convert_file "$file" || status=1
done
exit "$status"
