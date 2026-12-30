# Reads a BibTeX file, then prints a citation (mode=cite, its JSON as the second
# file) or every entry as a line for sort: key, tab, Ornadoc source with \001
# for newlines (mode=bibliography). Runs with LC_ALL=C: characters are bytes.

function fail(msg) { failed = 1; print msg > "/dev/stderr"; exit 1 }
function trim(s) { gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s); return s }

# --- BibTeX ---

# close_at is the position of the brace that closes the one at position i of s.
function close_at(s, i,   depth, rest, c) {
  depth = 0
  while (1) {
    rest = substr(s, i)
    if (!match(rest, /[{}\\]/)) return 0
    i += RSTART - 1; c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    depth += (c == "{") ? 1 : -1
    if (depth == 0) return i
    i++
  }
}

# quote_end is the position of the quote that ends a "value" starting after position i.
function quote_end(s, i,   c) {
  for (i++; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c == "\\") i++
    else if (c == "{") { i = close_at(s, i); if (!i) return 0 }
    else if (c == "\"") return i
  }
  return 0
}

# fields reads "name = value, ..." into F[id, name]; values may be joined with #.
function fields(id, s,   name, v, e, part) {
  while (match(s, /[A-Za-z][A-Za-z0-9_-]*[ \t\r\n]*=/)) {
    name = tolower(substr(s, RSTART, RLENGTH - 1)); name = trim(name)
    s = substr(s, RSTART + RLENGTH); v = ""
    while (1) {
      sub(/^[ \t\r\n]+/, "", s)
      if (s ~ /^[{]/) { e = close_at(s, 1); part = substr(s, 2, e - 2) }
      else if (s ~ /^"/) { e = quote_end(s, 1); part = substr(s, 2, e - 2) }
      else { match(s, /^[^ \t\r\n,#}]*/); e = RLENGTH; part = substr(s, 1, e); if (tolower(part) in macro) part = macro[tolower(part)] }
      if (!e) break
      v = v part; s = substr(s, e + 1); sub(/^[ \t\r\n]+/, "", s)
      if (s !~ /^#/) break
      s = substr(s, 2)
    }
    if (id == "@string") macro[name] = v
    else if (!((id, name) in F)) F[id, name] = v
    sub(/^[^,]*,?/, "", s)
  }
}

function parse(text,   type, e, body, key) {
  while (match(text, /@[A-Za-z]+[ \t\r\n]*[{]/)) {
    type = tolower(substr(text, RSTART + 1, RLENGTH - 2)); type = trim(type)
    text = substr(text, RSTART + RLENGTH - 1)
    if (type == "comment" || type == "preamble") { e = close_at(text, 1); text = substr(text, e ? e + 1 : 2); continue }
    e = close_at(text, 1)
    if (!e) { key = substr(text, 2, 40); sub(/[,\r\n].*/, "", key); fail("references.bib: entry " key " has no closing }") }
    body = substr(text, 2, e - 2); text = substr(text, e + 1)
    if (type == "string") { fields("@string", body); continue }
    key = body; sub(/,.*/, "", key); key = trim(key)
    sub(/^[^,]*,?/, "", body)
    if (key == "" || key in kind) continue # as BibTeX does, the first entry of a key counts
    order[++count] = key; kind[key] = type
    fields(key, body)
  }
}

# --- Text ---

# clean turns LaTeX into plain text: accents become letters with a combining mark.
function clean(s,   out, c, m) {
  gsub(/[ \t\r\n]+/, " ", s)
  gsub(/\\(textit|textbf|emph|textsc|texttt|textrm|mathrm|url)[ ]*[{]/, "{", s)
  gsub(/---/, "\342\200\224", s); gsub(/--/, "\342\200\223", s); gsub(/~/, " ", s)
  out = ""
  while (match(s, /\\/)) {
    out = out substr(s, 1, RSTART - 1); s = substr(s, RSTART + 1)
    c = substr(s, 1, 1)
    # \"o \"{o} \" o \c{c} \v s \'{\i}
    if (match(s, /^(["'`^~=.][ ]*|[cvuHkrd]([ ]+|[{]))[{]?(\\[ij]|[A-Za-z])[}]?/) && (c in mark)) {
      m = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
      gsub(/[ {}\\]/, "", m)
      out = out substr(m, length(m), 1) mark[c]
    } else if (match(s, /^[A-Za-z]+/)) {
      m = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); sub(/^ /, "", s)
      out = out ((m in letter) ? letter[m] : "")
    } else { out = out c; s = substr(s, 2) } # \& \% \_
  }
  out = out s
  gsub(/[{}]/, "", out)
  gsub(/  +/, " ", out)
  return trim(out)
}

# md escapes text, so it stays text in Ornadoc source.
function md(s) {
  gsub(/[\\`*_\[\]<>#$~|:!&^=]/, "\\\\&", s)
  if (match(s, /^[0-9]+[.)]/)) s = substr(s, 1, RLENGTH - 1) "\\" substr(s, RLENGTH) # not a list
  else if (s ~ /^[-+]/) s = "\\" s
  return s
}

function get(k, name) { return clean(F[k, name]) }

# --- Names ---

# split_names splits "A and B" into N[1..n], but not inside braces: {Barnes and Noble}.
function split_names(s,   n, i, depth, c) {
  gsub(/[ \t\r\n]+/, " ", s); n = 1; N[1] = ""; depth = 0
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c == "\\") { N[n] = N[n] substr(s, i, 2); i++; continue }
    if (c == "{") depth++
    if (c == "}") depth--
    if (depth == 0 && tolower(substr(s, i, 5)) == " and ") { N[++n] = ""; i += 4; continue }
    N[n] = N[n] c
  }
  return n
}

function initials(first,   w, n, i, s, out) {
  n = split(first, w, /[ ]+/); out = ""
  for (i = 1; i <= n; i++) {
    s = w[i]
    if (s == "") continue
    # The first letter, which may be several bytes, and its combining marks.
    if (match(s, /^([\300-\377][\200-\277]*|.)(\314[\200-\277]|\315[\200-\257])*/)) out = out (out == "" ? "" : " ") substr(s, 1, RLENGTH) "."
  }
  return out
}

# name sets LAST and FIRST from "Last, First", "Last, Jr, First" or "First von Last".
function name(s,   p, n, w, i, at) {
  s = trim(s); LAST = FIRST = ""
  if (s ~ /^[{]/ && close_at(s, 1) == length(s)) { LAST = clean(s); return } # an organization
  n = split(s, p, /,/)
  if (n > 1) {
    LAST = clean(p[1]); FIRST = initials(clean(p[n]))
    if (n > 2) FIRST = FIRST ", " clean(p[2])
    return
  }
  s = clean(s); n = split(s, w, /[ ]+/); at = n
  for (i = 2; i < n; i++) if (w[i] ~ /^[a-z]/) { at = i; break } # van Beethoven
  for (i = 1; i <= n; i++) if (i < at) FIRST = FIRST " " w[i]; else LAST = LAST (LAST == "" ? "" : " ") w[i]
  FIRST = initials(FIRST)
}

# describe sets label[k] (Knuth; A & B; A et al.), people[k] and year[k].
function describe(k,   who, n, i, others, list, one, first, second) {
  year[k] = get(k, "year"); if (year[k] == "") year[k] = substr(get(k, "date"), 1, 4)
  if (year[k] == "") year[k] = "n.d."
  who = F[k, "author"]; if (trim(who) == "") who = F[k, "editor"]
  if (trim(who) == "") { people[k] = ""; label[k] = get(k, "title"); if (label[k] == "") label[k] = k; return }
  n = split_names(who)
  if (tolower(trim(N[n])) == "others") { n--; others = 1 }
  for (i = 1; i <= n; i++) {
    name(N[i]); one = LAST (FIRST == "" ? "" : ", " FIRST)
    if (i == 1) first = LAST; if (i == 2) second = LAST
    list = list (i == 1 ? "" : (i == n && !others ? (n > 2 ? ", & " : " & ") : ", ")) one
  }
  people[k] = list (others ? ", et al." : "") (F[k, "author"] == "" ? (n > 1 ? " (Eds.)" : " (Ed.)") : "")
  label[k] = first ((n > 2 || others) ? " et al." : (n == 2 ? " & " second : ""))
}

# prepare numbers entries with the same label and year (2001a, 2001b) and gives each an id.
function prepare(   i, k, g, id, n) {
  for (i = 1; i <= count; i++) { k = order[i]; describe(k); same[label[k], year[k]]++ }
  for (i = 1; i <= count; i++) {
    k = order[i]; g = label[k] SUBSEP year[k]
    if (same[g] > 1) { # after z comes "27"; "n.d." needs a dash
      n = ++seen[g]
      suffix[k] = (year[k] == "n.d." ? "-" : "") (n <= 26 ? substr("abcdefghijklmnopqrstuvwxyz", n, 1) : "-" n)
    }
    id = k; gsub(/[^A-Za-z0-9_-]+/, "-", id); id = "ref-" id
    for (n = 2; tolower(id) in used; n++) { sub(/--[0-9]+$/, "", id); id = id "--" n }
    used[tolower(id)] = 1; ident[k] = id
  }
}

# --- Output ---

function sentence(s) { return s == "" ? "" : " " s (s ~ /[.?!]\*?$/ ? "" : ".") }

function link(k,   u) {
  u = F[k, "doi"]
  if (u != "") { gsub(/[{}\\ \t\r\n]/, "", u); sub(/^(https?:\/\/(dx\.)?doi\.org\/|doi:)/, "", u); u = "https://doi.org/" u }
  else { u = F[k, "url"]; if (u == "") u = F[k, "howpublished"]; sub(/^[ \t\r\n]*\\url/, "", u); gsub(/[{}\\ \t\r\n]/, "", u) }
  gsub(/</, "%3C", u); gsub(/>/, "%3E", u)
  return u ~ /^https?:\/\// ? " <" u ">" : ""
}

function reference(k,   t, title, in_, volume, pages, publisher, s) {
  t = kind[k]; title = md(get(k, "title"))
  in_ = get(k, "journal"); if (in_ == "") in_ = get(k, "journaltitle")
  pages = get(k, "pages"); gsub(/-/, "\342\200\223", pages)
  publisher = get(k, "publisher"); if (publisher == "") publisher = get(k, "school")
  if (publisher == "") publisher = get(k, "institution")
  if (publisher == "") publisher = get(k, "organization")
  if (publisher == "") publisher = get(k, "howpublished")
  if (publisher ~ /^https?:/) publisher = "" # link prints it
  s = " (" year[k] suffix[k] ")."
  if (people[k] == "") s = title s; else s = md(people[k]) s
  if (in_ != "") {
    if (people[k] != "") s = s sentence(title)
    volume = get(k, "volume"); if (get(k, "number") != "") volume = volume "(" get(k, "number") ")"
    s = s " *" md(in_) "*" (volume == "" ? "" : ", " md(volume)) (pages == "" ? "" : ", " md(pages)) "."
  } else if (get(k, "booktitle") != "") {
    if (people[k] != "") s = s sentence(title)
    s = s " In *" md(get(k, "booktitle")) "*" (pages == "" ? "" : " (pp. " md(pages) ")") "." sentence(md(publisher))
  } else {
    if (people[k] != "" && title != "") s = s sentence("*" title "*")
    if (get(k, "edition") != "") { sub(/\.$/, "", s); s = s " (" md(get(k, "edition")) " ed.)." }
    s = s sentence(md(publisher))
  }
  if (get(k, "note") != "") s = s sentence(md(get(k, "note")))
  return s link(k)
}

function sort_key(k,   s) {
  s = tolower((people[k] == "" ? label[k] : people[k]) " " year[k] suffix[k])
  gsub(/\314[\200-\277]|\315[\200-\257]|[\t\001]/, "", s)
  return s
}

# label_of is the "body" string of the JSON orna writes, decoded.
function label_of(json,   s, out, c, h) {
  if (!match(json, /"body":"/)) return ""
  s = substr(json, RSTART + RLENGTH); out = ""
  while (match(s, /["\\]/)) {
    out = out substr(s, 1, RSTART - 1); c = substr(s, RSTART, 1); s = substr(s, RSTART + 1)
    if (c == "\"") return out
    c = substr(s, 1, 1)
    if (c == "u") { # Go writes < > & this way; the rest as is
      h = tolower(substr(s, 2, 4)); s = substr(s, 6)
      out = out (h == "003c" ? "<" : h == "003e" ? ">" : h == "0026" ? "&" : " ")
    } else { out = out (c ~ /[nrt]/ ? " " : c); s = substr(s, 2) }
  }
  return out
}

function cite(body,   n, i, part, k, where, out) {
  n = split(trim(body) == "" ? ";" : body, part, /;/); out = ""
  for (i = 1; i <= n; i++) {
    k = trim(part[i]); where = ""
    if (match(k, /,/)) { where = trim(substr(k, RSTART + 1)); k = trim(substr(k, 1, RSTART - 1)) }
    sub(/^@/, "", k)
    if (k == "") fail("write the key of an entry, like :cite[knuth84] or :cite[knuth84, p. 3; turing36]")
    if (!(k in kind)) fail("no entry " k " in references.bib")
    out = out (i == 1 ? "" : "; ") "[" md(label[k] ", " year[k] suffix[k]) "](#" ident[k] ")" (where == "" ? "" : ", " md(where))
  }
  print "(" out ")"
}

BEGIN {
  n = split("\" \314\210 ' \314\201 ` \314\200 ^ \314\202 ~ \314\203 = \314\204 . \314\207 u \314\206 v \314\214 H \314\213 r \314\212 c \314\247 k \314\250 d \314\243", m, " ")
  for (i = 1; i < n; i += 2) mark[m[i]] = m[i + 1]
  n = split("ss \303\237 o \303\270 O \303\230 l \305\202 L \305\201 ae \303\246 AE \303\206 oe \305\223 OE \305\222 aa \303\245 AA \303\205 i \304\261 j \310\267", m, " ")
  for (i = 1; i < n; i += 2) letter[m[i]] = m[i + 1]
}

FNR == 1 { file++ }
# Entry by entry: cutting them off one string with the whole file is slow on big files.
file == 1 {
  if (entry == "" && !match($0, /@[A-Za-z]+[ \t]*([{]|$)/)) next
  entry = entry $0 "\n"; line = $0
  gsub(/\\./, "", line)
  opened = gsub(/[{]/, "", line); depth += opened - gsub(/[}]/, "", line)
  if (opened) begun = 1
  if (begun && depth <= 0) { parse(entry); entry = ""; begun = depth = 0 }
  next
}
{ json = json $0 }

END {
  if (failed) exit 1
  parse(entry); prepare() # an entry is left if its closing } is missing
  if (mode == "cite") { cite(label_of(json)); exit }
  if (!count) fail("references.bib has no entries")
  for (i = 1; i <= count; i++) {
    k = order[i]
    print sort_key(k) "\t" "::: container id:" ident[k] "\001" reference(k) "\001:::\001"
  }
}
