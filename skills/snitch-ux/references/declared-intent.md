# Declared intent

> Gate first: `ethics-gate.md`.

Standalone excerpt of the family's shared Declared intent contract. The workspace inputs remain read-only.

**Declared intent**:
A workspace's own recorded decisions, which a skill reads, never writes, so it grades or drafts
against what the project already chose instead of against generic best practice. Four rules,
family-wide:
1. **What is read.** `BLUEPRINT.md` at the workspace root, and only its *Audience & wedge*,
   *Conversion action*, *Claim inventory*, and *Constraints* sections; every line in them is typed
   `Fact` / `Decision` / `Default` / `Open`, and the `Decision` lines are the declared intent. Plus
   `marketing/positioning.md`, and only its "who it's for / not for" and "claims we never make"
   sections.
2. **Decision tension.** A best-practice fix that would contradict a recorded `Decision` is a
   **Finding** whose Evidence cites `BLUEPRINT.md:line` beside the surface evidence, whose severity
   is **capped at Medium**, and whose Fix is "revisit the decision or accept the trade-off".
3. **Unsupported claim.** A claim on the audited surface that is absent from the *Claim inventory*,
   or matches "claims we never make", is a **Finding** citing both the surface evidence and the
   declared-intent line. Not capped.
4. **Absent files.** Neither file present is a **Skip** with that reason; never interview the user
   for the contents; the skills that produce those files own that interview.


A gate outranks a recorded Decision.
