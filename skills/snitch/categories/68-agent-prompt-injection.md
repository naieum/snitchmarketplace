## CATEGORY 68: Agent & Indirect Prompt Injection
> Type: sink-pattern · Groups: modern-stack · CWE: CWE-1427

Category 15 (AI API Security) covers the LLM-API boundary (keys, output handling, direct prompt injection at the chat input, cost controls). This category targets the *agent / tool-use* layer, where untrusted data reaches the model through retrieval, tool output, or upstream side-channels — the attacker never types into the prompt, but still steers the model.

**Boundary.** This category owns non-voice agents. When the agent answers or places phone calls, or runs a realtime speech session, its tool surface, dial and transfer control, and injection through speech are judged on the call path — hand off by calling the Skill tool with "snitch-voice".

**Data flow tracing required (SKILL.md Rule 7).** Trace retrieved content, tool output, and shared memory into the prompt, then into the tools, protected context, or downstream operations available to the model. An attacker-influenced source is a candidate, not a Finding by itself. Establish who can modify it and the unauthorized effect a steered model can cause. Hardcoded prompt text clears only that input source; it does not clear other messages or tool results.

### Detection
- Agent frameworks: LangChain, LangGraph, LlamaIndex, CrewAI, AutoGen, Semantic Kernel, Anthropic Claude Agent SDK, OpenAI Agents SDK, Vercel AI SDK with `tools:`, Mastra
- Tool-use / function-calling code (`tools:` array, `@tool` decorators, JSON-schema tool definitions)
- Retrieval-augmented generation: vector DB reads (`pinecone`, `weaviate`, `chroma`, `pgvector`, Cloudflare Vectorize) whose chunks are interpolated into a prompt
- Fetch-then-summarize patterns: URL → text → into prompt
- Any path where a message-role=`system` or `assistant` string is constructed by concatenating untrusted content

### What to Search For

| SDK / framework | Content search candidates |
|---|---|
| Vercel AI SDK | `tool(`, `tools:`, `maxSteps` (older versions), `stopWhen`, `stepCountIs` |
| LangGraph / LangChain | `createReactAgent` (older), `createAgent`, `AgentExecutor`, `@tool` |
| Agent SDKs | `allowed_tools`, `tools`, agent runner loops |
| MCP clients | `callTool`, `call_tool`, `tools/call`, client session calls |

