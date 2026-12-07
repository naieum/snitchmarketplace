# lib/platforms/apple.sh — Apple Ads Platform API helper (App Store + Apple Maps ads).
# Apple Search Ads was renamed Apple Ads on 2025-04-14. The Apple Ads Platform API
# (1.0 Aug 2026, 1.1 Dec 2026) supersedes the Campaign Management API v5, which
# Apple sunsets on 2027-01-26.
# Auth: client-secret JWT signed ES256 with the API user's EC P-256 key
#       (openssl ecparam -genkey -name prime256v1) → bearer token from
#       appleid.apple.com/auth/oauth2/token (scope searchadsorg). Each token binds
#       to one org; requests are scoped with `X-AP-Context: adAccountId=<id>`.
# Docs: https://developer.apple.com/documentation/apple-ads-platform-api
#       https://developer.apple.com/documentation/apple-ads-platform-api/implementing-oauth-for-the-apple-ads-platform-api
#
# Exports:
#   platform_state [ad-account-id]
#   platform_pixel_signals      (Apple has no JS pixel — emits an iOS app marker variant)

ADSSEC_APPLE_API_BASE="${ADSSEC_APPLE_API_BASE:-https://api.ads.apple.com/v1}"
ADSSEC_APPLE_AUTH_URL="${ADSSEC_APPLE_AUTH_URL:-https://appleid.apple.com/auth/oauth2/token}"

# base64url encode (no padding).
_apple_b64url() {
  openssl base64 -A 2>/dev/null | tr '+/' '-_' | tr -d '='
}

# Build the client-secret JWT (ES256). Echoes the JWT on stdout.
_apple_client_secret_jwt() {
  local key_path="$1" team_id="$2" client_id="$3" key_id="$4"
  local now exp header payload header_b64 payload_b64 signing_input sig

  now="$(date +%s)"
  exp=$((now + 3600))   # Apple allows up to 180 days; a 1h secret per run is enough.

  header="$(jq -nc --arg kid "$key_id" '{alg:"ES256", kid:$kid, typ:"JWT"}')"
  payload="$(jq -nc --arg iss "$team_id" --arg sub "$client_id" --arg aud "https://appleid.apple.com" --argjson iat "$now" --argjson exp "$exp" '{iss:$iss, iat:$iat, exp:$exp, aud:$aud, sub:$sub}')"
  header_b64="$(printf '%s' "$header"  | _apple_b64url)"
  payload_b64="$(printf '%s' "$payload" | _apple_b64url)"
  signing_input="${header_b64}.${payload_b64}"

  # ES256 produces a DER signature; JWT spec requires raw R||S of 64 bytes.
  local der
  der="$(printf '%s' "$signing_input" | openssl dgst -sha256 -sign "$key_path" 2>/dev/null | openssl base64 -A 2>/dev/null)"
  if [[ -z "$der" ]]; then return 1; fi

  # Convert DER ECDSA signature → raw R||S.
  # asn1parse, parse INTEGERs.
  local r s rs
  rs="$(printf '%s' "$der" | openssl base64 -d -A 2>/dev/null \
    | openssl asn1parse -inform DER 2>/dev/null \
    | awk -F: '/INTEGER/ {print $NF}')"
  r="$(awk 'NR==1' <<<"$rs")"
  s="$(awk 'NR==2' <<<"$rs")"
  # Pad each to 32 bytes (64 hex chars), trim leading zeros if oversized.
  r="$(printf '%s' "$r" | sed 's/^00//' | awk '{ while(length($0)<64) $0="0"$0; print }')"
  s="$(printf '%s' "$s" | sed 's/^00//' | awk '{ while(length($0)<64) $0="0"$0; print }')"
  sig="$(printf '%s%s' "$r" "$s" | xxd -r -p 2>/dev/null | _apple_b64url)"

  printf '%s.%s\n' "$signing_input" "$sig"
}

# Exchange client_secret JWT for an access token. Echoes access_token.
_apple_access_token() {
  local client_secret="$1" client_id="$2"
  local body
  body=$(curl -sS -X POST "$ADSSEC_APPLE_AUTH_URL" \
    -H "Host: appleid.apple.com" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    --data-urlencode "client_id=${client_id}" \
    --data-urlencode "client_secret=${client_secret}" \
    --data-urlencode "grant_type=client_credentials" \
    --data-urlencode "scope=searchadsorg" 2>/dev/null)
  printf '%s\n' "$body" | jq -r '.access_token // empty' 2>/dev/null
}

