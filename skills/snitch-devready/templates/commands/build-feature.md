---
description: Build a feature test-first / check-first, then iterate until it passes
argument-hint: "<feature description>"
---

# Build a feature (feedback-loop first)

Feature: **$ARGUMENTS**

Establish the check BEFORE the implementation — use the project verification instructions:

1. Define the success check first:
   - Logic/back-end → write a **failing test**.
   - UI → state the visual/behavioral expectation (and screenshot the current state
     with an available browser tool).
2. Implement the smallest change to satisfy it.
3. Run the check (tests or screenshot-compare). If it fails, iterate — repeat 2–3
   times rather than guessing.
4. Only consider it done when the check passes. Report the result. Publish only when explicitly requested.
