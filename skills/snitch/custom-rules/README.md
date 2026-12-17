# Custom Rules

Add organization-specific security rules here. A valid rule file in this directory is loaded after the built-in categories during a scan. This README and files whose names start with `example-` or `_`, or end in `.example.md` or `.template.md`, are never loaded, so a fresh install runs no custom rule.

## Quick Start

1. Copy `example-internal-api.md` to a new file (e.g., `my-rule.md`)
2. Edit the sections to match your organization's patterns
3. Run a scan. The report lists the custom rules it loaded and any it skipped as invalid.

To switch custom rules off, set `custom_rules: off` in `snitch-security.config.md`. To load only some, set `custom_rules: [my-rule.md]`.

## Format

See `references/custom-rules-format.md` in the skill directory for the full specification.

Each file should include:
- **Detection**: How to identify if this rule applies
- **What to Search For**: Grep/glob patterns
- **Actually Vulnerable**: Real issue examples
- **NOT Vulnerable**: Known false positives
- **Context Check**: Verification questions
- **Files to Check**: Relevant file patterns

## Naming

Use descriptive names: `internal-api-auth.md`, `pii-handling.md`, etc.
No numbering needed.
