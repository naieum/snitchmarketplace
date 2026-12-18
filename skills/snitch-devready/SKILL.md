---
name: snitch-devready
description: "Can a coding agent open this repo, run it and check its work? Set up or review the development environment for any agent, including Claude Code, Codex and OpenCode. Use for new or existing repos, agent instructions, fresh checkouts, worktree or cloud setup, coding standards, verification hooks, optional CI and parallel work, or choosing project skills, plugins and MCP servers. Do NOT use for security audits (use snitch-security), product decisions (use snitch-blueprint), or building the app."
license: MIT with Commons Clause
compatibility: Works with repository access and Markdown. Optional read-only tools use Bash and jq. Git adds history and the Claude CLI adds Claude plugin cost data.
metadata:
  author: Snitch
  version: 0.8.1
  homepage: https://snitchplugin.com
---

# Snitch DevReady

Give the team a repeatable way to open a checkout, run the project and tell whether a change works. Start with the smallest setup that supports the actual task. Someone pairing locally and someone handing off a long run can use the same commands.

## 1. Establish scope

- Honor the requested scope. An audit or proposal ends with Evidence and proposed diffs. No writes, installs, service starts or project script execution. A narrow request such as reviewing extensions needs no product interview.
- Identify the working directory, relevant packages, existing instructions and target agents. The agent running this skill may be setting up another one. Files suggest past use. Ask only if the answer would change the plan.
- If unclear ask together, in plain language, which agents the team uses, where work must run (current checkout, new worktree, remote environment), and what result the user needs to see before accepting a change. Reuse answers already given. Default to one local session with the user reviewing results.

## 2. Inspect without changing the project

Resolve `devready.sh` beside this SKILL.md from the loaded skill location. In the examples, set `tool` to that absolute path and stay in the **target repo**. Never assume a host variable or run a same-named project file.

```bash
bash "$tool" doctor
bash "$tool" detect
bash "$tool" environment
bash "$tool" standards
```

Use only the relevant inventories. With no shell, Bash, jq or accessible helper, inspect the same files directly using the references below. Never require installing a dependency just to classify a repo. If files are inaccessible, request the missing paths or excerpts and mark affected checks Skip.

- Read `references/30-recipes.md` for repo mode, context, standards and reconciliation. Check the detector's mode against actual code, especially in monorepos. Record conflicting evidence.
- For environment setup or review read `references/environment.md`. Trace setup, run and verification from the repo. File presence proves only presence.
- For host selection, native integrations or optional workflows read `references/hosts.md`. For a Claude extension review also read `references/claude-extensions.md`. Never run a Claude inventory on behalf of another host.

## 3. Agree on changes

Show a compact plan with one row per relevant change. Name the problem, proposed file or action, who it affects, how to check it and how to undo it. Separate shared files from personal settings and remote changes. Explain any installation, network use, ongoing cost or background process. Include a keep or skip choice where useful. Omit unrelated features.

Before proposing edits, compare the absolute paths reported by the file tools with the intended checkout and the shell's physical working directory when available. Resolve symlinks and distinguish linked worktrees. If the roots disagree, stop, select the intended project explicitly and re-read the target before proceeding. Never rely on a relative filename alone.

Show proposed diffs and get confirmation before writing. One approval can cover the whole selected plan. Honor prior explicit approvals within their scope. A request for setup alone does not authorize publishing, changing remote policy, launching workers or committing. Never expand permissions, weaken checks or expose secret values. Security audits belong to snitch-security. Leave product code, app scaffolding and product tests to the implementation task.

## 4. Set up and demonstrate

Apply approved changes with available editing tools. Merge existing files, preserve unrelated edits and local overrides, resolve placeholders and avoid duplicate sections. Reuse the project's tooling. Make the approved environment usable, including running reviewed setup steps and checks when authorized. Run setup and verification as separate commands so each result is visible. If a compound command is denied, respect the restriction and check which individual operations are explicitly allowed before marking them Skip. If an integration is unavailable, implement the shared path and give the precise remaining host step.

Report what changed, which agent and environment were actually tested, how to run and verify work, and what still needs the user. For each check give a Finding with Evidence, Risk and Fix, a Pass with Evidence, or a Skip with reason and unblock step. Cite file:line and exact safe snippets, name sweeps for absence claims, and include command, directory, result and exit status for executions. Separate planned, configured and observed behavior. A local Pass cannot prove a clean checkout, a remote run or another agent's behavior.

Rerun the relevant inventories and compare with the plan. On repeat runs propose only real gaps. A working setup can end with no changes.
