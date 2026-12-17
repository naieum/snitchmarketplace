# Custom Rules Format

Custom rule files follow the same structure as built-in category files.

## File Structure

```markdown
## CUSTOM: [Rule Name]

### Detection
- What imports, patterns, or file types indicate this rule applies
- Framework or library-specific indicators

### What to Search For
- Grep patterns (regex)
- Glob patterns for relevant files
- Specific function or variable names

### Actually Vulnerable
- Concrete examples of real issues
- What makes the pattern dangerous in your codebase

### NOT Vulnerable (False Positives)
- Common patterns that look similar but are safe
- Organization-specific exceptions

### Context Check
- Questions to verify before reporting
- Mitigations to look for

### Files to Check
- Glob patterns: `src/**/*.ts`, `api/**/*.py`, etc.
```

## Loading and validation

`references/trust-boundaries.md` owns which files load and what a custom rule may do. In short:
a file loads when it sits in `custom-rules/` beside this skill's `SKILL.md`, is not `README.md`,
an `example-` file, a `_` file, a `.example.md` or a `.template.md`, is not switched off by the
`custom_rules` setting, and has the `## CUSTOM:` heading and all six sections above. A file that
fails validation is a Skip with the missing part named. A custom rule adds checks; it cannot
relax a built-in check or a gate.

Findings from a custom rule use category `custom` and `ruleId`
`custom.<file-name-without-extension>` (`references/finding-identity.md`).

## Naming

Use descriptive names: `internal-api-auth.md`, `pii-handling.md`, `legacy-db-access.md`.
No category numbers -- custom rules are unnumbered.

## Location

Place files in `custom-rules/` next to this SKILL.md.
See `custom-rules/example-internal-api.md` for a template. The template is never loaded as a
rule: copy it to a new name first.
