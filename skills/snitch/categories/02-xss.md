## CATEGORY 2: Cross-Site Scripting (XSS)
> Type: sink-pattern · Groups: web, quick-core · CWE: CWE-79

**Data flow tracing required (SKILL.md Rule 7).** Trace HTML, URL, and template arguments to their writers and effective output controls. Stored content, admin submissions, external API data and model output can be attacker-influenced; an admin gate alone is not HTML sanitization. An incomplete source trace stays Low confidence with `needs human verification`.

### Detection
- Browser DOM updates, frontend escape hatches, HTML responses, server templates, and markdown renderers in any ecosystem

### What to Search For

| Call / syntax | Argument to trace | Context to verify |
|---|---|---|
| `innerHTML =`, `outerHTML =`, `document.write(x)` | assigned value / HTML string | HTML sanitization or context-appropriate encoding |
| `insertAdjacentHTML(position, html)` | second argument | position is not the tainted HTML argument |
| `iframe.srcdoc = html`, `srcDoc={html}` | document HTML | sandbox configuration and script/parent access |
| `dangerouslySetInnerHTML={{__html: x}}`, Vue `v-html` | HTML value | escaping is intentionally bypassed |
| Svelte `{@html x}`, Astro `set:html`, lit `unsafeHTML(x)` | raw HTML | trace sanitizer and its options |
| Angular `bypassSecurityTrustHtml/Url/ResourceUrl` | trusted value | the bypass declaration does not sanitize input |
| `href`, `setAttribute('href', x)` | URL value | executable schemes such as `javascript:`; verify framework/version behavior |
| `res.send(html)`, `Response(html)`, `HttpResponse(html)` | response body | actual HTML content type, interpolation and escaping |
| EJS `<%- x %>`, ERB `<%== x %>` / `raw`, Jinja `safe`, Django `mark_safe`, Blade `{!! x !!}` | unescaped substitution | template autoescaping and context |
| `marked`, `markdown-it`, `remark`/`rehype-raw` | rendered HTML and URL handling | raw HTML options and sanitization before browser insertion |

### Actually Vulnerable
- Attacker-controlled HTML reaches a browser-parsed HTML sink without effective sanitization or encoding
- Request input reflected into an HTML response without context-appropriate escaping
- A user-controlled link permits script execution in the consuming browser context
- Attacker-controlled iframe content can execute in a context exposing protected page data; quote sandbox and origin conditions

### NOT Vulnerable
- Literal markup or plain-text insertion via `textContent` / `insertAdjacentText`
- Ordinary autoescaped JSX/template text, with the relevant framework/default verified
- DOMPurify (or equivalent) applied to the consumed HTML with safe options; later mutation has not reintroduced unsafe markup
- Enforced Trusted Types whose policy actually sanitizes; a no-op policy is not protection
- URL scheme allowlist restricting links to permitted non-executable schemes

### Context Check
1. Who writes the value, including stored/admin/external content?
2. Which argument and HTML/attribute/URL/script context consumes it?
3. Does the framework escape this exact expression or does an escape hatch bypass it?
4. Does the sanitizer protect this context and remain effective after transformations?
5. Does iframe sandboxing or framework URL filtering prevent the claimed execution?

### Evidence Chain
- Source, every relevant transform/control and sink quoted at file:line
- The HTML response/rendering context and attacker-controlled argument position
- Effective or missing encoding/sanitization, with inspected implementation/version evidence
- Source classification from Rule 7; an admin-only writer changes preconditions, not automatically the disposition

### Confidence Scoring
- **High** — complete attacker-source → unprotected executable browser context trace
- **Medium** — source and sink established but an inspected control's effectiveness remains uncertain
- **Low** — source or browser execution context unresolved; tag `needs human verification`

### Severity
Decide the tier from who can write the value and whose browser runs it. Both are read from the
trace. These tiers replace the general raise and lower adjustments in
`references/standards-table.md` for this category: whether the writer or the victim is signed in
does not move the tier on its own.

- **High** — stored: the value is saved or relayed (a database row, a shared store, an API
  response, model output) and later rendered in the session of a user who did not write it, and
  the writer needs no more than an ordinary account, or no account.
- **Medium** — reflected or DOM: the value comes from the victim's own request or URL (query
  string, fragment, form field), so the victim must open a link or page the attacker made. Also
  Medium: stored, where the only write path sits behind a quoted check for a privileged role
  (editor, moderator, admin) that does not include the right to run script in other users'
  sessions. The role check is a precondition and is quoted in the Finding. It is not a reason for
  Pass.
- **Low** — the value can only run in the session of the user who supplied it and cannot be
  delivered by a URL or by stored content (self-XSS).

An incomplete source trace lowers confidence, not severity: state the tier for the source the
evidence points to.

### Files to Check
- `**/app/**`, `**/pages/**`, `**/src/**`, `**/components/**`, `**/views/**`, `**/templates/**`
- `**/*.{js,jsx,ts,tsx,vue,svelte,astro,html,ejs,pug,hbs,erb,jinja,jinja2,py,rb,php,java,kt,cs,go}`

API guidance checked 2026-10-06: [MDN insertAdjacentHTML](https://developer.mozilla.org/en-US/docs/Web/API/Element/insertAdjacentHTML) (unversioned living API documentation). Installed framework versions still govern their escape hatches.
