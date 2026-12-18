# Recipe F — Claude Code extensions

Use only for a requested project extension review. Check effective settings against the installed version. Treat the listing budget as a heuristic. With no inventory tool, inspect available host listings and leave unavailable costs unknown.

**Not a duplicate of `/doctor`.** Claude Code's `/doctor` audits the *user's machine* from
*their usage history* — personal hygiene across every project. This recipe audits *this
repo* against *what the repo is* and writes the answer into the repo. When the user's real
problem is "my whole setup is bloated everywhere", point them at `/doctor` and stop; when
it is "this project doesn't need most of this", that is Recipe F. Say which one you are
doing.

1. **Inventory the surface:**
   ```bash
   bash "$tool" extensions            # add --no-cli to skip the `claude` subprocess
   ```
   Emits `.skills` (each with scope, `user_invoked`, and an estimated listing cost),
   `.plugins` (effective on/off per plugin *and which settings source decided it*),
   `.mcp.servers` (by scope, with `disabled_for_project`), `.skill_overrides` already in
   effect, and `.totals`. Pass `--window` when the session window is not 200k.

   Check `.host` first. A null `project_key` means no entry for this path was found in
   `~/.claude.json`, so **every MCP server reads as enabled whether or not it is** — treat
   the disabled column as unknown and say so rather than proposing a disable that is
   already in place. `policy_settings` naming a file means managed settings are in play.

2. **Get the cost story right before you report anything.** The estimates are estimates and
   the surfaces do not cost alike:
   - **Skills are resident.** Their listing entries are in context every turn. This is the
     real lever, and `.totals.over_budget_by` is the number worth showing.
   - **MCP tool schemas are deferred** behind the ToolSearch tool by default: the tool
     *name* is resident, the schema is fetched on demand. **Never claim a token saving for
     disabling an MCP server.** The honest case for switching one off is decluttering —
     one less connection to start, authenticate and keep alive, and less for the agent to
     sift. Check your own context to confirm: deferred tools arrive as a names-only list,
     resident tools arrive with full schemas.
   - **Plugin numbers come from `claude plugin details`**, not from us. When
     `.totals.plugin_cost_complete` is false, `.totals.plugin_cost_unknown_for` names the
     plugins whose cost is unknown (`cost_source` `unavailable`, or `claude-cli-partial`
     when the output did not fully parse) — report the gap rather than filling it with a
     guess. Abbreviated figures are dropped on purpose: no number beats a wrong one.
   - `.totals` is a floor: it excludes CLAUDE.md, hook output and non-deferred MCP schemas.
     `/context` is the exact live measurement; recommend it and say yours is disk-based.

3. **Present the surface table** before proposing anything. Judge each row on **project
   fit** — what `detect` says this repo *is* (`.mode`, `.stacks`, `.project_kind`, `.ui`)
   — not on whether it has been used lately. Usage history is `/doctor`'s evidence, not
   this recipe's.

   | Extension | Kind | Est. always-on | Fits this repo? | Verdict |
   |---|---|---|---|---|
   | `higgsfield-generate` | skill (user) | ~268 tok | no — media generation, this is a Rust CLI | off |
   | `cloudflare@cloudflare` | plugin | ~1,769 tok | yes — deploys to Workers | keep |
   | `coplay-mcp` | MCP (user) | deferred, ~0 | no — Unity editor | declutter |

   **Take a position on every row.** A row you will not judge is a row you should not have
   listed. Two rows you never judge, and never propose disabling: **bundled/built-in**
   skills, and anything enabled by **managed policy** (`.host.policy_settings` names the
   file when one is present) — those are not the user's to switch off here.

4. **Keep is the default; the burden is on "off".** A skill that plausibly serves this repo
   stays, even if it is idle today. This move trims what is clearly foreign to the project,
   not everything the user cannot currently justify. When a skill is borderline, prefer
   `"name-only"` (still routable, cheap listing) or `"user-invocable-only"` (off the
   model's list, still typable as `/name`) over `"off"`.

5. **Propose the writes as diffs, into the file that makes them take effect.** The home is
   not a style choice — the settings cascade is user < project < local, and picking wrong
   means the setting is silently ignored:

   | Surface | Key | File |
   |---|---|---|
   | Skill (user-, project- or plugin-provided) | `skillOverrides: {"<name>": "off"}` | `.claude/settings.json` — **checked in, the team artifact** |
   | Plugin | `enabledPlugins: {"<plugin>@<marketplace>": false}` | `.claude/settings.local.json` — a `false` in project settings cannot override a user-settings `true` |
   | `.mcp.json` server | `disabledMcpjsonServers: ["<name>"]` | `.claude/settings.local.json` |
   | user/local-scope MCP server | `disabledMcpServers` in `~/.claude.json` | **the user runs `/mcp disable <name>`** — print it, never write that file |

   `template settings-extensions` emits the annotated fragment. Use `.plugins.effective`
   and `.skill_overrides` `source` fields to confirm which file has to change.

6. **Write the repo's reasoning down.** Add a short **Extensions** section to
   CLAUDE.md/AGENTS.md: what the repo keeps and why, what is off and why. Without it the
   next contributor re-enables things blind, and the next agent has no idea the list was
   deliberate. Keep it to a few lines — this is a decision record, not an inventory; the
   settings file is the inventory.

7. **Close with reversal, and with what did not change.** Every disable ships with its undo
   (`/mcp enable <name>`, `/plugin`, or deleting the `skillOverrides` line), and the
   `/mcp disable` toggle is **per-project even for a user-scope server** — say so, and tell
   the user to repeat it in other projects where the server should be off. Changes to
   settings files take effect in the next session, not this one.

Anti-patterns this recipe refuses:
- Claiming token savings for deferred MCP tools. The decluttering case is real; the token
  case is not, and inventing it teaches the user a false model of their own context.
- `claude mcp remove` as a way to "disable". It permanently deletes the server config, its
  env vars and headers, and wipes its stored OAuth tokens. Disabling is reversible; this is
  not. Never propose it for this purpose.
- Editing `~/.claude.json` directly. Claude Code owns that file and rewrites it; hand the
  user `/mcp disable` instead.
- Proposing disables for bundled skills or policy-managed extensions.
- A purge dressed as an audit. If the table's verdict column is almost all "off", the
  recipe was run as a cleanup crusade rather than a fit assessment — recheck against
  `detect` before showing it.

---
