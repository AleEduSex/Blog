#!/usr/bin/env bash
# Controlli del sito prima di ogni push. Uso: bash verifica.sh  (dalla radice del repo)
# site/ è generato da sorgente/ con genera.sh: i controlli 1-7 guardano il risultato, l'8 che sia aggiornato.
cd "$(dirname "$0")/site" || exit 1
shopt -s nullglob
err=0
fail() { echo "ERRORE: $*"; err=1; }

# 1. File base
for f in blog/index.html blog/blog.css blog/_modello.html robots.txt sitemap.xml; do
  [ -f "$f" ] || fail "manca site/$f"
done

# 2. Segnaposto non sostituiti
for f in blog/*.html; do
  [ "$f" = blog/_modello.html ] && continue
  grep -q '{{' "$f" 2>/dev/null && fail "$f contiene ancora {{…}}"
  grep -hE '^[[:space:]]*"(headline|description)": ' "$f" | awk -F'"' 'NF!=5{exit 1}' \
    || fail "$f: virgolette doppie in titolo/descrizione rompono il JSON-LD"
done

# 3. Riferimenti locali esistenti
out=$(for f in $(find . -name '*.html' ! -name '_*'); do
  dir=$(dirname "$f")
  grep -oE '(href|src)="[^"]*"' "$f" | sed -E 's/^(href|src)="//; s/"$//' | while read -r u; do
    case "$u" in ''|'#'*|http:*|https:*|mailto:*|tel:*|data:*|*"'"*) continue ;; esac
    p=${u%%#*}; p=${p%%\?*}
    case "$p" in /*) t=".$p" ;; *) t="$dir/$p" ;; esac
    case "$t" in */) t="${t}index.html" ;; esac
    [ -e "$t" ] || echo "ERRORE: $f → $u non esiste"
  done
done)
[ -n "$out" ] && { echo "$out"; err=1; }

# 4. Articoli pubblicati: indicizzabili, in elenco, in sitemap
for f in blog/*.html; do
  b=$(basename "$f")
  case "$b" in index.html|_*|esempio-*) continue ;; esac
  grep -q 'noindex' "$f" && fail "$f ha ancora noindex"
  grep -q "href=\"/blog/$b\"" blog/index.html || fail "$b non è nell'elenco blog/index.html"
  grep -q "/blog/$b</loc>" sitemap.xml || fail "$b non è in sitemap.xml"
  og=$(grep -o 'og:image" content="https://aleedusex.net/blog/img/[^"]*' "$f" | sed 's|.*aleedusex.net/||')
  [ -z "$og" ] || [ -f "$og" ] || fail "$b: foto og:image site/$og non esiste"
  grep -q 'class="frase"' "$f" || fail "$b: manca la frase di apertura"
  [ "$(sed -n '/class="in-breve[ "]/,/<\/aside>/p' "$f" | grep -c '<li>')" = 3 ] || fail "$b: In breve deve avere 3 punti"
done
: # lead non più usato

# 5. Sitemap
if [ -f sitemap.xml ]; then
  [ "$(grep -c '<url>' sitemap.xml)" = "$(grep -c '</url>' sitemap.xml)" ] || fail "sitemap.xml: <url> non bilanciati"
  grep -qE 'esempio-|_modello' sitemap.xml && fail "sitemap.xml contiene segnaposto o modello"
fi

# 6. Nessun file di lavoro dentro site/
w=$(find . -type f \( -iname '*.md' -o -iname '*.zip' -o -iname '*.psd' -o -iname '*.fig' -o -iname '*.docx' \))
[ -n "$w" ] && fail "file di lavoro in site/: $w"

# 7. Testata e footer identici in tutte le pagine del blog, nella 404 e nella pagina legale
ref=""
for f in blog/*.html 404.html legale.html; do
  h=$(sed -n '/<header class="site-header">/,/<\/header>/p; /<footer class="site-footer">/,/<\/footer>/p' "$f" | sed 's/ aria-current="page"//' | cksum)
  if [ -z "$ref" ]; then ref=$h; rf=$f; else [ "$h" = "$ref" ] || fail "$f: testata o footer diversi da $rf"; fi
done

# 8. site/ si scrive solo con genera.sh: deve essere identico a quello che il generatore produce da sorgente/
root=$(cd .. && pwd); tmp=$(mktemp -d)
# stessa scelta di Python di genera.sh (su Windows «python3» spesso non parte)
PY=python3; "$PY" -c '' >/dev/null 2>&1 || PY=python
export PYTHONUTF8=1
if "$PY" "$root/prototipi/NON-TOCCARE/generatore/anteprima.py" "$tmp/s" >/dev/null 2>&1; then
  diff -rq "$tmp/s" . >/dev/null || fail "site/ non è aggiornato o è stato modificato a mano: esegui bash genera.sh"
else
  fail "il generatore non parte: controlla sorgente/ e sezioni.py (ogni articolo deve stare in una sezione)"
fi
rm -rf "$tmp"

[ $err = 0 ] && echo OK
exit $err
