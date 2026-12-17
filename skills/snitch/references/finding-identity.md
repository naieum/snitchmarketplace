# Finding identity

This file is the authority for how a Finding is named and counted: `ruleId`, `anchor`,
`instance`, the canonical identity string built from them, and the optional digest. Every other file that
matches, suppresses, compares or exports Findings uses the fields defined here and does not
redefine them.

File and line stay in the Evidence (Rule 1 needs them). They are never part of identity: a
Finding on line 47 must still be the same Finding after someone adds an import above it.

## When to read

Read at report time on every scan. Read again for triage (`references/fp-handling.md`),
comparison with an earlier scan (`references/scan-history.md`) and every export.

## Fields

| Field | Meaning | Source |
|---|---|---|
| `schema` | The identity schema version. Currently `snitch-id/1`. | fixed |
| `target` | The audited project, stable across runs and machines. | see Target |
| `category` | The two-digit manifest ID of the category that owns the Finding, or `custom` for a custom rule. | `categories/_index.md` |
| `ruleId` | The rule in dotted form `<class>.<specific>`, where `<class>` is the category's manifest slug, for example `sql-injection.query-text`. | see Rule IDs |
| `anchor` | The semantic location `path::symbol`, for example `src/db/users.ts::getUserByEmail`. | see Anchors |
| `instance` | A discriminator for Findings that share an anchor: siblings under one rule, or the deciding key of a configuration Finding. `-` otherwise. | see Instances |

### Target

Use the first of these that is available, and record which one was used in the report:

1. `target_id` from the configuration, verbatim.
2. The `origin` remote of the enclosing git repository, normalized: drop the scheme, any
   user name, password or token, a trailing `.git` and a trailing slash; write the host in
   lower case; keep the path as written. `git@github.com:acme/shop.git` and
   `https://token@github.com/acme/shop` both become `github.com/acme/shop`. A credential in a
   remote URL never enters the identity.
3. `dir:` followed by the name of the repository root directory, or of the scan root when
   there is no repository.

Option 3 changes when the folder is renamed. Say so in the report and recommend `target_id`.

### Target root

The **target root** is the top directory of the audited project. It is the directory the user
named as the project to audit. When the user named none, it is the root of the git repository
the workspace is in, or the workspace directory when there is no repository. Scanning a narrower
path inside the project (a scoped scan, a monorepo package, a diff) does not change the target
root. The configuration file, `.snitch-ignore` and `.snitch/` are read from the target root, and
anchor paths are relative to it. Record the target root in the report.

### Rule IDs

`<class>` is fixed: it is the manifest slug of the category that owns the Finding
(`sql-injection`, `hardcoded-secrets`, `debug-endpoints`), so every scan writes the same class for
the same category. `<specific>` names the variant. Both use lower case letters, digits and
hyphens. Reports written before 10.0.0 may carry other class names (`secret.`, `exposure.`); when
matching against them, compare `category` and `anchor` and treat the class difference as a near
match.

A scan must not coin a new `ruleId` for a Finding that already has one. In order:

1. If the category file names a rule ID for the check, use it verbatim.
2. If an earlier report, ledger or `.snitch-ignore` entry for this target holds a Finding in
   the same `category` whose quoted code is the code now in front of you, reuse its `ruleId`,
   whether the anchor is the same or the code has moved. Reuse its `instance` as well when it is
   the same sibling: the same tainted value reaching the same position. An earlier Finding at
   the same `category` and `anchor` that was resolved counts too: when the same kind of defect is
   back at that anchor, reuse its `ruleId` so the return is recognized.
3. Otherwise write the category slug, a dot, and a short name for the sink or the setting
   (`xss.raw-html`, `csrf.uncovered-route`).

A custom rule uses class `custom`: `custom.<rule-file-name-without-extension>`.

### Anchors

The anchor is the smallest stable named construct that encloses the sink or the deciding
setting, written `path::symbol`.

- `path` is relative to the target root. A scoped scan and a full scan of the same project
  therefore produce the same path. Use forward slashes. Remove a leading `./`. Resolve `.` and `..` segments. Keep letter case as
  it is on disk.