# _apple_http <method> <url> <token> [ad-account-id] [json-body]
_apple_http() {
  local method="$1" url="$2" tok="$3" acct="${4:-}" data="${5:-}"
  local tmp; tmp="$(mktemp)"
  local code
  local -a hdrs=(-H "Authorization: Bearer ${tok}" -H "Accept: application/json")
  [[ -n "$acct" ]] && hdrs+=(-H "X-AP-Context: adAccountId=${acct}")
  if [[ "$method" == "POST" ]]; then
    code=$(curl -sS -o "$tmp" -w '%{http_code}' -X POST "${hdrs[@]}" \
      -H "Content-Type: application/json" --data "${data:-{\}}" "$url" 2>/dev/null || echo "000")
  else
    code=$(curl -sS -o "$tmp" -w '%{http_code}' "${hdrs[@]}" "$url" 2>/dev/null || echo "000")
  fi
  local resp; resp="$(cat "$tmp")"
  rm -f "$tmp"
  printf '%s\n%s\n' "$code" "$resp"
}

_apple_locked() {
  local ts="$1" reason="$2" remediation="$3"
  jq -n --arg ts "$ts" --arg r "$reason" --arg m "$remediation" '{
    schema: "adssec.state-platform.apple",
    schema_version: 2,
    generated_at: $ts,
    tool: "state-platform",
    platform: "apple",
    locked: "apple-api",
    reason: $r,
    remediation: $m,
    env_required: ["APPLE_ADS_PRIVATE_KEY","APPLE_ADS_CLIENT_ID","APPLE_ADS_TEAM_ID","APPLE_ADS_KEY_ID"],
    env_optional: ["APPLE_ADS_AD_ACCOUNT_ID"]
  }'
}

