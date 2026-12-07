# lib/refresh_docs.sh — refresh authoritative docs into ${CACHE_DIR}.
# Pulls per-platform developer docs + Consent Mode v2 + ads.txt + CWV thresholds.
#
# Exposes: run_refresh_docs
# Side effects:
#   - Writes ONLY inside ${CACHE_DIR} (runtime state, outside the skill folder).
#   - Does NOT touch the user's project.

# _refresh_default_sources -> emits one URL per line.
_refresh_default_sources() {
  cat <<'EOF'
https://support.google.com/google-ads/answer/12821543
https://developers.google.com/tag-platform/security/guides/consent
https://developers.google.com/tag-platform/gtagjs/install
https://developers.google.com/tag-manager/quickstart
https://developers.google.com/analytics/devguides/collection/ga4
https://developers.google.com/analytics/devguides/reporting/data/v1
https://developers.google.com/google-ads/api/docs/sunset-dates
https://developers.google.com/google-ads/api/docs/conversions/upload-offline
https://developers.google.com/data-manager/api/reference/rest/v1/events/ingest
https://support.google.com/google-ads/answer/18826097
https://developers.google.com/search/docs/crawling-indexing/sitemaps/overview
https://developers.facebook.com/docs/meta-pixel/get-started
https://developers.facebook.com/docs/marketing-api/conversions-api/get-started
https://about.ads.microsoft.com/en-us/help/56684/the-uet-tag
https://learn.microsoft.com/en-us/advertising/guides/universal-event-tracking
https://learn.microsoft.com/en-us/advertising/guides/uet-conversion-api-integration
https://www.linkedin.com/help/lms/answer/a418880
https://learn.microsoft.com/en-us/linkedin/marketing/integrations/ads-reporting/conversions-tracking
https://ads.tiktok.com/help/article/get-started-pixel
https://ads.tiktok.com/help/article/events-api
https://business.x.com/en/help/campaign-measurement-and-analytics/website-tag-for-ads.html
https://help.pinterest.com/en/business/article/install-the-pinterest-tag
https://help.pinterest.com/en/business/article/the-pinterest-api-for-conversions
https://business.reddithelp.com/s/article/Reddit-pixel
https://businesshelp.snapchat.com/s/article/snap-pixel-about
https://businesshelp.snapchat.com/s/article/conversions-api
https://ads.apple.com/help
https://developer.apple.com/documentation/apple-ads-platform-api/changelog-apple-ads-platform-api
https://developer.apple.com/documentation/adattributionkit/verifying-a-postback
https://developer.apple.com/documentation/storekit/skadnetwork
https://web.dev/articles/vitals
https://iabtechlab.com/ads-txt/
https://developers.openai.com/api/docs/bots
https://developers.openai.com/ads/measurement-pixel.md
https://developers.openai.com/ads/conversions-api.md
https://help.openai.com/en/articles/20001243-advertiser-guidance-for-allowing-openai-web-crawlers
EOF
}

# The source list is _refresh_default_sources above. Set ADSEC_DOC_SOURCES to a
# JSON array file to override it.
_refresh_load_sources() {
  local f="${ADSEC_DOC_SOURCES:-}"
  if [[ -n "$f" && -f "$f" ]]; then
    jq -r '.[]?' "$f" 2>/dev/null
    return 0
  fi
  _refresh_default_sources
}

_refresh_slug() {
  local u="$1"
  printf '%s' "$u" | sed -e 's,^https\?://,,' -e 's,[^A-Za-z0-9._-],_,g'
}

_refresh_save() {
  local url="$1" out="$2"

  if ! command -v curl >/dev/null 2>&1; then
    log_fail "doctor" "curl" "curl not present; cannot refresh docs."
    return 3
  fi

  local tmp; tmp="$(mktemp)"
  local code
  code=$(curl -sSL -A 'ads-ready-skill/refresh-docs' \
    --max-time 30 \
    -o "$tmp" -w '%{http_code}' "$url" 2>/dev/null || printf '000')
  if [[ ! "$code" =~ ^2 ]]; then
    rm -f "$tmp"
    return 3
  fi

  if command -v pandoc >/dev/null 2>&1; then
    pandoc -f html -t gfm "$tmp" -o "$out" 2>/dev/null \
      || cp "$tmp" "$out"
  elif command -v lynx >/dev/null 2>&1; then
    lynx -dump -nolist "$tmp" >"$out" 2>/dev/null \
      || cp "$tmp" "$out"
  else
    log_warn "refresh-docs" "tooling" "pandoc / lynx not installed; saving raw HTML. brew install pandoc lynx for cleaner cache."
    cp "$tmp" "$out"
  fi
  rm -f "$tmp"
  return 0
}

_refresh_log_append() {
  local log="$1" url="$2" out="$3"
  local size hash now
  size="$(wc -c <"$out" 2>/dev/null | tr -d ' ')"
  if command -v shasum >/dev/null 2>&1; then
    hash="$(shasum -a 256 "$out" 2>/dev/null | awk '{print $1}')"
  elif command -v sha256sum >/dev/null 2>&1; then
    hash="$(sha256sum "$out" 2>/dev/null | awk '{print $1}')"
  else
    hash=""
  fi
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  local entry
  entry=$(jq -nc \
    --arg url "$url" --arg ts "$now" --arg h "$hash" --argjson s "${size:-0}" \
    '{source_url:$url, fetched_at:$ts, hash:$h, size_bytes:$s}')
  if [[ -f "$log" ]]; then
    local merged
    merged="$(jq --argjson e "$entry" '. + [$e]' "$log" 2>/dev/null || printf '[%s]' "$entry")"
    printf '%s' "$merged" >"$log"
  else
    printf '[%s]' "$entry" >"$log"
  fi
}

run_refresh_docs() {
  log_section "refresh-docs"
  if [[ -z "${CACHE_DIR:-}" ]]; then
    log_fail "refresh-docs" "cache-dir" "CACHE_DIR not set in env. ads-ready.sh should export it."
    return 2
  fi
  if ! mkdir -p "${CACHE_DIR}"; then
    log_fail "refresh-docs" "cache-dir" "cannot create ${CACHE_DIR}. Set ADSEC_STATE_DIR to a writable path."
    return 2
  fi
  local log="${CACHE_DIR}/_refresh-log.json"

  local ok=0 fail=0
  local url
  while IFS= read -r url; do
    [[ -z "$url" ]] && continue
    [[ "$url" =~ ^# ]] && continue
    local slug out
    slug="$(_refresh_slug "$url")"
    out="${CACHE_DIR}/${slug}.md"
    if _refresh_save "$url" "$out"; then
      _refresh_log_append "$log" "$url" "$out"
      log_ok "refresh-docs" "fetch" "${url} -> ${out}"
      ok=$((ok+1))
    else
      log_warn "refresh-docs" "fetch-fail" "${url} (no cache update)"
      fail=$((fail+1))
    fi
  done < <(_refresh_load_sources)

  log_info "refreshed=${ok}  failed=${fail}  log=${log}"
}