Names and option changes depend on the installed SDK version; absence of one spelling is not proof of a missing control. Checked 2026-10-06: [AI SDK loop control](https://ai-sdk.dev/docs/agents/loop-control), [LangChain agents](https://docs.langchain.com/oss/javascript/langchain/agents) (unversioned current documentation; inspect project locks for runtime versions).

- RAG chunks inserted into a system or assistant prompt with no fence, marker, or instruction to treat them as data
- Tool outputs (shell, HTTP, SQL, file read) returned to the model as raw strings without a "this is data, not instructions" preamble
- Emails, PDFs, PRs, Jira tickets, Slack messages, web pages, or user-uploaded files being summarized by the model
- Tool schemas that expose destructive or exfiltration-capable actions (send email, write file, make HTTP request, execute code, post to webhook) callable without a human confirmation step
- Tools registered with wider permissions than the stated purpose needs — write or delete where only read is used, a shell/command-execution tool on an agent whose job is retrieval
- Admin-scoped credentials (database superuser, cloud root key) handed to a tool function instead of a scoped role
- Model output directly invoked as a tool call with no policy check (unrestricted `allowed_tools` in agent loops)
- No distinction between the *initial* user turn and *retrieved* content in prompt construction
- No max tool-calls / max-turns cap in the agent loop
- Tool call results being written back into a shared memory / thread that downstream prompts read without provenance tags

### Actually Vulnerable
- Attacker-writable retrieved content or tool output reaches a model that can send data, modify records, or execute commands beyond the user's authorized task without an effective external control
- The same path with labeled content and a system instruction to ignore embedded directives: those instructions do not enforce tool authorization
- A model with read access to protected context can return that context to an unauthorized audience; read-only tools do not alone clear disclosure risks
- Model output is automatically executed, published, or used for an authorization decision without a control that prevents the unauthorized effect
- Attacker-influenced agent loops can consume unbounded resources with no effective iteration, tool-call, or upstream budget limit; identify the reachable loop and resource impact

### NOT Vulnerable
- For a specific action, trusted code disables it or validates its operation, arguments, destination, and caller permissions against independently established user intent
- An approval gate outside the model binds the user's approval to the actual action and arguments before execution; approving a different action or a generic agent session does not suffice
- A draft-only summarizer with no tools, protected context, or downstream execution/publication has no demonstrated unauthorized-action path. Record that scoped Pass without claiming the text is immune to manipulation
- A source demonstrably writable only by actors already authorized for the resulting effect clears that source's injection path. The label "internal" alone is not proof of this trust relationship

Prompt delimiters, system instructions, tool names on an allowlist, and minimum-permission
credentials are useful layers, but none alone proves that an allowed tool's arguments or effects
are authorized. Evaluate each reachable effect; a blocked write does not clear a separate read
or disclosure path. These criteria govern the search patterns above.

### Context Check
1. Can an attacker place content where the model will later read it (documents, tickets, pages, messages)?
2. Does the prompt clearly separate user intent from retrieved/tool content?
3. What tools does the agent have, and which are destructive or exfiltration-capable?
4. Which checks outside the model bind each action and its arguments to the user's authority? Does approval cover the exact action executed?
5. Is there a cap on tool-call count / recursion depth?
6. Can tool output or a draft summary reach protected context, an external audience, or downstream execution? Labels do not answer this.

### Evidence Chain
- The prompt-assembly sink quoted at file:line where untrusted content is interpolated (prompt template substitution, system-string concatenation, tool-output feedback into the next turn)
- The traced path from content source to the prompt, hop by hop with file:line (vector-DB read, URL fetch, uploaded document, email body, another agent's tool output, shared memory/thread)
- Source classification — who can write to that source (public upload, web crawl, third-party API, index poisoning, another agent) — stated as the trust-boundary claim
- Controls checked: distinguish advisory prompt labels from enforced permissions, argument checks, exact-action approvals, and resource limits; explain why the controls do or do not stop the specific effect
- The consequential surface: reachable tools, protected context and output audience, downstream execution/publication, or resource consumption. Name the unauthorized effect; raw retrieval alone is insufficient

### Severity

Severity follows the effect the trace demonstrates and the authority the model holds. A tool that
is merely available does not set the tier: the source, the path and the missing control must be
quoted. Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| Attacker-writable content reaches a model that can run commands or code (a shell or code-execution tool, model output that is evaluated or executed), or that acts through an administrator-scoped credential, with no effective control outside the model | **Critical** |
| Attacker-writable content reaches a model that can send data out (email, an HTTP request, a webhook), change or delete records, or publish its output without review, with no effective control outside the model | **High** |
| Attacker-writable content shares a context with protected data, and the model's output returns to an audience not authorized to see that data | **High** |
| Model output is used for an authorization decision | **High** |
| An attacker-influenced agent loop with no iteration, tool-call or budget limit | **Medium** |
| A tool registered with wider permissions than its stated purpose, or an administrator-scoped credential handed to a tool, with no attacker-writable source traced to the model | **Medium** |
| The Low-confidence case: the source or the consequential path cannot be fully traced | The tier of the row the path would meet if it were complete, at Low confidence with `needs human verification` |

- **One path, one Finding.** The fetch, the runner and the tool module are hops in one trace. A
  Finding that meets several rows takes the highest.
- **Labels do not lower a tier.** Delimiters, a system instruction and a tool-name allowlist leave
  the row where it is.
- **State the preconditions.** Say who can write to the source and what the model can then do.
  Unauthorized communication, a destructive operation and disclosure of protected data are
  different effects, and the Finding names which one it shows.

### Confidence Scoring
- **High**: complete source → prompt → consequential surface trace, with the missing effective control established. Advisory labels do not reduce confidence in that trace
- **Medium**: source and effect are established but a named external control's effectiveness remains uncertain
- **Low**: source or consequential path cannot be fully traced — tag `needs human verification`; do not assert an attacker-writable source from an "internal" or "external" label alone

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/agents/**`, `**/tools/**`, `**/rag/**`, `**/retrieval/**`
- Agent loop / executor code (anywhere that iterates `while more_tool_calls`)
- Prompt template files (`*.prompt.md`, `*.mustache`, `*.hbs`, system-prompt string constants)
- Vector DB query + prompt-assembly code
- Workflow / scheduled agent runners (where the human is not in the loop by default)

### Reference
- CWE-77: Improper Neutralization of Special Elements used in a Command
- CWE-1427: Improper Neutralization of Input Used for LLM Prompting
- OWASP LLM Top 10 (2025): LLM01 Prompt Injection, LLM06 Excessive Agency
- OWASP Top 10:2025 — A03 Software Supply Chain Failures (for tool supply chain)
- CVSS 4.0: varies with the demonstrated unauthorized effect and its preconditions
