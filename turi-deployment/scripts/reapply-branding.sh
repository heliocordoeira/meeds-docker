#!/bin/sh
# Reaplica a identidade visual da Turi em uma instancia Meeds recem-criada,
# usando apenas os mecanismos nativos ja suportados (upload servlet +
# branding REST API), sem addon nem imagem customizada.
#
# Uso:
#   MEEDS_BASE_URL=https://social.turi.work \
#   MEEDS_ADMIN_USER=root \
#   MEEDS_ADMIN_PASSWORD='...' \
#   SITE_NAME='Turi.Social' \
#   SITE_LINK='https://social.turi.work' \
#   LOGO_PATH=../../turi-brand-assets/derived/turi-logo-600x240.png \
#   FAVICON_PATH=../../turi-brand-assets/derived/favicon-32x32.png \
#   ./reapply-branding.sh
#
# Idempotente: pode ser executado quantas vezes for necessario; sempre
# substitui o branding atual pelos valores abaixo.

set -eu

: "${MEEDS_BASE_URL:?defina MEEDS_BASE_URL (ex.: https://social.turi.work)}"
: "${MEEDS_ADMIN_USER:?defina MEEDS_ADMIN_USER}"
: "${MEEDS_ADMIN_PASSWORD:?defina MEEDS_ADMIN_PASSWORD}"
: "${SITE_NAME:=Turi.Social}"
: "${SITE_LINK:=https://social.turi.work}"
: "${LOGO_PATH:?defina LOGO_PATH (arquivo PNG do logotipo oficial da Turi)}"
: "${FAVICON_PATH:?defina FAVICON_PATH (arquivo PNG do favicon oficial da Turi)}"

COOKIE_JAR=$(mktemp)
trap 'rm -f "$COOKIE_JAR"' EXIT

echo "==> Autenticando em $MEEDS_BASE_URL como $MEEDS_ADMIN_USER"
curl -sf -c "$COOKIE_JAR" -b "$COOKIE_JAR" \
  -X POST "$MEEDS_BASE_URL/portal/login" \
  --data-urlencode "username=$MEEDS_ADMIN_USER" \
  --data-urlencode "password=$MEEDS_ADMIN_PASSWORD" \
  -o /dev/null

upload_file() {
  file_path="$1"
  upload_id="upload-$(date +%s)-$$-$RANDOM"
  curl -sf -c "$COOKIE_JAR" -b "$COOKIE_JAR" \
    -X POST "$MEEDS_BASE_URL/portal/upload?uploadId=${upload_id}&action=upload" \
    -F "file=@${file_path}" -o /dev/null
  echo "$upload_id"
}

echo "==> Enviando logotipo ($LOGO_PATH)"
LOGO_UPLOAD_ID=$(upload_file "$LOGO_PATH")

echo "==> Enviando favicon ($FAVICON_PATH)"
FAVICON_UPLOAD_ID=$(upload_file "$FAVICON_PATH")

echo "==> Aplicando branding (nome, cores, logo, favicon)"
curl -sf -c "$COOKIE_JAR" -b "$COOKIE_JAR" \
  -X PUT "$MEEDS_BASE_URL/portal/rest/v1/platform/branding" \
  -H "Content-Type: application/json" \
  -d @- <<JSON
{
  "companyName": "${SITE_NAME}",
  "siteName": "${SITE_NAME}",
  "companyLink": "${SITE_LINK}",
  "logo": {"uploadId": "${LOGO_UPLOAD_ID}"},
  "favicon": {"uploadId": "${FAVICON_UPLOAD_ID}"},
  "themeStyle": {
    "primaryColor": "#4B2E83",
    "secondaryColor": "#FF7A00",
    "tertiaryColor": "#9B8FBE",
    "textColor": "#1F1733",
    "topBarBackgroundColor": "#4B2E83",
    "topBarTextColor": "#FFFFFF",
    "sideBarBackgroundColor": "#F6F4FA",
    "sideBarTextColor": "#1F1733",
    "drawerBackgroundColor": "#F6F4FA",
    "drawerTextColor": "#1F1733"
  }
}
JSON

echo "==> Branding aplicado com sucesso."
