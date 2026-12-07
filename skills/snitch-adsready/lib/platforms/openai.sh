# lib/platforms/openai.sh — OpenAI (ChatGPT ads) Advertiser API helper.
# Auth: an Advertiser API key from Ads Manager → Settings, scoped to ONE ad
#       account, sent as `Authorization: Bearer`. Never the general OpenAI
#       platform key (OPENAI_API_KEY) — that key does not reach Ads.
# Base: https://api.ads.openai.com/v1. Conversion events go to a different host
#       (bzr.openai.com) with a separate Conversions API key.
# Docs: https://developers.openai.com/ads/api-overview
#       https://developers.openai.com/ads/conversion-tracking
#
# Exports:
#   platform_state            — emits adssec.state-platform.openai JSON
#   platform_pixel_signals    — emits pixel detection regex JSON

ADSSEC_OPENAI_ADS_API_BASE="${ADSSEC_OPENAI_ADS_API_BASE:-https://api.ads.openai.com/v1}"

_openai_http_get() {
  local url="$1" tok="$2"
  local tmp; tmp="$(mktemp)"
  local code
  code=$(curl -sS -o "$tmp" -w '%{http_code}' \
    -H "Authorization: Bearer ${tok}" \
    -H "Accept: application/json" \
    "$url" 2>/dev/null || echo "000")
  local body; body="$(cat "$tmp")"
  rm -f "$tmp"
  printf '%s\n%s\n' "$code" "$body"
}

platform_state() {
  local token="${OPENAI_ADS_API_KEY:-}"
  local ts; ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  if [[ -z "$token" ]]; then
    jq -n --arg ts "$ts" '{
      schema: "adssec.state-platform.openai",
      schema_version: 1,
      generated_at: $ts,
      tool: "state-platform",
      platform: "openai",
      locked: "openai-api",
      reason: "OpenAI Advertiser API key not configured.",
      remediation: "Export OPENAI_ADS_API_KEY — an Advertiser API key from Ads Manager → Settings (https://ads.openai.com/settings), scoped to one ad account. The general OPENAI_API_KEY does not work here. See https://developers.openai.com/ads/api-overview",
      env_required: ["OPENAI_ADS_API_KEY"]
    }'
    return 0
  fi

  local acct_resp camp_resp pix_resp set_resp
  acct_resp="$(_openai_http_get "${ADSSEC_OPENAI_ADS_API_BASE}/ad_account" "$token")"
  if [[ "$(head -n1 <<<"$acct_resp")" == "401" || "$(head -n1 <<<"$acct_resp")" == "403" ]]; then
    jq -n --arg ts "$ts" --arg code "$(head -n1 <<<"$acct_resp")" '{
      schema: "adssec.state-platform.openai",
      schema_version: 1,
      generated_at: $ts,
      tool: "state-platform",
      platform: "openai",
      locked: "openai-api",
      reason: ("Advertiser API rejected the key (HTTP " + $code + ")."),
      remediation: "Mint a new Advertiser API key in Ads Manager → Settings; a Conversions API key (bzr.openai.com) is a different credential and cannot read account state."
    }'
    return 0
  fi
  camp_resp="$(_openai_http_get "${ADSSEC_OPENAI_ADS_API_BASE}/campaigns" "$token" | tail -n +2)"
  pix_resp="$(_openai_http_get "${ADSSEC_OPENAI_ADS_API_BASE}/conversions/pixels" "$token" | tail -n +2)"
  set_resp="$(_openai_http_get "${ADSSEC_OPENAI_ADS_API_BASE}/conversions/event_settings" "$token" | tail -n +2)"
  acct_resp="$(tail -n +2 <<<"$acct_resp")"

  local account campaigns pixels settings
  account="$(jq '{id, name, status, currency, timezone} | with_entries(select(.value != null))' <<<"$acct_resp" 2>/dev/null || printf '{}')"
  campaigns="$(jq '[(.data // [])[] | {id, name, status, objective, bidding_type, conversion_event_setting_ids}]' <<<"$camp_resp" 2>/dev/null || printf '[]')"
  pixels="$(jq '[(.data // [])[] | {id, pixel_id, name, client_type}]' <<<"$pix_resp" 2>/dev/null || printf '[]')"
  settings="$(jq '[(.data // [])[] | {id, name, event_type, custom_event_name, status}]' <<<"$set_resp" 2>/dev/null || printf '[]')"

  jq -n \
    --arg ts "$ts" \
    --argjson account "$account" \
    --argjson campaigns "$campaigns" \
    --argjson pixels "$pixels" \
    --argjson settings "$settings" \
    '{
      schema: "adssec.state-platform.openai",
      schema_version: 1,
      generated_at: $ts,
      tool: "state-platform",
      platform: "openai",
      account: $account,
      campaigns: $campaigns,
      conversion_goals: { data_sources: $pixels, event_settings: $settings, note: "A campaign measures conversions only through the event settings attached to it (conversion_event_setting_ids). Recent events: GET /v1/conversions/events (~last 15 min sample)." },
      attribution: { note: "Click-through uses the configured click window; view-through is a fixed 1-day window, reported separately and not included in Conversions. Bidding, billing and optimization stay click-based." },
      hint: "for full state, run: state platform openai full"
    }'
}

platform_pixel_signals() {
  cat <<'JSON'
{
  "platform": "openai",
  "patterns": {
    "library": "bzrcdn\\.openai\\.com/sdk/oaiq(\\.min)?\\.js",
    "init": "oaiq\\s*\\(\\s*[\"']init[\"']\\s*,\\s*\\{[^}]*pixelId\\s*:\\s*[\"']([^\"']+)[\"']",
    "image_tag": "bzr\\.openai\\.com/v1/sdk/events\\?pid=([A-Za-z0-9_-]+)"
  },
  "click_id": "oppref (URL param) → __oppref cookie (30d); browser ref __obref cookie (365d)",
  "consent_partner": false,
  "consent_method": "The Pixel defaults consent to TRUE: call oaiq('consent', false) BEFORE oaiq('init', …), then oaiq('consent', true) after opt-in. false removes __oppref and __obref; blocked events are not replayed."
}
JSON
}
