# Make the checkout usable

## Trace the actual path

Use the root inventory as a starting point. Repeat at relevant package roots and inspect workspace configuration, contributor docs and CI for paths the tool misses. Manually inspect these same signals if the tool is unavailable. Never print environment contents.

| Question | Evidence to reconcile | Action when needed |
|---|---|---|
| Which runtime and package manager? | Runtime pins, manifest constraints, lockfiles, workspace root and CI versions | Choose the project's supported version and locked install. Resolve conflicting active lockfiles before installing. |
| What must exist first? | Setup scripts, OS dependencies, examples of variable names, service definitions, migrations and seed commands | Use local test values and isolated services. Document how to supply missing inputs. Stop affected steps if a target could be live or shared. |
| How does it start? | Existing task runner, directory, ports, readiness signal and shutdown command | Reuse the dev command. Wait for a real response with a timeout. For libraries or CLIs use a representative invocation instead. |
| How do we know it works? | Actual test selection, expected behavior, type checks, build and UI flows | Choose the fastest meaningful check and name any broader checks needed before handoff. |

Prefer an existing task runner or documented command. If setup requires several manual steps, propose a small repo-native setup task and a separate verification task. Adapt to the target OS and shell. Use paths relative to the project, fail on errors, support reruns, keep generated state out of version control and avoid global installs. Never replace a lockfile to make installation pass.

For example, in an npm repo with a matching package-lock and an existing test script, use `npm ci` in a fresh checkout and `npm test` for verification after reviewing lifecycle scripts. Avoid running a clean install on every edit. For services, start only missing dependencies, wait for readiness, run checks, preserve their exit status and stop only resources this run owns, including on failure.

## Choose where to run

- **Existing checkout.** Inspect local versions and missing prerequisites. Apply the selected setup. Run the actual command from the documented directory. Preserve existing work and report baseline failures separately.
- **Fresh checkout or worktree.** When selected, use a disposable clean copy of the intended revision, including approved setup changes. Identify uncommitted inputs separately. Check for missing ignored files, shared ports, caches and databases. Run setup twice to check repeatability, then verify without borrowing the original dependency tree. Clean up only disposable resources you created. Report which revision and changes were exercised.
- **Remote environment.** Use the provider's supported setup and refresh steps. Map runtime, working directory, dependencies, service availability, variable names and required destinations to the actual runner. Distinguish setup-time access from runtime access. Keep values in the provider's approved settings. Confirm remote execution before claiming success, including a cold run and a reused environment when caching matters. If access is missing, deliver the approved repository steps and list remaining settings with a smoke check.

## Demonstrate the result

Inspect commands and transitive scripts before execution. Run within the agreed scope. For UI work use existing browser tests or available browser tools to exercise a named interaction and compare the rendered result with the expected state. Avoid installing a second browser integration when one works. A screenshot alone cannot establish that saving or navigation worked.

For a new gate use a disposable known failure and a passing control. Check the actual trigger, selected files and final exit status. Without permission to run, or if a service is unavailable, document the exact remaining check as Skip. Never convert a skipped test suite into a Pass.

## Report observed output

Read the command's exit status separately from the host's tool-completed indicator. Quote the actual result beside the expected result. If the host hides status from the model, use an approved shell wrapper that prints and preserves it. For example, for a reviewed Bash script:

```bash
verify_rc=0
bash verify.sh || verify_rc=$?
printf 'verification exit=%s\n' "$verify_rc"
exit "$verify_rc"
```

If status is unavailable or the output disagrees with the expectation, withhold a Pass. Never substitute an expected value for a measurement.
