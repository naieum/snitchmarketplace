# White-Label Configuration

When `snitch-security.config.md` sets `tool_name`, `report_title` or `footer_text`, apply each one that is set. The three keys work independently (`references/trust-boundaries.md`), and the skill version always stays in the footer.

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
