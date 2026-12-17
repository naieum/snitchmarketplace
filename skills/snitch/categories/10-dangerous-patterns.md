## CATEGORY 10: Dangerous Code Patterns
> Type: sink-pattern · Groups: web · CWE: CWE-94

**Data flow tracing required (SKILL.md Rule 7).** For every dynamic-code-execution sink this category surfaces (eval-family functions, `new Function(string)`, `vm.runInContext`, `child_process.exec` with shell string, dynamic `import()` of user-controlled paths, and template *sources* compiled at runtime), trace the argument back to its source. Literal strings and known-safe values are Passes. Those sources are candidates, not automatic findings: establish external control of the executable argument, reachability and absence of an effective protection. Fixed-template data and shell-free argument values do not become executable merely because they came from a request. Sinks reachable only through trusted internal code paths (config loaders, build scripts) get downgraded confidence, never auto-Passed without trace evidence.

### Detection
- Dynamic code evaluation functions (JS eval, dynamic Function constructor, VM context runners)
- Shell/process execution modules (Node process spawning, shell command runners, sync variants)
- Dynamic module/dispatch calls that can select executable code
- Template engines compiled at runtime: `nunjucks.renderString`, `handlebars.compile`, `ejs.render` / `ejs.compile`, `lodash.template`, Jinja2 `Template(...)` / `from_string`, Twig `createTemplate`, Liquid `parse`

### What to Search For

| Ecosystem | Search calls/options | Unsafe position to trace |
|---|---|---|
| Node | `child_process.exec`, `spawn`/`execFile` with `shell: true`, `execa` with `shell: true`, `zx` | shell command text; inspect tagged-template escaping |
| Bun / Deno | `Bun.$`, `Bun.spawn`, `Deno.Command` | shell invocation (`sh -c`), raw interpolation or executable selection; argument arrays alone are not shell injection |
| JS VM | `vm.runInContext`, `vm2`, `new Function`, `eval` | executable source; a sandbox name is not proof of isolation |
| Python | `subprocess` with `shell=True`, `importlib.import_module`, `__import__` | command text or externally selected executable module |
| Ruby | backticks, `system`, `constantize`, `send` | shell text or unrestricted class/method selection |
| PHP | `system`, `passthru`, `exec`, `eval` | shell or PHP code text |

- Dynamic code evaluation patterns
- Shell command execution with user input
- Serialization gadget sinks are owned by Category 65; `JSON.parse` alone is not executable deserialization
- **Server-side template injection (SSTI)**: user input reaching the *template string* rather than the template's data. `nunjucks.renderString(userInput)`, `handlebars.compile(req.body.tpl)`, `ejs.render(userTemplate, data)`, Jinja2 `Template(user_input).render()`, `lodash.template(userStr)`. The distinction is the whole finding: `render(template, {name: userInput})` passes user data into a fixed template and is a Pass; `render(userInput, data)` lets the user write template syntax, which can allow unintended template evaluation. Establish the installed engine, version, configuration and available capabilities before claiming host code execution; template injection alone is not proof of RCE. Trace which argument position the user value lands in and quote it.

### Actually Vulnerable
- User input in code evaluation
- Shell commands with concatenated user input
- `nunjucks.renderString(req.body.content)` or `handlebars.compile(userTemplate)` — the user supplies template syntax, not template data
- Jinja2 `Template(request.args["msg"]).render()` in a Flask or Django view

GraphQL configuration (introspection, depth, complexity) is Category 57 — note the detection and report it there.

### NOT Vulnerable
- Build tool configurations
- Static commands without user input
- `JSON.parse` alone (evaluate any later executable consumer separately)
- Vendor/node_modules code

### Context Check
1. Does user input flow into the evaluated code or shell command?
2. Is this a build-time script or production runtime code?
3. Does a dynamic module or method selector allow only independently permitted operations?

### Evidence Chain
- Sink call site file:line (eval-family, `new Function`, `vm.runInContext`, `child_process.exec`, dynamic `import()`)
- The traced variable path from source to sink, naming each hop (assignment, function argument, template concatenation)
- Source classification: user-controlled (`req.*` / `params.*` / file content / message payload / agent output) vs internal/trusted (config loader, build script)
- Sanitizers or validators checked along the path and found absent (allowlist, escaping, safe loader, `execFile` with args array instead of a shell string)

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A request-controlled value reaches shell command text or evaluated code (the eval family, `new Function`, a VM runner, PHP `eval`), and no authentication check is quoted on the path to the sink | **Critical** |
| The same sink, with an authentication check quoted on the path | **High** |
| A request-controlled value is the template source, and the Finding quotes the installed engine, its version and the configuration that lets a template reach host code | Rated by the two rows above |
| A request-controlled value is the template source, and the engine's capabilities are not established | **High** |
| A request-controlled value selects a module, class or method to load or call (`import()`, `importlib.import_module`, `constantize`, `send`) with no allow-list | **High** |
| Any row above where the only quoted source is a message payload, a file's content or agent output that an administrator or an internal service supplies | One tier below the row it would otherwise meet |

- A route whose registration is outside the files read has no quoted authentication check. A guard
  that is assumed and not quoted does not move the Finding to the second row.
- A source that cannot be traced lowers confidence, not severity. A Low-confidence sink takes the
  tier it would meet if its source were request-controlled.
- A build script, a static command and `JSON.parse` alone are Passes under NOT Vulnerable, not
  lower tiers.

### Confidence Scoring
- **High**: Complete trace from a user-controlled source (`req.*`, `params.*`, uploaded file content, message payload) to the eval/exec sink with no sanitizer on the path.
- **Medium**: The source and path are established, but an effective protection's coverage or the installed runtime capability remains unclear. If unverified upstream callers prevent establishing the source, use Low instead.
- **Low**: Sink present but the argument's source is un-traceable within the audited files (dynamic dispatch, external module) — tag `needs human verification`.

### Files to Check
- Search calls in all `**/*.{js,ts,mjs,cjs,py,rb,php,go,rs,java,kt,cs}` source; filenames need not contain exec/shell
- `**/exec*.ts`, `**/shell*.ts`, `**/worker*.ts`
- `**/eval*.ts`, `**/script*.ts`
- Build scripts, task runners, utility scripts
