#!/usr/bin/env bash
# Construction du portfolio pour Cloudflare Pages.
#
# Réglages du projet Pages : branche de production « prod », commande de build
# « bash deploy/pages-build.sh », dossier de sortie « public ».
#
# 1. Copie UNIQUEMENT les fichiers publiés (même liste que deploy/portfolio-sync.sh et
#    tools/check-site.py) : tools/, deploy/, DEPLOIEMENT.md… ne sont jamais mis en ligne.
# 2. Génère public/_headers à partir de deploy/nginx.conf : les en-têtes de sécurité (CSP…)
#    n'ont qu'une seule source, déjà vérifiée par tools/check-site.py.
# Les redirections daith42.fr / www.daith42.fr → david-ameline.daith42.fr sont faites par une
# « Redirect Rule » Cloudflare, et la page 404 est servie automatiquement par Pages (404.html).
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="public"
NGINX_CONF="deploy/nginx.conf"

# Les seuls fichiers publiés.
SITE_FILES=(
  index.html en/index.html styles.css main.js count.js 404.html
  og-image.png og-image-en.png favicon.ico favicon.svg apple-touch-icon.png icon-192.png icon-512.png
  site.webmanifest robots.txt sitemap.xml
  cv-david-ameline.pdf cv-apercu.webp
  google1074ca0dada9b6b3.html
)

fail() { echo "ÉCHEC : $*" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$OUT"
for f in "${SITE_FILES[@]}"; do
  [ -L "$f" ] && fail "$f est un lien symbolique, refusé"
  [ -f "$f" ] || fail "$f manquant"
  mkdir -p "$OUT/$(dirname "$f")"
  cp "$f" "$OUT/$f"
done

# Valeur d'un en-tête « add_header Nom "valeur" always; » de deploy/nginx.conf.
header() {
  local value
  value="$(sed -nE "s/^[[:space:]]*add_header $1 \"([^\"]+)\".*/\1/p" "$NGINX_CONF" | head -n 1)"
  [ -n "$value" ] || fail "en-tête $1 introuvable dans $NGINX_CONF"
  printf '%s' "$value"
}

{
  echo "/*"
  for h in Content-Security-Policy Strict-Transport-Security X-Content-Type-Options X-Frame-Options \
           Referrer-Policy Permissions-Policy Cross-Origin-Opener-Policy; do
    echo "  $h: $(header "$h")"
  done
  # Cache : mêmes durées que nginx (le HTML garde le réglage de Pages : toujours revalidé).
  for pattern in "/*.css" "/*.js" "/*.pdf" "/robots.txt" "/sitemap.xml"; do
    printf '%s\n  Cache-Control: public, max-age=3600\n' "$pattern"
  done
  for pattern in "/*.png" "/*.webp" "/*.ico" "/*.svg"; do
    printf '%s\n  Cache-Control: public, max-age=604800\n' "$pattern"
  done
  printf '/site.webmanifest\n  Cache-Control: public, max-age=86400\n'
} > "$OUT/_headers"

echo "OK : ${#SITE_FILES[@]} fichiers et _headers dans $OUT/"
