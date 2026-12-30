#!/usr/bin/env bash
# Prints one :cite[...] or the whole ::: bibliography as Ornadoc source, from
# the nearest references.bib: in the document's folder (ORNA_DIR), or a folder
# above it up to the site's (ORNA_ROOT). orna starts it once per block and gives
# no page name, so citations are author and year: a number would need the others.
set -euo pipefail
mode="$1"

dir="${ORNA_DIR:-}" root="${ORNA_ROOT:-}"
[[ -n "$dir" ]] || { echo "citations need the document's folder: build a file, or stdin with -base" >&2; exit 1; }
while [[ ! -f "$dir/references.bib" && "$dir" != "$root" && "$dir" == */* ]]; do dir="${dir%/*}"; done
bib="$dir/references.bib"
[[ -f "$bib" ]] || { echo "references.bib not found in the document's folder or the site's" >&2; exit 1; }
[[ ! -L "$bib" ]] || { echo "references.bib must not be a symlink" >&2; exit 1; } # it could lead out of the site

# The label of :cite[label] is only in the JSON on standard input.
if [[ "$mode" == cite ]]; then
  LC_ALL=C awk -v mode=cite -f ./bib.awk "$bib" -
else
  LC_ALL=C awk -v mode=bibliography -f ./bib.awk "$bib" | LC_ALL=C sort | cut -f 2 | tr '\001' '\n'
fi
