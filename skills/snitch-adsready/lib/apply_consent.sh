# lib/apply_consent.sh — proposes the Consent Mode v2 starter snippet.
# Reads templates/consent-mode-v2.starter.html (region-scoped default-deny,
# url_passthrough, and commented per-platform consent defaults for Meta, UET,
# TikTok, Pinterest and OpenAI) and emits it as a proposed new file.
#
# Idempotent: no-ops with [OK] when the cwd already has a gtag('consent', ...) /
# gtag("consent", ...) call in any HTML / JS / TS source file, or when `detect`
# reports a CMP in consent_libs[] (most CMPs inject Consent Mode themselves, so a
# second default would be a duplicate). Platform arguments are accepted for CLI
# symmetry with the other fix areas and ignored: the snippet is the same for all.
#
# Exports: apply_consent [platform...]

# Detect an existing Consent Mode call in cwd source (either quote style).
_apply_consent_already_present() {
  if grep -r -E -q "gtag\\([[:space:]]*[\"']consent[\"']" \
    --include='*.html' --include='*.htm' \
    --include='*.ts' --include='*.tsx' --include='*.js' --include='*.jsx' \
    --include='*.mjs' --include='*.cjs' --include='*.vue' --include='*.svelte' --include='*.astro' \
    --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.next \
    --exclude-dir=dist --exclude-dir=build --exclude-dir=out \
    . 2>/dev/null; then
    return 0
  fi
  return 1
}

# Echo the detected CMP names (comma-separated), empty when none.
_apply_consent_detected_cmps() {
  if ! declare -f _det_consent_libs >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    . "$LIB_DIR/detect.sh"
  fi
  _det_consent_libs 2>/dev/null | jq -r 'if type == "array" then join(",") else "" end' 2>/dev/null
}

apply_consent() {
  log_section "apply consent-mode"

  if _apply_consent_already_present; then
    log_ok "consent" "apply" "Consent Mode v2 default call already present in this project. No changes."
    return 0
  fi

  local cmps; cmps="$(_apply_consent_detected_cmps)"
  if [[ -n "$cmps" ]]; then
    log_ok "consent" "apply" "CMP detected (${cmps}); no default snippet proposed — it would duplicate the CMP's own Consent Mode call. Verify in the CMP's settings that Consent Mode v2 (all four signals) is enabled, and wire the non-Google pixels' consent calls per references/04-consent-and-cmp.md."
    return 0
  fi

  local tpl="${TPL_DIR}/consent-mode-v2.starter.html"
  if [[ ! -f "$tpl" ]]; then
    log_fail "consent" "template" "consent-mode-v2 starter template missing at ${tpl}. Reinstall the skill — the templates/ directory beside ads-ready.sh is incomplete."
    return 4
  fi

  local rel_path="src/components/consent-mode.html"
  log_info "Consent Mode v2 not detected; proposing a starter snippet."
  log_info "Apply via Edit/Write after the user agrees. Insert the snippet BEFORE any pixel script."

  printf '\n=== FILE: %s ===\n' "$rel_path"
  printf '=== DIFF ===\n'
  printf '(new file)\n'
  printf '=== CONTENT ===\n'
  cat "$tpl"
  printf '\n=== END ===\n'

  log_warn "consent" "apply" "Proposed Consent Mode v2 snippet for ${rel_path}. User confirmation required before write."
}
