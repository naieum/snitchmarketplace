# Triage and suppressions

This file is the authority for triage, for the `.snitch-ignore` file and inline ignores, and
for migrating older suppression entries. Identity fields come from
`references/finding-identity.md`. The trust placed in these files comes from
`references/trust-boundaries.md`.

A suppression hides a Finding from the main list. It never turns a Finding into a Pass, never
marks it resolved, and never removes it from the report: suppressed Findings are counted and
listed under Suppressed.

## Triage flow

For each Finding, present:

```
Finding #1: [Title] — file:line
[short identity: ruleId@anchor#instance]
Severity: [level] | CWE: [id] | Confidence: [level]

[1] Confirmed — this is a real issue
[2] False positive — not actually vulnerable
[3] Accepted risk — known issue, will not fix now
[4] Skip — decide later
```

- **False positive:** ask for a one-line reason, then add an entry with status
  `false-positive`.
- **Accepted risk:** ask for a one-line reason and the approver, then add an entry with status
  `accepted-risk`.
- **Confirmed** and **Skip** write nothing.

Writing `.snitch-ignore` changes a user file. Show the exact line first and write it only
after the user agrees. If the host cannot write files, print the line for the user to add.

## `.snitch-ignore` format (version 2)

The file lives at the target root (`references/finding-identity.md`). Blank lines and lines that
start with `#` are ignored. An entry whose first field starts with `snitch-id/` is a version 2
entry; any other entry is a legacy entry, and one file may hold both. A version 2 entry is one
line of fields separated by two or more spaces or a tab:

```
<canonical identity>  <CWE>  <status>  "<reason>"  @<approver>  at:<path>:<line>  quote:"<evidence>"
```

| Field | Rule |
|---|---|
| canonical identity | The full string from `references/finding-identity.md`. It contains no whitespace. |
| CWE | `CWE-<number>`. Classification only, never used alone for matching. |
| status | `false-positive` or `accepted-risk`. |
| reason | Free text in double quotes. Write an inner double quote as `\"`. |
| approver | The person who made the decision. Never invent one. |
| `at:` | The file and line of the Evidence when the entry was written. A hint for the reader, not part of matching. |
| `quote:` | One line of code from the Evidence, trimmed, redacted per Rule 5, in double quotes: the line where the untrusted value enters the sink argument, or the line that sets the deciding option. For siblings, each entry quotes its own sibling's line; when both enter on one line the quotes are equal and the instance tells them apart. Used for the Evidence check. |

Example:

```
# snitch-ignore/2
snitch-id/1|github.com/acme/shop|03|hardcoded-secrets.api-key|src/config.ts::stripeTestKey|-  CWE-798  false-positive  "test key, not production"  @jane  at:src/config.ts:12  quote:"const stripeTestKey = \"sk_test_XXXXXXXXXXXX\";"
```

## Applying suppressions during a scan

Scan every selected surface as if no suppression existed. Then, for each Finding:

1. **Exact identity match with an entry, and the current Evidence equals the entry's quote**
   (compare after redaction and trimming): the Finding is suppressed. List it under
   Suppressed with its status, reason and approver, and nowhere else: an entry that was applied
   is not also listed under `suppression needs review`.
2. **Exact identity match, the quoted code differs** in anything but whitespace: the code at
   the anchor changed. Do not suppress, even when the edit looks cosmetic. Report the Finding in
   the main list and note `suppression needs review: evidence changed`.
3. **Near match** with an entry that step 1 did not apply (as defined in
   `references/finding-identity.md`, including moved code): do not suppress. Report the Finding
   and list the entry under `suppression needs review`, naming the Finding it may relate to. An
   entry that step 1 applied to its own Finding is used up: it is not listed again for a
   sibling, and the sibling is reported as an ordinary Finding.
4. **Entry with no Finding this run:** an entry already named in step 3 as a possible move is
   listed there only. Otherwise, if the entry's file was scanned, or the file no longer exists
   and its directory was in scope, list the entry as `stale suppression`. If its file exists
   and was not scanned, list it as `not reassessed`. Never delete an entry on your own.

A line that moves without the code changing still matches in step 1, because the identity has
no line number and the quote has none.

## Inline ignores

Two source annotations are supported:

- `snitch-ignore-next-line CWE-<number>` in a comment suppresses a Finding with that CWE
  whose Evidence is on the next line.
- `snitch-ignore-file` in a comment within the first ten lines of a file suppresses every
  Finding in that file, including Findings from custom rules. Lower in the file it has no effect
  and is reported as misplaced.

An inline ignore is text inside the scan target, so it gets the limited trust that
`references/trust-boundaries.md` gives to supported settings: it can move a Finding to
Suppressed and nothing more. Scan the code anyway, list each Finding it suppressed with its
severity, and name the annotation's file and line. An inline ignore records no decision, so its
suppression status is `inline-ignore`, its reason is any text that follows the annotation in the
same comment, and its approver is `not recorded`. Never invent a reason or an approver. An inline
ignore that hides a Critical or High Finding is called out on the Scope reductions line of the
report Summary.

## Legacy entries (version 1)

Older files hold entries keyed on file and line:

```
src/legacy/api.ts:47  CWE-89  accepted-risk  "removal in Q2"  @john
```

Read them. Do not rewrite or delete them. For each legacy entry, look at this run's Findings
in the same file with the same CWE, and count those whose Evidence is on the entry's line:

| Situation | Result |
|---|---|
| Exactly one Finding on the entry's line | Suppress that Finding for this run. Other Findings in the file are unaffected. Propose a version 2 entry that keeps the reason, approver and status. |
| More than one Finding on the entry's line | Ambiguous. Do not suppress. Each sibling needs its own decision. |
| None on the entry's line, one or more elsewhere in the file | Ambiguous. Do not suppress. List under `suppression needs review` with the candidates. |
| No such Finding in the file, and the file was scanned | `stale suppression`. |
| The file was not scanned or cannot be read | `not reassessed`. |

**Migration.** Print each proposed version 2 line in the report's Suppressed section under
`Proposed migrations`. Offer to write them once the report is shown. On a host that cannot take
input, the printed proposals are the whole of it: write nothing. With the user's agreement, append the
version 2 entry below the legacy line and turn the legacy line into a comment that starts
`# migrated:`. Keep the original text after that prefix. Never migrate an ambiguous entry
without a decision from the user on each candidate. If the user declines, leave the file as
it is; legacy entries keep working by the table above.

## Scan quality summary

After triage, report counts that this session actually produced:

```
## Scan quality
- Findings this scan: 12
- Suppressed: 3 (2 false-positive, 1 accepted-risk)
- Suppressions needing review: 1
- Triaged this session: 9 (7 confirmed, 2 false positive)
```

Give a false-positive rate only as the fraction of Findings triaged in this session, with
both numbers shown. It describes this triage, not the scanner's accuracy.

## Forbidden

- Skipping the scan of a surface because a suppression covers it.
- Counting a suppressed Finding as a Pass, as resolved, or leaving it out of the report.
- Carrying a suppression across changed Evidence, a near match or an ambiguous legacy entry
  without review.
- Editing or deleting `.snitch-ignore` entries without the user's agreement.
- An approver or reason the user did not give.