platform_state() {
  local acct_id="${1:-${APPLE_ADS_AD_ACCOUNT_ID:-}}"
  local ts; ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  if [[ -z "${APPLE_ADS_PRIVATE_KEY:-}" || -z "${APPLE_ADS_CLIENT_ID:-}" \
     || -z "${APPLE_ADS_TEAM_ID:-}" || -z "${APPLE_ADS_KEY_ID:-}" ]]; then
    local hint="Export APPLE_ADS_PRIVATE_KEY (path to the EC P-256 PEM you generated), APPLE_ADS_CLIENT_ID, APPLE_ADS_TEAM_ID and APPLE_ADS_KEY_ID — clientId and teamId are separate values on Apple Ads → Account Settings → API. APPLE_ADS_AD_ACCOUNT_ID is optional (discovered from /v1/acls when the token reaches one account). See https://developer.apple.com/documentation/apple-ads-platform-api/implementing-oauth-for-the-apple-ads-platform-api"
    if [[ -n "${APPLE_SEARCH_ADS_PRIVATE_KEY:-}${APPLE_SEARCH_ADS_TEAM_ID:-}" ]]; then
      hint="APPLE_SEARCH_ADS_* belongs to the Campaign Management API v5, which Apple sunsets 2027-01-26. ${hint}"
    fi
    _apple_locked "$ts" "Apple Ads Platform API auth env not configured." "$hint"
    return 0
  fi

  if [[ ! -r "$APPLE_ADS_PRIVATE_KEY" ]]; then
    _apple_locked "$ts" "Private key not readable at ${APPLE_ADS_PRIVATE_KEY}" "Verify the path to the PEM private key is correct and readable."
    return 0
  fi

  if ! command -v openssl >/dev/null 2>&1 || ! command -v xxd >/dev/null 2>&1; then
    _apple_locked "$ts" "openssl and xxd are required for ES256 JWT signing; one or both missing." "Install openssl and xxd (vim-common on Debian/Ubuntu)."
    return 0
  fi

  # JWT: iss = teamId, sub = clientId; the token request's client_id = clientId.
  local jwt access
  jwt="$(_apple_client_secret_jwt "$APPLE_ADS_PRIVATE_KEY" "$APPLE_ADS_TEAM_ID" "$APPLE_ADS_CLIENT_ID" "$APPLE_ADS_KEY_ID")"
  if [[ -z "$jwt" ]]; then
    _apple_locked "$ts" "Failed to sign client_secret JWT (ES256)." "Verify the PEM is an EC P-256 private key and APPLE_ADS_KEY_ID matches the public key uploaded in Apple Ads."
    return 0
  fi

  access="$(_apple_access_token "$jwt" "$APPLE_ADS_CLIENT_ID")"
  if [[ -z "$access" ]]; then
    _apple_locked "$ts" "Apple OAuth2 token exchange returned no access_token." "Verify APPLE_ADS_CLIENT_ID / APPLE_ADS_TEAM_ID (separate values), that the API user was invited with API permissions, and that the uploaded public key matches the private key."
    return 0
  fi

  # Which ad accounts can this token reach? (GET /v1/acls needs no X-AP-Context.)
  local acl_resp accounts
  acl_resp="$(_apple_http GET "${ADSSEC_APPLE_API_BASE}/acls" "$access" | tail -n +2)"
  accounts="$(jq '[(.result.acls // [])[] | {id: .adAccount.id, name: .adAccount.name, org_id: .adAccount.orgId, roles}]' <<<"$acl_resp" 2>/dev/null || printf '[]')"
  if [[ -z "$acct_id" ]]; then
    if [[ "$(jq 'length' <<<"$accounts")" == "1" ]]; then
      acct_id="$(jq -r '.[0].id' <<<"$accounts")"
    else
      jq -n --arg ts "$ts" --argjson accounts "$accounts" '{
        schema: "adssec.state-platform.apple",
        schema_version: 2,
        generated_at: $ts,
        tool: "state-platform",
        platform: "apple",
        account: null,
        ad_accounts: $accounts,
        remediation: "The token reaches zero or several ad accounts. Re-run as: state platform apple <ad-account-id>, or export APPLE_ADS_AD_ACCOUNT_ID."
      }'
      return 0
    fi
  fi

  # Reads are POST /v1/<entity>/query; an empty body returns all non-deleted entities.
  local camp_resp campaigns
  camp_resp="$(_apple_http POST "${ADSSEC_APPLE_API_BASE}/campaigns/query" "$access" "$acct_id" '{"pagination":{"offset":0,"pageSize":200}}' | tail -n +2)"
  campaigns="$(jq '[(.result // [])[] | {id, name, status, systemStatus, systemStatusReasons, billingEvent, paymentModel, adChannelType, supplySources, countriesOrRegions}]' <<<"$camp_resp" 2>/dev/null || printf '[]')"

  jq -n \
    --arg ts "$ts" \
    --arg acct "$acct_id" \
    --argjson accounts "$accounts" \
    --argjson campaigns "$campaigns" \
    '{
      schema: "adssec.state-platform.apple",
      schema_version: 2,
      generated_at: $ts,
      tool: "state-platform",
      platform: "apple",
      api: "Apple Ads Platform API v1",
      account: { ad_account_id: $acct },
      ad_accounts: $accounts,
      campaigns: $campaigns,
      conversion_goals: { note: "Apple Ads conversions are app-side: AdAttributionKit (iOS 17.4+) and SKAdNetwork postbacks to your server, plus the AdServices attribution token in-app. Configure conversion values and postback endpoints in the app; Apple Maps ads (US/CA) report in the Apple Ads UI." },
      attribution: { note: "AdAttributionKit supports conversion tags for overlapping windows, configurable attribution window and cooldown, re-engagement, and country codes in postbacks; SKAdNetwork 4 sends up to 3 postbacks (0-2 / 3-7 / 8-35 days)." },
      hint: "for full state, run: state platform apple full"
    }'
}

# Apple Ads has no JS pixel. Emit iOS-app markers instead.
platform_pixel_signals() {
  cat <<'JSON'
{
  "platform": "apple",
  "kind": "ios-app-marker",
  "patterns": {
    "smart_banner_meta": "<meta\\s+name=[\"']apple-itunes-app[\"']\\s+content=[\"']app-id=([0-9]+)",
    "aap_library": "aap\\.apple\\.com/[a-z0-9/_.-]+\\.js"
  },
  "consent_partner": false,
  "consent_method": "iOS App Tracking Transparency (ATT) prompt; SKAdNetwork postbacks are aggregate by design and do not require user consent. App-side privacy manifest (PrivacyInfo.xcprivacy) declares tracking domains."
}
JSON
}
