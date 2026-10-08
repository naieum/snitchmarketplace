# White-Label Configuration

When `snitch-security.config.md` contains a `tool_name` field, override branding in all output.

## Config Fields

| Field | Default | Effect |
|-------|---------|--------|
| `tool_name` | Snitch | Replaces "Snitch" in all output text |
| `report_title` | Security Audit Report | Report header |
| `footer_text` | Scanned by Snitch | Report footer |

## What Gets Overridden

- Report title header
- Report footer line
- Scan progress messages (e.g., "[tool_name]: scanning...")
- Post-scan "Done" message
- SARIF tool.driver.name field

## What Does NOT Change

- Category file content (references patterns, not tool name)
- SKILL.md internal instructions
- CWE/OWASP/CVSS references
- File names (SECURITY_AUDIT_REPORT.md stays the same)
