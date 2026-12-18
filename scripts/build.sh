#!/usr/bin/env bash
#
# Build the static site.
#
# Sources of truth:
#   data/site.json                  name, links, description
#   data/projects.json              every project (home shows the featured ones)
#   index_template.html             home page
#   work_template.html              projects page
#   404_template.html               not-found page
#   _partials/{nav,footer,head_common}.html
#
# Outputs (generated, do not edit by hand):
#   index.html, work.html, 404.html, sitemap.xml
#
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

read_cfg() { python3 -c "import json,sys;print(json.load(open('data/site.json')).get(sys.argv[1],''))" "$1"; }

SITE_NAME="$(read_cfg name)"
SITE_URL="$(read_cfg site_url)"
SITE_DESC="$(read_cfg site_description)"
SITE_EMAIL="$(read_cfg email)"
SITE_EMAIL_USER="${SITE_EMAIL%@*}"
SITE_EMAIL_DOMAIN="${SITE_EMAIL#*@}"
SITE_GITHUB="$(read_cfg github)"
SITE_LINKEDIN="$(read_cfg linkedin)"
SITE_OG_IMAGE="$(read_cfg og_image)"
SITE_X="$(read_cfg x)"
SITE_KAGGLE="$(read_cfg kaggle)"
SITE_SUBSTACK="$(read_cfg substack)"
SITE_MEDIUM="$(read_cfg medium)"

# Percent-encode "." and "@" in the mailto target so the raw address is not in
# the HTML; main.js (.js-email) rebuilds the plain link at runtime.
SITE_EMAIL_HTMLENT=$(printf '%s' "$SITE_EMAIL" | python3 -c "import sys; s=sys.stdin.read().strip(); print(''.join(f'%{ord(c):02X}' if c in '.@' else c for c in s))")

YEAR="$(date +%Y)"
if git rev-parse --short HEAD >/dev/null 2>&1; then
  CACHEBUST="$(git rev-parse --short HEAD)"
else
  CACHEBUST="$(date +%Y%m%d%H%M%S)"
fi

BUILD_DIR=".build"
mkdir -p "$BUILD_DIR"
trap 'rm -rf "$BUILD_DIR"' EXIT

# Substitute $VAR$ tokens.
fill_vars() {
  awk -v year="$YEAR" \
      -v cachebust="$CACHEBUST" \
      -v site_name="$SITE_NAME" \
      -v site_url="$SITE_URL" \
      -v site_desc="$SITE_DESC" \
      -v site_email="$SITE_EMAIL" \
      -v site_email_user="$SITE_EMAIL_USER" \
      -v site_email_domain="$SITE_EMAIL_DOMAIN" \
      -v site_email_htment="$SITE_EMAIL_HTMLENT" \
      -v site_github="$SITE_GITHUB" \
      -v site_linkedin="$SITE_LINKEDIN" \
      -v site_og_image="$SITE_OG_IMAGE" \
      -v site_x="$SITE_X" \
      -v site_kaggle="$SITE_KAGGLE" \
      -v site_substack="$SITE_SUBSTACK" \
      -v site_medium="$SITE_MEDIUM" '
    {
      gsub(/\$YEAR\$/, year)
      gsub(/\$CACHEBUST\$/, cachebust)
      gsub(/\$SITE_NAME\$/, site_name)
      gsub(/\$SITE_URL\$/, site_url)
      gsub(/\$SITE_DESC\$/, site_desc)
      gsub(/\$SITE_EMAIL_USER\$/, site_email_user)
      gsub(/\$SITE_EMAIL_DOMAIN\$/, site_email_domain)
      gsub(/\$SITE_EMAIL_HTMENT\$/, site_email_htment)
      gsub(/\$SITE_EMAIL\$/, site_email)
      gsub(/\$SITE_GITHUB\$/, site_github)
      gsub(/\$SITE_LINKEDIN\$/, site_linkedin)
      gsub(/\$SITE_OG_IMAGE\$/, site_og_image)
      gsub(/\$SITE_X\$/, site_x)
      gsub(/\$SITE_KAGGLE\$/, site_kaggle)
      gsub(/\$SITE_SUBSTACK\$/, site_substack)
      gsub(/\$SITE_MEDIUM\$/, site_medium)
      print
    }
  '
}

inject_partials() {
  awk '
    function dump(path) {
      while ((getline line < path) > 0) print line
      close(path)
    }
    /<!-- NAV -->/ { dump("_partials/nav.html"); next }
    /<!-- FOOTER -->/ { dump("_partials/footer.html"); next }
    /<!-- HEAD_COMMON -->/ { dump("_partials/head_common.html"); next }
    { print }
  '
}

# Replace a marker line in $3 with the contents of file $2.
substitute() {
  awk -v marker="$1" -v frag="$2" '
    index($0, marker) {
      while ((getline line < frag) > 0) print line
      close(frag)
      next
    }
    { print }
  ' "$3" > "$3.tmp" && mv "$3.tmp" "$3"
}

python3 scripts/render_projects.py \
  --input data/projects.json \
  --home-out "$BUILD_DIR/projects_home.html" \
  --work-out "$BUILD_DIR/projects_work.html"

for tmpl in index_template.html work_template.html 404_template.html; do
  out="${tmpl%_template.html}.html"
  inject_partials < "$tmpl" > "$BUILD_DIR/$out.raw"
  case "$out" in
    index.html) substitute "<!-- PROJECTS_HOME -->" "$BUILD_DIR/projects_home.html" "$BUILD_DIR/$out.raw" ;;
    work.html)  substitute "<!-- PROJECTS_WORK -->" "$BUILD_DIR/projects_work.html" "$BUILD_DIR/$out.raw" ;;
  esac
  # Fill variables last so project text is never treated as a template token source.
  fill_vars < "$BUILD_DIR/$out.raw" > "$out"
done

cat > sitemap.xml <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url><loc>$SITE_URL/</loc></url>
  <url><loc>$SITE_URL/work.html</loc></url>
</urlset>
EOF

echo "✓ Built index.html, work.html, 404.html and sitemap.xml"