- `symbol` is the function, method, class member, exported constant, route registration
  (`POST /api/upload`), configuration key (`server.http2`) or resource address
  (`aws_s3_bucket.logs`) that encloses the Evidence. For a nested construct join the names
  with `.`, for example `UserService.resetPassword`.
- Choose the symbol by the first of these that applies, so two scans pick the same one:
  1. the named function, method or class member that contains the sink line or the deciding
     statement itself, not a caller of it and not the route that reaches it. For a check that is
     absent, this is the function or route where the check would have to run (the one that
     accepts the unchecked value), not the function that builds the request. A Go method is
     written `Receiver.Method` with the receiver's type name and no `*` (`Server.Export`). For a
     route registered outside an authentication layer, the anchor is the route registration
     (`GET /admin/export`), not the layer. A check that is absent from a group of routes is
     anchored where that group's middleware chain is written: the router binding when the chain
     is `router.use(...)` on a named router (`adminRouter`), or `USE path` when it is a
     path-scoped `use` call. When the code that holds the sink or the gate is correct for the
     paths it was written for, and a setting elsewhere adds a path it does not cover (a sign-in
     method, a route, a mount), anchor at the construct that holds that setting. When the code
     is wrong in itself and a setting elsewhere only decides whether it is exposed (a port
     mapping, a proxy), anchor at the code and quote the setting in the Evidence;
  2. for an anonymous handler passed to a route registration, the registration written as
     `METHOD path` (`POST /api/upload`). Write the path exactly as it appears in the
     registration call, not the path the router is mounted at: a handler registered as
     `router.post("/login", …)` on a router mounted at `/auth` is `POST /login`. Path-scoped
     middleware registered with `use` is written `USE path` (`USE /admin/*`);
  3. for code at the top level of a file, the named binding the statement declares, assigns or
     exports (`pool`, `app`, `revalidate`). A top-level call on a binding declared in the same
     file (`app.use(helmet())`, `app.set("trust proxy", true)`) is anchored at that binding
     (`app`) unless rule 2 gives `USE path`. A binding declared in one file and written in
     another is anchored in the file that holds the write, under the name it has there. A
     top-level call on an imported module that assigns nothing
     (`http.createServer(options, app).listen(8080)`) falls to rule 6;
  4. for configuration and infrastructure files, the resource or top-level object the setting
     belongs to, not the individual key. When several Findings share that anchor, the key goes
     in `instance`:
     - a resource address (`aws_s3_bucket.logs`), a top-level configuration object
       (`KubeletConfiguration`), a service name in a compose file, a job in a CI workflow
       (`jobs.build`), a top-level table of a package manifest (`package.json::scripts`);
     - a top-level property of an exported framework configuration object is the property
       (`nuxt.config.ts::routeRules`), not the exported object;
     - a Kubernetes object that has a name is written `Kind/name` (`Deployment/api`);
     - a Dockerfile setting belongs to its build stage: the stage name from `AS <name>`, or
       `<module>` when the stage has no name. The instruction keyword (`FROM`, `ENV`, `RUN`,
       `USER`, `COPY`) goes in `instance`;
     - in a SQL migration or schema file, the schema-qualified object the statement creates or
       alters (`public.note_count`, without an argument list; `storage.buckets.receipts` for a
       row inserted into a catalog table), in the file whose statement decides the object's
       effective state;
     - an exported policy document with no named top-level object uses `<module>`;
     - a resource or entry that is absent is anchored at the existing construct it should
       protect or belong to: a missing NetworkPolicy at the `Namespace/name` or workload it
       should select, a missing package at the manifest table it would be declared in
       (`package.json::dependencies`), a missing setting at the object that would hold it;
  5. for a Finding about a dependency, the manifest entry that declares it
     (`package.json::dependencies.request`); the lockfile entry is Evidence, not the anchor. A
     transitive package that no manifest declares is anchored at its lockfile entry;
  6. `<module>` only when none of the above exists. A template file with no named construct
     (`.erb`, `.ejs`, `.html`) and an anonymous handler passed to a call that is not a route
     registration (`Deno.serve`) use `<module>`. So does a file-routed handler exported as an
     anonymous default (`export default defineEventHandler(...)`, a default-exported function
     with no name).
