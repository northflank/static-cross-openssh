#!/bin/sh
# Usage: download.sh OUTPUT URL [FALLBACK_URL...]
# Try each URL in order and stop at the first one that works.

set -e

output="$1"
shift

for url in "$@"; do
    if curl -fvL --retry 2 --retry-all-errors --connect-timeout 10 "$url" -o "$output"; then
        exit 0
    fi
    echo "Unable to download $url" >&2
done

rm -f "$output"
exit 1
