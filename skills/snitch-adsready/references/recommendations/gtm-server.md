# Recommendations — Server-side GTM hosting

Catalog the agent surfaces via `recommend gtm-server`. Companion to `16-tag-manager-server-side.md`.

## When to recommend sGTM

There is no official spend threshold — say so when recommending one.

- Several ad platforms whose browser events should be relayed and scrubbed in one place.
- A large share of Safari / iOS traffic, where script-set cookies are capped.
- An existing client-side container carrying many vendor tags.
- DevOps available to operate the host.

Google-only stack? Recommend Google tag gateway first: first-party serving with no server to run.
If none of the above applies, sGTM is over-engineering — stick with the client-side container.

## Hosting options

### Google Cloud Run (Google-recommended)

- **Pricing**: Google estimates about $45 per server per month (1 vCPU, 0.5 GB, CPU always allocated) and recommends at least 2 servers. Autoscaling 2–10 servers handles roughly 35–350 requests/sec.
- **URL**: https://developers.google.com/tag-platform/tag-manager/server-side/cloud-run-setup-guide
- **Pros**: Google's recommended deployment option (it replaced App Engine). Tag Manager can provision it automatically. Same-origin serving gives server-set first-party cookies.
- **Cons**: GCP billing setup required. Always-allocated CPU bills whether or not traffic arrives.
- **Best for**: Teams already on GCP; multi-platform relays.
- **Install**: Tag Manager → Admin → Container settings → automatically provision a tagging server, or deploy Google's image to Cloud Run by hand. Then map a same-origin path (`example.com/metrics`) through your CDN or load balancer.

### Google tag gateway for advertisers (not an sGTM host)

- **Pricing**: Free on Cloudflare (gateway requests don't count toward other Cloudflare billing); other CDNs bill their normal rates.
- **URL**: https://developers.google.com/tag-platform/tag-manager/gateway
- **Pros**: First-party serving of the Google tag with no server to run; no tag-code change; combines with sGTM later.
- **Cons**: Google tag only — doesn't relay other vendors. No server-side transforms or PII scrubbing.
- **Best for**: Google-only stacks on a supported CDN (Cloudflare, Akamai, Fastly, Google Cloud Load Balancer, Amazon CloudFront) or any web server via the manual guide.
- **Install**: Google tag / Tag Manager settings → Google tag gateway → choose the CDN integration and a measurement path; confirm hits go to the path in Tag Assistant.

### Stape.io

- **Pricing**: Free up to 10K requests/mo; Pro $20/mo (up to 500K requests); Enterprise $200/mo (up to 20M); annual billing about 20% less. Check current pricing at https://stape.io/price.
- **URL**: https://stape.io/
- **Pros**: Zero-DevOps in minutes. Multi-region hosting. Pre-built templates for Meta CAPI, TikTok Events.
- **Cons**: Vendor lock-in. Cost grows with request volume.
- **Best for**: Small/mid teams without DevOps. Fast-validation projects.
- **Install**: Sign up; paste the GTM server container config; Stape provisions the endpoint and custom domain.

### Any container host (manual setup)

- **Pricing**: Your host's container pricing.
- **URL**: https://developers.google.com/tag-platform/tag-manager/server-side/manual-setup-guide
- **Pros**: Runs where the rest of your stack runs; full control of networking and logs.
- **Cons**: You operate scaling, upgrades and the preview server.
- **Best for**: AWS- or Kubernetes-native teams. AWS App Runner closed to new customers on 2026-04-30; AWS points new container deployments to Amazon ECS Express Mode.
- **Install**: Run Google's tagging-server and preview-server images on your container platform.

## Decision matrix

| Need | Pick |
|---|---|
| Google-only stack, no server to run | Google tag gateway |
| Easiest to operate, no DevOps | Stape.io |
| Google-supported reference path | Cloud Run |
| Already on AWS / Kubernetes | manual setup on your container platform |

## What sGTM doesn't fix

- Doesn't replace per-platform CAPI. Meta CAPI, TikTok Events API still need their own templates.
- Doesn't fix consent. Consent Mode v2 still applies.
- Doesn't make pixels invisible to anti-fingerprint browsers.
- A tagging subdomain behind a CNAME or third-party IP still gets Safari's 7-day cookie cap — serve same-origin.

## See also

- `16-tag-manager-server-side.md` — sGTM and gateway mechanics.
- Google sGTM: https://developers.google.com/tag-platform/tag-manager/server-side
- Same-origin serving: https://developers.google.com/tag-platform/tag-manager/server-side/custom-domain