- Where a category file's Identity section names the anchor for one of its checks, it applies
  this order to that check and decides it.
- A line number never appears in an anchor.

### Counting

- Count Findings by anchor and rule. The same defect in two functions is two Findings, one per
  function, even when one fix would cover both.
- At one anchor, everything that fails the same rule is one Finding: several unsafe options on
  one call, several unsafe keys on one resource, several missing conditions of one check. Name
  each in the Evidence. That each could be changed on its own does not make them separate
  Findings.
- Two things at one anchor are separate Findings in two cases only:
  - they fail different rules of the category: each meets a different row of the category's
    Severity table, or a different check the category file lists, and fixing one leaves the
    other in place. One defect that meets two rows is one Finding at the higher row. A `ruleId`
    the scan coined does not by itself make a separate rule;
  - they are siblings under one rule: a different attacker-controlled value reaches a different
    sink position, or a different third-party item is declared (two request fields in one query,
    two packages, two external scripts), so that fixing one leaves the other in full. Siblings
    get instances.
- Where a category file says how a case is counted, it decides the case. That text may sit in
  a Counting paragraph, the Identity section, or a bullet under the Severity table ("one call,
  one Finding", "two layers, two Findings"). Read all three places before splitting or merging.
- One defect is one Finding under one category. `references/policy-ownership.md` says which
  category reports a defect that two selected categories both describe.

### Instances

Two Findings are siblings when they have the same `category`, `ruleId` and `anchor` and the
Counting rules above keep them apart, for example two request fields that reach two positions of
one query in one function. Give each a short stable `instance`, taking the first of these that
tells the siblings apart: the name of the tainted variable as it is written at the sink, the name
of the sink argument or clause it reaches, the configuration key, the host or name of the
third-party item. Do not use a line number or a counter.

When several Findings share an anchor under anchor rule 4, each carries its deciding key as its
instance (`privileged`, `readOnlyPort`), whether or not their `ruleId`s differ. A Finding about
several keys, or about keys that are absent, uses `-`. A Dockerfile Finding always carries its
instruction keyword.

Otherwise use `-` when there is one Finding of that rule at the anchor. `-` is reserved and
is never a real instance value.

Do not merge siblings to make the count smaller.

## Canonical identity string

The canonical identity is the portable identity. It is what reports, suppressions, history
and exports carry, and it needs no tool to produce.

```
snitch-id/1|<target>|<category>|<ruleId>|<anchor>|<instance>
```

Build it exactly this way:

1. Take the six fields in the order shown. There are always six, joined by five `|`.
2. Normalize each field to Unicode NFC.
3. In each field, replace these characters with `%` and the two upper-case hexadecimal digits
   of each UTF-8 byte: `%` (`%25`), `|` (`%7C`), space (`%20`), and every control character
   U+0000 to U+001F and U+007F. Escape `%` first. Leave every other character, including
   non-ASCII letters, as it is.
4. Add nothing else: no quotes, no padding, no trailing newline.

The result contains no whitespace, so it is safe as one field of a line-based file.

### Worked examples

These strings are exact. A report for the same inputs must produce the same bytes.

1. One Finding in a function:

   ```
   snitch-id/1|github.com/acme/shop|01|sql-injection.query-text|src/db/users.ts::getUserByEmail|-
   ```

2. The same Finding after 30 unrelated lines are added above it: unchanged. The line moved,
   the anchor did not.

3. Two Findings in one function. Each has its own instance:

   ```
   snitch-id/1|github.com/acme/shop|01|sql-injection.query-text|src/db/reports.ts::buildReport|orderBy
   snitch-id/1|github.com/acme/shop|01|sql-injection.query-text|src/db/reports.ts::buildReport|filter
   ```

4. A path with a space and a non-ASCII letter (`é` is U+00E9). The space is escaped, the
   letter is not:

   ```
   snitch-id/1|github.com/acme/shop|29|file-uploads.path-traversal|src/Mes%20documents/téléversement.ts::enregistrer|-
   ```

5. A path that contains a vertical bar, in a project with no git remote:

   ```
   snitch-id/1|dir:shop|02|xss.raw-html|app/a%7Cb/view.tsx::render|-
   ```

6. A route registration used as the symbol. The space inside the symbol is escaped in the
   canonical string; the short form and exports that have a separate anchor column show it
   unescaped as `src/routes/cache.ts::POST /internal/purge-cache`:

   ```
   snitch-id/1|github.com/acme/shop|28|authorization.missing-check|src/routes/cache.ts::POST%20/internal/purge-cache|-
   ```

7. The function is renamed or the code moves to another file: a different string. See Moved
   code.

### Short form

For headings, grader keys and prose, use the short form `ruleId@anchor` with `#instance`
appended when the instance is not `-`. The short form is for people. Matching always uses the
canonical identity.

## Digest (optional)

A digest is a compact stand-in for the canonical identity. It is the SHA-256 of the exact
UTF-8 bytes of the canonical identity string, written as `sha256:` followed by 64 lower-case
hexadecimal digits.

- Compute it only with a real hashing tool on the host, for example
  `printf '%s' '<canonical identity>' | shasum -a 256`. The input must have no trailing
  newline.
- When no hashing tool is available, omit the digest and write `digest: not computed`. Never
  estimate, recall or invent a digest. A wrong digest is worse than none.
- Always keep the canonical identity beside the digest. A digest alone cannot be checked by a
  reader and cannot be matched by a host that has no hashing tool.

Digests for the worked examples above, computed with a hashing tool on 2026-12-16:

```
example 1    sha256:264845805cfac909ba61ca8d2bc106f73aaf965eca8d4667100acbf59999d6b7
example 3a   sha256:35f400388413b1c12dd070561f02d0ccda5bd5c3c7c3033cb3bff9b0919d3aa4
example 3b   sha256:28a31d95a56922abe9201dc5f4e2932bde33499124cb66842bb97d7caeeed8ad
example 4    sha256:26254caeba5fc810a714b20aeadb84f8b14de56a8e053e8dcdbd1e8bd9c7ded7
example 5    sha256:d96d4925c6a4c7f1a17bd7411a3fb24c83ded1df0a5741f0fe27770f698c11e4
```

The word "fingerprint" in older reports and files means this identity. Where a file asks for a
fingerprint, supply the canonical identity, plus the digest when one was computed.

## Matching

Identity is a signal for reconciliation. It is not proof that the code is the same.

| Result | Condition | What it allows |
|---|---|---|
| **Exact** | The canonical identities are equal. | Treat as the same Finding after the Evidence check below. |
| **Near** | `target`, `category` and `anchor` are equal, and `ruleId` or `instance` differs. Or `target` and `category` are equal, the anchor differs, and the quoted code is the same (moved code), whatever the `ruleId` suffix. | Needs review. Never carry state across automatically. |
| **None** | Anything else. | Different Findings. |

**Differently worded rule IDs.** The `<specific>` part of a `ruleId` is a short name the scan
writes, so two independent scans can word it differently for one defect
(`authorization.missing-check` and `authorization.missing-ownership-check`). When `target`,
`category`, `anchor` and `instance` are equal, only `<specific>` differs, and the quoted code is
the same, treat the pair as an exact match, keep the earlier `ruleId`, and note the other wording.
When the quoted code differs as well, it is a near match.

**Evidence check.** Before any state is carried across an exact match (a suppression, a
triage status, an "unchanged" label), read the current code at the anchor and confirm that it
still shows the same defect. Compare the quoted code, after redaction, after trimming leading and
trailing whitespace and after collapsing each run of whitespace to one space. The comparison is of
the code only: the file and line it sits on are not compared. If the quoted code differs in any
other way, state is not carried automatically and the match needs review. Each file that uses
this check says what it reports in that case.

**Moved code.** A renamed function or a moved file changes the anchor and so the identity.
That is a near match when the Evidence is the same code. Report it as moved, with both
identities, and ask before carrying a suppression to the new identity.

## Forbidden claims

- An anchor that contains a line number, or that changes when unrelated code is added.
- A digest that no hashing tool produced.
- Equal identities presented as proof that two Findings are the same, without the Evidence
  check.
- Sibling Findings merged into one.
- A remote URL credential, a secret or personal data inside any identity field.
