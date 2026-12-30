#!/usr/bin/env bash
# Self-test: builds a small site with the citations plugin and checks the pages.
# With Chrome (or $ORNA_CHROME), it also checks that uncited entries are hidden.
#   ORNA=/path/to/orna (default: orna on PATH)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
orna="${ORNA:-orna}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export ORNA_PLUGINS="$tmp/plugins"
unset ORNA_CONFIG
"$orna" plugin add "$here" >/dev/null

site="$tmp/site"
mkdir -p "$site/papers/deep"
cat >"$site/references.bib" <<'BIB'
% A comment, me@example.com
@string{cacm = "Communications of the ACM"}
@comment{ ignored @book{nope, title={No}} }
@article{knuth84,
  author = {Donald E. Knuth}, title = {Literate {P}rogramming},
  journal = "The Computer Journal", year = 1984, volume = 27, number = {2}, pages = {97--111},
  doi = {10.1093/comjnl/27.2.97}
}
@Article{DBLP:journals/cacm/Dijkstra68a, author = "Dijkstra, Edsger W.", title = "Go To {"}Harmful{"}",
  journal = cacm # { (Letters)}, year = "1968"}
@inproceedings{vaswani17, author={Ashish Vaswani and Noam Shazeer and others},
  title={Attention?}, booktitle={NeurIPS}, year={2017}, pages={1-11}, url={https://x.test/~a\_b?x=1&y=2}}
@book{godel, author={Kurt G{\"o}del and Paul Erd\H{o}s}, publisher={Springer \& Sons}, year=1931, edition={2nd},
  title={$x_1$ *star* [b](c) :cite[knuth84] {{title}} <script>alert(1)</script>}}
@book{who, author={{Barnes and Noble}}, title={1984. A report}, date={2020-05-01}}
@misc{anon, title={2001. Untitled}, howpublished={\url{https://no.test}}}
@article{sa, author={Smith, Jr, Ann}, title={One}, year=2001, journal={J}}
@article{sb, author={Smith, Bob}, title={Two}, year=2001, journal={J}}
@book{ed, editor={Ludwig van Beethoven and \v{S}karka, \'Elan and M\"uller, J{\'e}r{\^o}me}, title={Edited}, year=1800}
BIB
printf -- '---\ntitle: Paper\n---\nAs shown :cite[knuth84, p. 3 & "4"] and :cite[DBLP:journals/cacm/Dijkstra68a; sb], :cite[godel], :cite[vaswani17], :cite[ed].\n\n::: bibliography\n' >"$site/papers/deep/paper.orna"
printf '# Publications\n\n::: bibliography\n' >"$site/all.orna"
"$orna" build "$site" -o "$tmp/dist" 2>"$tmp/log" || { cat "$tmp/log" >&2; exit 1; }

fail=0
expect() { grep -qF -- "$2" "$tmp/$1" || { echo "FAIL $1: missing $2" >&2; fail=1; }; }
reject() { ! grep -qF -- "$2" "$tmp/$1" || { echo "FAIL $1: has $2" >&2; fail=1; }; }
p=dist/papers/deep/paper.html
expect $p '(<a href="#ref-knuth84">Knuth, 1984</a>, p. 3 &amp; &ldquo;4&rdquo;)'
expect $p '(<a href="#ref-DBLP-journals-cacm-Dijkstra68a">Dijkstra, 1968</a>; <a href="#ref-sb">Smith, 2001b</a>)'
expect $p '>Vaswani et al., 2017</a>'
expect $p '>van Beethoven et al., 1800</a>'
expect $p '<div id="ref-knuth84" class="orna-container"><p>Knuth, D. E. (1984). Literate Programming. <em>The Computer Journal</em>, 27(2), 97–111. <a href="https://doi.org/10.1093/comjnl/27.2.97">'
expect $p '<em>Communications of the ACM (Letters)</em>.'
expect $p 'Attention? In <em>NeurIPS</em> (pp. 1–11). <a href="https://x.test/~a_b?x=1&amp;y=2">'
expect $p '<em>$x_1$ *star* [b](c) :cite[knuth84] title &lt;script&gt;alert(1)&lt;/script&gt;</em> (2nd ed.). Springer &amp; Sons.'
expect $p '<p>Barnes and Noble (2020). <em>1984. A report</em>.</p>'
expect $p '<p>2001. Untitled (n.d.). <a href="https://no.test">'
expect $p 'Smith, A., Jr (2001a).'
expect $p $'Go\u0308del, K. &amp; Erdo\u030bs, P. (1931).'
expect $p $'van Beethoven, L., S\u030ckarka, E\u0301., &amp; Mu\u0308ller, J. (Eds.) (1800).'
reject $p 'nope'
reject log 'warn'
order=$(grep -o 'id="ref-[^"]*' "$tmp/dist/all.html" | sed 's/id="ref-//' | tr '\n' ' ')
[[ "$order" == 'anon who DBLP-journals-cacm-Dijkstra68a godel knuth84 sa sb ed vaswani17 ' ]] || { echo "FAIL order: $order" >&2; fail=1; }

# Mistakes stop the build with a message.
bad() { # text, message
  printf '%s\n' "$1" >"$site/bad.orna"
  if "$orna" build "$site" -o "$tmp/bad" 2>"$tmp/bad.log"; then echo "FAIL built with $1" >&2; fail=1; fi
  expect bad.log "$2"
  rm "$site/bad.orna"
}
bad ':cite[nope]' 'no entry nope in references.bib'
bad ':cite[]' 'write the key of an entry'
mkdir "$tmp/other"
printf ':cite[knuth84]\n' >"$tmp/other/x.orna"
if "$orna" build "$tmp/other/x.orna" -o "$tmp/x.html" 2>"$tmp/x.log" >/dev/null; then echo "FAIL built without a references.bib" >&2; fail=1; fi
expect x.log 'references.bib not found'
ln -s "$site/references.bib" "$tmp/other/references.bib"
if "$orna" build "$tmp/other/x.orna" -o "$tmp/x.html" 2>"$tmp/x.log" >/dev/null; then echo "FAIL read a symlink" >&2; fail=1; fi
expect x.log 'must not be a symlink'
rm "$tmp/other/references.bib"
printf '@book{x, title={Open}\n' >"$tmp/other/references.bib"
if "$orna" build "$tmp/other/x.orna" -o "$tmp/x.html" 2>"$tmp/x.log" >/dev/null; then echo "FAIL read a broken file" >&2; fail=1; fi
expect x.log 'entry x has no closing }'

chrome="${ORNA_CHROME:-$(command -v google-chrome chromium chrome-headless-shell | head -n 1 || true)}"
if [[ -n "$chrome" ]]; then
  dom() { "$chrome" --headless --no-sandbox --disable-gpu --user-data-dir="$tmp/chrome" --allow-file-access-from-files --dump-dom "file://$tmp/$1" >"$tmp/$2" 2>/dev/null; }
  dom $p paper.html
  expect paper.html 'id="ref-knuth84"'
  reject paper.html 'id="ref-who"'
  dom dist/all.html all.html
  expect all.html 'id="ref-who"'
else
  echo "no Chrome: hiding uncited entries was not tested" >&2
fi

((fail == 0)) && echo "ok citations"
exit "$fail"
