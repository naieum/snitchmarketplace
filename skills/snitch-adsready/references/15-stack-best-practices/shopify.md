# Shopify — ads-tracking best practices

## Native marketing app integrations

Shopify has first-party native marketing apps for the major platforms:

| Platform | Shopify app | Setup |
|---|---|---|
| Google | Google & YouTube channel | GA4, Google Ads, Merchant Center |
| Meta | Facebook & Instagram channel | Pixel + CAPI + Catalog auto-sync |
| TikTok | TikTok app | Pixel + Events API |
| Microsoft | Microsoft Channel | UET + offline conversions |
| Pinterest | Pinterest channel | Tag + Catalog |
| Snapchat | Snapchat Ads | Pixel + CAPI |
| Reddit | Reddit Ads | Pixel + CAPI |

Use these BEFORE the manual snippet path. They handle pixel install, CAPI signing, and product-feed sync automatically.

## Web Pixel API (modern path)

Web pixels (app pixels and custom pixels under Settings → Customer events) run sandboxed and
can't read the DOM directly. They are the only tracking path on checkout, Thank you and Order
status pages, which no longer run custom scripts. `theme.liquid` still accepts storefront tags,
but script tags injected by apps are being retired:

| What | Deadline |
|---|---|
| Script tags on the Order status page | stopped running 2026-08-26 |
| Storefront `ScriptTag` create / update | blocked after 2026-10-01 |
| Storefront script tags | stop running 2027-03-01 — migrate to theme app extensions or web pixels |

Finding: an app or custom code still relying on `ScriptTag` for storefront tracking, quoted at
`file:line` or from the app list — it goes dark on 2027-03-01.

Custom pixels: Settings → Customer events → Add custom pixel. Customer privacy preferences (Shopify's CMP analog) gate when the pixel runs.

```js
analytics.subscribe("checkout_completed", (event) => {
  if (typeof fbq === "function") {
    fbq("track", "Purchase", {
      value: event.data.checkout.totalPrice.amount,
      currency: event.data.checkout.totalPrice.currencyCode,
      content_ids: event.data.checkout.lineItems.map(li => li.variant.sku),
      content_type: "product"
    }, { eventID: event.data.checkout.token });
  }
});
```

## Hydrogen (headless Shopify)

Hydrogen is React-based and runs on React Router 7 (it moved off Remix in 2025). For Hydrogen sites:
- Pixel install in `app/root.tsx` head.
- CAPI in a resource-route action (e.g. `app/routes/api.capi.$platform.tsx`).
- Consent: `<Analytics.Provider consent={…}>` loads Shopify's Customer Privacy API; current Hydrogen no longer ships `useShopifyCookies()`.

## CWV

Standard Shopify themes (Dawn, Sense, Refresh) score 80-95 on Lighthouse. CWV failures usually trace to:

1. Heavy 3rd-party apps (review widgets, popups, complex back-in-stock).
2. High-resolution hero images without `loading="eager"` + `fetchpriority="high"`.
3. Dawn theme's font loading — preload primary weight.

A Hydrogen build can score higher, but measure it — the framework guarantees nothing.

## Server-side CAPI on Shopify

You don't need to roll your own — Shopify's Marketing apps include CAPI. For custom funnels (post-purchase upsells via custom checkout extension), use the standard CAPI templates on a separate origin (Cloudflare Workers, Vercel).

## ads.txt + structured data

Shopify documents no native ads.txt setting. The common workaround (not a documented Shopify
feature — verify the result with `state site <url> ads-txt`) is to upload the file under
Content → Files and add a URL redirect from `/ads.txt` to it; the ads.txt spec allows one redirect hop. Only publishers need
it — see `08-ads-txt.md`.

Themes ship `Product` + `Offer` schema by default — that is the block a shopping feed reads, so
confirm it renders real price and availability on the product template. Organization, WebSite,
BreadcrumbList, and the rest of the schema surface are evidenced against search, not against an
ad platform: **call the Skill tool with "snitch-marketing"** for those.

## Verification

`bash ads-ready.sh state site <url>`. Shopify pixel diagnostics live at Settings → Customer events → each pixel's status.

- Script tag deprecation: https://shopify.dev/docs/apps/build/online-store/script-tag-deprecation
