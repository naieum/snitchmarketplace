# Remix / React Router 7 — ads-tracking best practices

React Router v7 is the next major version of Remix after v2: `@remix-run/*` imports become
`react-router`, `LiveReload` is gone (Vite handles reload), `json()` / `defer()` give way to
returning plain objects and promises, and route modules get generated `Route.*Args` types. A site
still on Remix v2 follows the same patterns with the old import paths. Upgrade guide:
https://reactrouter.com/upgrading/remix

## Pixel install

`app/root.tsx` renders the `<html><head>` shell.

```tsx
import { Links, Meta, Outlet, Scripts, ScrollRestoration } from "react-router";

export default function App() {
  return (
    <html lang="en">
      <head>
        <Meta />
        <Links />
        <script dangerouslySetInnerHTML={{ __html: `
          window.dataLayer = window.dataLayer || [];
          function gtag(){dataLayer.push(arguments);}
          gtag('consent','default',{ad_storage:'denied',ad_user_data:'denied',ad_personalization:'denied',analytics_storage:'denied',wait_for_update:500});
        ` }} />
        <script async src={`https://www.googletagmanager.com/gtag/js?id=${import.meta.env.VITE_GA_ID}`} />
        <script dangerouslySetInnerHTML={{ __html: `
          gtag('js', new Date());
          gtag('config', '${import.meta.env.VITE_GA_ID}');
        ` }} />
      </head>
      <body>
        <Outlet />
        <ScrollRestoration />
        <Scripts />
      </body>
    </html>
  );
}
```

For SPA-style page-view fires, use `useLocation` in a top-level layout and send a `page_view` on
change (GA4 enhanced measurement can also track history changes).

## Server-side CAPI

Loaders + actions run server-side, perfect for CAPI bridging. Add a resource route, e.g. `app/routes/capi.$platform.ts`:

```ts
import type { Route } from "./+types/capi.$platform";
import { sendMetaCapiEvent } from "~/lib/meta-capi";

export async function action({ request, params }: Route.ActionArgs) {
  const body = await request.json();
  switch (params.platform) {
    case "meta":
      await sendMetaCapiEvent({ ... });
      break;
  }
  return Response.json({ ok: true });
}
```

Cloudflare adapter caveat: use Web Crypto, not `node:crypto`.

## CWV

- Use `<Form>` for POSTs; fewer client roundtrips.
- Loaders run on the server; ship minimal data.
- Return slow data as an un-awaited promise from the loader (streamed into `<Await>`) so the shell paints first.
- For the LCP element, set `<img fetchpriority="high">` — the framework doesn't do this for you.

## Verification

`state site` + `state crux` + `score`.
