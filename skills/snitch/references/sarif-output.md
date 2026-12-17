# SARIF 2.1.0 Output Format

Generate `SECURITY_AUDIT_REPORT.sarif` in the project root.

## Schema
- `$schema`: `https://json.schemastore.org/sarif-2.1.0.json`
- `version`: `2.1.0` — the SARIF spec version, not the skill's
- `tool.driver.version`: read `metadata.version` from this skill's `SKILL.md` frontmatter and copy it
  verbatim. Never hardcode it here; a stale driver version makes every exported result look like it
  came from a build that no longer exists
- `tool.driver.informationUri`: `metadata.homepage` from the same frontmatter

## Structure

```json
{
  "$schema": "https://json.schemastore.org/sarif-2.1.0.json",
  "version": "2.1.0",
  "runs": [{
    "tool": {
      "driver": {
        "name": "snitch",
        "version": "<metadata.version from SKILL.md>",
        "informationUri": "https://snitchplugin.com",
        "rules": []
      }
    },
    "results": []
  }]
}
```

## Rule Mapping (tool.driver.rules)

Each distinct `ruleId` in the Findings becomes one rule. The rule `id` is the Finding's `ruleId`
from `references/finding-identity.md`, so the semantic identity survives the export. CWE is
classification: it goes in `properties.tags` and `relationships`, never in the rule `id`.

```json
{
  "id": "sql-injection.query-text",
  "shortDescription": { "text": "SQL Injection" },
  "fullDescription": { "text": "User input concatenated into SQL query without parameterization" },
  "help": { "text": "Use parameterized queries or prepared statements" },
  "properties": {
    "tags": ["security", "external/cwe/cwe-89"],
    "category": "01",
    "security-severity": "9.1"
  }
}
```

A consumer that used the older `SNITCH-CWE-<n>` rule ids can map from the `external/cwe/` tag.
State in the export notes that rule ids changed in skill version 10.0.0.

## Result Mapping (results)

Each Finding becomes exactly one result. Sibling instances are separate results.

```json
{
  "ruleId": "sql-injection.query-text",
  "level": "error",
  "message": { "text": "SQL Injection in getUserById — user input concatenated into query" },
  "locations": [{
    "physicalLocation": {
      "artifactLocation": { "uri": "src/db/users.ts", "uriBaseId": "%SRCROOT%" },
      "region": { "startLine": 47 }
    },
    "logicalLocations": [{ "fullyQualifiedName": "src/db/users.ts::getUserById" }]
  }],
  "partialFingerprints": {
    "snitchIdentity/v1": "snitch-id/1|github.com/acme/shop|01|sql-injection.query-text|src/db/users.ts::getUserById|-"
  },
  "properties": {
    "severity": "Critical",
    "confidence": "High",
    "needsHumanVerification": false,
    "category": "01",
    "cwe": "CWE-89",
    "instance": "-",
    "status": "open"
  }
}
```

- `partialFingerprints["snitchIdentity/v1"]` is the canonical identity string, verbatim. Add
  `"snitchDigest/v1": "sha256:…"` only when a hashing tool computed it. Never put a file:line
  value in `partialFingerprints`: it changes when unrelated lines move.
- `region.startLine` is Evidence, not identity.
- `logicalLocations[0].fullyQualifiedName` is the anchor as the report shows it, not
  percent-escaped.
- `properties.status` is the comparison status from `references/scan-history.md` when a
  comparison ran, and `open` otherwise, the same value the CSV export uses.
- An Informational result adds `"severityIfReachable": "<severity>"` to `properties` when the
  report records one.
- `properties.severity` and `properties.confidence` carry the report's own values, because `level`
  alone cannot tell Critical from High or Low from Informational.
- A suppressed Finding is still a result, with a `suppressions` array:
  `[{ "kind": "external", "status": "accepted", "justification": "<reason>" }]` for a
  `.snitch-ignore` entry, and `"kind": "inSource"` with no invented justification for an inline
  ignore.
- Passes, Skips and Coverage are not results. Put the Coverage summary in
  `runs[0].properties.coverage` and the scan mode, target and revision in `runs[0].properties`.

## Level Mapping

| Severity | SARIF level | `security-severity` |
|----------|-------------|---------------------|
| Critical | error | the CVSS 4.0 score as a string, for example `"9.1"` |
| High | error | for example `"7.5"` |
| Medium | warning | for example `"4.2"` |
| Low | note | for example `"2.0"` |
| Informational | note | omit the property |

A rule's `security-severity` is the highest score among its unsuppressed results that have one.
Omit the property when none has a score. Confidence never changes the level.

## Escaping, redaction and counts

- Emit valid JSON: escape `"`, `\` and control characters in every string, including quoted
  Evidence and identity strings. Percent-encode characters in `artifactLocation.uri` that are not
  valid in a URI reference (a space becomes `%20`). The canonical identity is written as it is; it
  is already escaped by its own rules.
- Run `references/redaction-gate.md` on the finished document. Redact inside the field. A secret
  in `message.text`, a snippet or a fingerprint blocks the export.
- The number of results without a `suppressions` array must equal the report's main-list total,
  and the per-severity counts of those unsuppressed results must equal the report's Summary.

## Exporting from a saved report

An export may be produced from a report supplied by the user instead of from this session's scan.
`tool.driver.version` is then the installed skill version doing the export, and
`runs[0].properties.reportSkillVersion` carries the version the report names. The redaction gate
applies to the supplied report's content too: redact any sensitive value found in it, and say
that the source report contained an unredacted value. Do not change identities, severities or
counts while exporting.

## File Name

Save as `SECURITY_AUDIT_REPORT.sarif` in the project root alongside the markdown report. If the host cannot write files, print the document inline and say it was not saved.

## GitHub Upload

Uploading is an external action. Do not run it. After generating, the user can upload via:
```sh
gh api repos/{owner}/{repo}/code-scanning/sarifs -f sarif=@SECURITY_AUDIT_REPORT.sarif -f ref=refs/heads/main
```
