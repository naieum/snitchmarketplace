## CATEGORY 62: Prototype Pollution
> Type: sink-pattern · Groups: web · CWE: CWE-1321

**Data flow tracing required (SKILL.md Rule 7).** For every recursive merge / clone / assign-by-string-key sink this category surfaces (`_.merge`, `_.defaultsDeep`, `Object.assign(target, untrusted)`, dynamic `obj[key1][key2] = value` with user-controlled `key1`, JSON.parse output merged or assigned into existing objects), trace the source-object's path back. Static-object merges are Passes. Merges of `req.body` / parsed JSON / query strings without a key-name allow-list are findings, unless the installed version of the merge library itself refuses `__proto__`, `constructor` and `prototype` keys: quote the resolved version from the manifest or lockfile, then record a Pass for prototype pollution. The classic shape: `mergeDeep(config, req.body)` where `req.body.__proto__.isAdmin = true` flips a global.

### Detection
- Object merge / deep-merge utilities: `lodash.merge`, `lodash.defaultsDeep`, `lodash.set`, `deepmerge`, `object-assign-deep`, custom recursive merge functions
- `Object.assign(target, untrusted)` copies own enumerable properties one level deep by assignment. With parsed JSON a `__proto__` key changes the prototype of `target` only; it does not reach `Object.prototype`. Report it when a later check reads an inherited property of that one object (`target.isAdmin`), and say that the shared prototype is not polluted
- Object spread (`{ ...current, ...untrusted }`) is not a sink of this category. Spread defines properties instead of assigning them, so a `__proto__` key in parsed JSON becomes an ordinary own property and no prototype changes. Copying request fields onto a record this way is a mass-assignment question (Category 28 or 30), and it neither raises this category's Quick tier nor makes a Finding here. A later recursive merge of the spread result is a sink at the merge
- Libraries known-vulnerable in older versions: `minimist` <1.2.6, `yargs-parser` <15.0.1, `lodash` <4.17.21, `set-value`, `mixin-deep`
- `JSON.parse` output passed to a recursive merge, `Object.assign` or a set-by-path call on an existing object
- Query-string parsers that build nested objects from user input (`qs`, `express` body parser with `extended: true`)
- Direct bracket assignment from user-controlled keys: `obj[userKey] = userValue`

### What to Search For
- Deep-merge or `set`-by-path calls whose key source traces back to `req.body`, `req.query`, `req.params`, or parsed JSON from an external source
- Recursive merge functions that copy own AND inherited properties (no `Object.prototype.hasOwnProperty.call` guard)
- Bracket-assignment where the key variable is not validated against a known allowlist
- Code that reads from `obj.__proto__`, `obj.constructor.prototype`, or dynamic `["__proto__"]` access

### Actually Vulnerable
- Deep-merge of user JSON into a shared config, options, or context object
- Query parser with `extended: true` + downstream deep-merge into a template / mongoose query / feature-flag lookup
- Custom recursive merge with no check that the destination key is an own property

### NOT Vulnerable
- Merge targets created fresh with `Object.create(null)` (no prototype chain to pollute)
- Libraries patched to versions that block `__proto__` and `constructor` keys
- Validation layer (zod / joi / ajv) that strips unknown keys before the merge
- Keys pulled from a fixed allowlist before assignment

### Context Check
1. Does the merge/assignment key trace back to untrusted input?
2. Are `__proto__`, `constructor`, and `prototype` keys explicitly rejected?
3. Is the target a plain `{}` literal (has `Object.prototype`) or a null-prototype object?
4. Does a downstream lookup use `obj[dynamicKey]` or `in` checks that could hit the polluted prototype?

### Evidence Chain
- The merge/assign sink (`_.merge`, `_.defaultsDeep`, `_.set`, `Object.assign(target, …)`, or dynamic `obj[k1][k2] = v`) at file:line
- The traced path from the key/object source (`req.body` / `req.query` / `req.params` / parsed JSON) to that sink
- The absence of a proto-key guard (`__proto__` / `constructor` / `prototype` rejection, key allowlist, `hasOwnProperty` check, or null-prototype target) anywhere between source and sink
- Source classification: untrusted user input (finding) vs. static or server-built object (Pass)
- Where available, the downstream gadget the polluted prototype flips (auth flag, template behavior, query object)

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. In particular, do not lower a tier
because the caller must be signed in: a polluted shared prototype affects every request the
process serves.

| Evidence | Severity |
|---|---|
| Request-controlled keys reach the shared prototype, and a quoted gadget turns the polluted property into code execution (a child-process option, a template engine option), or the route needs no authentication and a quoted gadget turns it into an authorization bypass | **Critical** |
| Request-controlled keys reach the shared prototype through a recursive merge, a set-by-path call, a two-level dynamic key assignment or a library version that does not refuse the prototype keys. Any other gadget, or none quoted | **High** |
| A partial guard that rejects some of `__proto__`, `constructor` and `prototype` and lets another through to the shared prototype | **High**. Name the keys it misses |
| A one-level `Object.assign` of parsed JSON that changes the prototype of one object only, where a later check reads an inherited property of that object | **Medium** |
| The Low-confidence case: a heuristic match, or a key source that cannot be traced | **High**, Low confidence, `needs human verification` |

- The gadget is Evidence inside the Finding. It is not a second Finding, and a missing gadget
  does not lower the tier below High.
- A known-vulnerable library version with no traced request input is Category 27's Finding, not
  a row here.

### Confidence Scoring
- **High**: complete trace of user-controlled keys into a recursive merge or set-by-path on a plain `{}` target with no proto-key rejection.
- **Medium**: the merge/assign sink is reachable but the key source is only partially traced, or a partial guard is present.
- **Low**: heuristic match or un-traceable key source — tag `needs human verification`.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/middleware/**`, `**/config*.ts`, `**/options*.ts`
- Request body handlers, query string processors
- Template engines and rendering utilities (pollution often changes template behavior)

### Reference
- CWE-1321: Improperly Controlled Modification of Object Prototype Attributes
- OWASP Top 10:2025 — A05 Injection
