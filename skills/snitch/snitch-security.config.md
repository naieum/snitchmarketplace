# Snitch Configuration

# Branding — when tool_name is set, apply references/white-label.md
tool_name: Snitch
report_title: Security Audit Report
footer_text: Scanned by Snitch

# Precedence, aliases and what a setting may change: references/trust-boundaries.md.
# No setting disables redaction, approves fixes or starts external actions.

# Stable project identifier for finding identity. Default: the git origin remote, else the folder name.
# target_id: github.com/your-org/your-repo

# Confidence threshold: low (default) | medium | high
# Findings below it move to Needs Review and are still counted. Unset keeps every Finding in the main list.
# min_confidence: low

# Custom rules in custom-rules/: on (default) | off | [file-a.md, file-b.md]
# custom_rules: on

# Ticketing integration
# Configure your ticketing system below. If no API key is available,
# Snitch generates findings-tickets.json for manual import.
# ticketing_system: jira
# ticketing_project: SEC
# ticketing_labels: [security, snitch]

# LLM-as-grader meta-evaluation — full spec: references/grader.md.
# The redaction hard-fail gate (Rule 5) always runs, regardless of `enabled`.
grader:
  enabled: true                            # master toggle for the 5-criteria scoring pass
  pass_threshold: 8                        # findings need >= this score to pass (max 10)
  compliance_pass_threshold: 9             # stricter bar for Type: compliance categories
  rewrite_failures: true                   # auto-rewrite findings below threshold, then re-grade
  fail_severity_threshold: low             # findings at this severity or below skip the grader
  auto_skip_scan_modes: [quick, diff]        # modes that skip grading by default even when enabled
  required_scan_modes: [compliance, full, ultra]  # modes that always grade, even with auto_skip or enabled: false
