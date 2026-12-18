# Repository guidance and standards

## A. Existing code (brownfield)

Read active package manifests, entry points, contributor docs, automation and nearby tests. Sample recent history for conventions when available. Compare instructions with commands that actually run. Start in the requested package and trace workspace dependencies. Avoid inferring the whole repo from the root manifest.

## B. New project (greenfield)

Read the supplied spec first. Ask only for missing decisions that affect setup, such as runtime, target platform and how the first feature should be checked. Leave unresolved product decisions open. Mark agreed plans with `<!-- INTENDED -->` and label untested commands as planned. Omit invented commands. If nothing runs yet, give a concrete first verification step and mark execution Skip until the scaffold exists.

## C. Scaffold only (thin-greenfield)

Infer tooling from generated files. Check whether a starter test exercises real behavior. Ask for the first meaningful success condition. Treat the scaffold's commands as candidates and keep planned behavior separate from observed results.

## D. Reconcile instructions in any mode

Inspect applicable parent, root, nested and host-specific files, imports and overrides. For each intended section classify realized, diverged or dropped. Replace realized plans with verified essentials, show differences for a decision and remove obsolete plans only with agreement. Preserve valid host additions. Different wording alone is no Finding.

Keep durable instructions short. Include the working directory, the actual check command, what success looks like and non-obvious constraints with reasons. Remove stale duplication in the proposed diff. Put long setup steps in existing contributor docs, repeated procedures in an optional skill and mechanical rules in tooling where useful. Skip obvious directory tours and personal preferences. Use `template agents-md` or `template claude-md` as optional starting points.

## E. Coding standards

Use `bash "$tool" standards` or inspect lint, format, type and test configs, scripts, commit hooks, agent hooks and CI directly. The legacy `defined`, `gates` and `gaps` fields are presence signals. For each relevant layer show the real command, files selected, trigger, activation, failure propagation and Evidence. Check for echo-only scripts, skipped paths, ignored errors, `|| true` and `continue-on-error`. A tracked hook may require local activation.

Keep enforced and advisory rules distinct. Call a rule enforced only at the point where a violation demonstrably blocks progress. Show both a passing case and a controlled failing case in an authorized disposable context for new gates. Keep untested proposals unverified. A manually runnable check is useful even without enforcement. Never suppress a failure to get a Pass.

Offer the smallest useful change, such as reusing a fast check on changed files or adding a missing config when requested. Keep stricter existing checks intact. Explain where each check runs and its latency. Use `template standards-claude-md` for either host when useful. CI, merge requirements and agent hooks are separate choices.
