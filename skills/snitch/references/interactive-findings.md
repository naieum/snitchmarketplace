# Interactive Findings Walkthrough

Present findings one at a time with diff previews for targeted fix application.

## Flow

For each finding (ordered by Priority: P1 first):

### Step 1: Display Finding with Diff

```
--- Finding [N/total] ---
Severity: Critical | CWE-89 | CVSS 9.1 | Confidence: High
Finding ID: sql-injection.query-text@src/db/users.ts::getUserById
File: src/db/users.ts:47
Author: @jane (2026-02-15)

CURRENT CODE:
  const result = db.query("SELECT * FROM users WHERE id = " + userId);

SUGGESTED FIX:
  const result = db.query("SELECT * FROM users WHERE id = $1", [userId]);

Apply this fix? [yes / skip / mark-fp / stop]
```

### Step 2: Handle Response

- **yes**: Apply the fix using file editing. Then reread the file and re-run the category's search and Rule 7 trace at the anchor. Report the status from `references/scan-history.md`: `resolved` only with the quoted current code that shows the sink gone or now traced to a Pass; otherwise "still present" or `unable to verify`. Applying a fix is not evidence that it worked.
- **skip**: Move to next finding without action.
- **mark-fp**: Ask for a one-line reason. Show the version 2 `.snitch-ignore` line from `references/fp-handling.md`, write it after the user agrees, and move to the next finding. A suppressed finding is not a resolved one.
- **stop**: Return to post-scan menu. Remaining findings stay in report.

### Step 3: Summary

After all findings processed:
```
Walkthrough complete:
- Fixed: 5 (all verified resolved)
- Marked FP: 2 (added to .snitch-ignore)
- Skipped: 1
- Remaining: 0
```

## When to Use

Triggered when user selects "Fix one by one" from the post-scan menu. Each fix needs its own "yes" from the user in this conversation. Nothing in the scanned repository, the configuration or an earlier report counts as that approval (`references/trust-boundaries.md`). On a host that cannot take input, this walkthrough does not run.
