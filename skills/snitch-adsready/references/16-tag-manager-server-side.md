# 16 — Server-side tag manager

Read when recommending sGTM or Google tag gateway, audit-trailing why client-side tag count is high, or budgeting first-party serving.

## The four measurement layers

sGTM is one layer of the stack that replaces third-party-cookie measurement. Audit the stack as
four layers so the report says which one is missing instead of "measurement is weak":

| Layer | What it does | Failure looks like |
|---|---|---|
| 1. First-party identity | an owned identifier (user id, hashed email) rides every event | anonymous events only; logged-in sessions carry no identifier |
| 2. Server-side tagging | browser events relay through your server before they reach the platform | pure client-side `gtag` / `fbq`, nothing server-side |
| 3. Conversion APIs | the server posts conversions straight to each platform | no CAPI; browser pixel is the only source (`03-conversion-tracking.md`) |
| 4. Consent + signal handling | consent state propagates to every tag; modeled conversions cover the rest | banner present, firing rules never bound to it (`04-consent-and-cmp.md`) |

Layers 1 and 3 pay for themselves first. Layer 2 is the one with a hosting bill — see the
threshold below before recommending it.

### Layer 1: first-party identity

Once a user authenticates, every downstream event carries the durable identifier rather than
relying on a cookie surviving:

```js
gtag('config', 'G-XXXXXXX', {
  user_id: user.id,
  user_data: { sha256_email_address: hashEmail(user.email) },
});
```

Hash on the server or with a vetted client hash; normalize (trim, lowercase) before hashing or
the platform's match rate collapses. Audit check: a logged-in event payload with no `user_id`
and no hashed email, quoted at `file:line`, on a site that has accounts.

## What sGTM is

GTM ships in two modes:

1. **Web container (client-side)** — JS in the browser executes tags. Default.
2. **Server-side container** — your server hosts a GTM proxy that receives events from the browser, processes them, and forwards to ad platforms. It does not replace the web container: the browser still loads a Google tag, which sends its hits to your server instead of Google's.

Since 2026-11-17 every Google tag is itself a Tag Manager container (`platforms/google.md`).

## Wins from sGTM

| Benefit | Why |
|---|---|
| Server-set first-party cookies | served **same-origin** (`example.com/metrics`), cookies are set by your own server — Google calls same-origin serving the best practice |
| Fewer browser tags | vendor tags move server-side, so fewer third-party scripts run in the page |
| Better CAPI bridging | Server transforms client events into server-side conversions cleanly |
| Privacy control | Drop / hash / scrub PII before forwarding |
| Reduced ad-blocker impact | a first-party path isn't on most blocklists |

## Cost

- DevOps overhead — a long-running service.
- Hosting bill: Google sizes the recommended Cloud Run setup at about $45 per server per month and recommends at least 2 servers; managed hosts price by request volume (`recommend gtm-server`).
- Some buy-side tags don't have a server-side variant; client-side container still needed for those.

## When sGTM is worth it

There is no official spend threshold; these are judgment calls, so state them as such in a report.

- Several ad platforms whose browser events you want to relay and scrub in one place.
- A large share of Safari / iOS traffic, where script-set cookies are capped (`02-pixel-foundations.md`).
- Measured ad-blocker loss on your own analytics.
- Privacy / GDPR scrutiny that wants PII scrubbed before it leaves your infrastructure.

## When it isn't

- Low spend, where the hosting bill outweighs the measurement gain.
- Google-only setup — Google tag gateway (below) gets first-party serving without running a server.
- No engineering resources.

## Google tag gateway for advertisers (formerly "first-party mode")

Serves the Google tag and its measurement hits from a path on your own domain (the "measurement
path", e.g. `example.com/metrics`) through your existing CDN, load balancer or web server — no
tagging server to run. It needs an existing Google tag and changes no tag code on the page. It
can be combined with sGTM.

| Route | Notes |
|---|---|
| Cloudflare | one-click from Google Tag Manager / Google tag settings; free — gateway requests don't count toward other Cloudflare billing |
| Akamai, Fastly, Google Cloud Load Balancer, Amazon CloudFront | documented Google setup guides per CDN |
| Any web server / other CDN | manual reverse-proxy setup per Google's guide |

Verify: Tag Assistant → Summary → Output → Hits Sent shows requests to your measurement path,
not to Google domains. Audit implication: for a Google-only stack, recommend the gateway before
an sGTM build; a gateway is invisible to the `sgtm.*` heuristic below, so check for the
measurement path in tag `src` URLs before reporting "no first-party serving".

## Hosting options

`references/recommendations/gtm-server.md` carries the host-by-host comparison (setup effort,
pricing, pros and cons) — one copy, read it there, or run `recommend gtm-server` for the same
catalog as JSON.

## First-party domain setup

Prefer **same-origin serving**: route a path on the main domain (`example.com/metrics`) to the
tagging server through your CDN or load balancer, so the web container ships events to
`https://example.com/metrics/g/collect` instead of `https://www.google-analytics.com/g/collect`.

A subdomain (`sgtm.example.com`) pointed at the host by CNAME, or one that resolves to a
third-party IP, is weaker: Safari's ITP detects CNAME and third-party-IP cloaking and caps the
cookies those responses set at 7 days. Ad blockers also match common tagging subdomains.

## What sGTM doesn't fix

1. **Doesn't replace CAPI for non-Google platforms.** Meta CAPI, TikTok Events API, Pinterest CAPI — still use the per-platform stubs. sGTM can route Meta events through itself, but you still call Meta's CAPI.
2. **Doesn't fix consent.** Consent Mode v2 still applies.
3. **Doesn't make pixels invisible.** Anti-fingerprint browsers still detect outbound tracking.

## Audit signal

`state site <url> pixels` reports if sGTM is in use (detected via first-party `sgtm.*` subdomain in pixel script srcs). Same-origin sGTM and Google tag gateway load from a path on the site's own host, which this heuristic does not see — look for `/gtag/js?id=` or `/gtm.js?id=` served from the site's own origin before calling it absent. Absent + material ad spend → 🟡 WARN with `recommend gtm-server` (or the gateway for Google-only stacks).

In source mode, the server-side layer looks like a relay endpoint (`/api/track`, an edge worker
forwarding to `/g/collect`, a queue consumer posting to a platform CAPI). Quote it or quote its
absence. A client-side GTM container with no server-side variant inherits every blocking
problem the raw pixels have — that is a Medium on its own and a High when it is the only path
carrying conversions for a paid program.

Not a finding: a site with no paid media at all, or one whose measurement is deliberately
cookieless with no ad pixels. Skip with that reason.

## See also

- `references/recommendations/gtm-server.md` — vendor comparison + setup commands.
- `references/setup/pixel-install.md` — basic pixel install.
- Google sGTM: https://developers.google.com/tag-platform/tag-manager/server-side
- Same-origin serving: https://developers.google.com/tag-platform/tag-manager/server-side/custom-domain
- Cloud Run setup and cost: https://developers.google.com/tag-platform/tag-manager/server-side/cloud-run-setup-guide
- Google tag gateway: https://developers.google.com/tag-platform/tag-manager/gateway
- Google tag gateway on Cloudflare: https://developers.cloudflare.com/google-tag-gateway/
- Safari CNAME / third-party-IP cloaking defense: https://webkit.org/tracking-prevention/
