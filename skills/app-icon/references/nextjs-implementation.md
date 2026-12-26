# App icon in Next.js (App Router) — code templates

Read this when the drawing is final and it is time to wire it into a Next.js app. Templates are
the shape that shipped in three projects; rename identifiers to the project's conventions, and
write comments in the project's language.

Before writing any of it, read the version-matched Next.js docs in the project:
`node_modules/next/dist/docs/01-app/03-api-reference/03-file-conventions/01-metadata/app-icons.md`
and `.../manifest.md`. These templates were written against Next.js 16.

## Contents

1. `drawing.ts` — the one source of the mark
2. `render.tsx` — SVG → PNG with `ImageResponse`
3. The icon routes
4. `manifest.ts`
5. `layout.tsx` — `themeColor` and `appleWebApp`
6. Proxy exception (protected apps)
7. `drawing.test.ts` — the token test
8. Variant: the mark comes from SVG files instead of code
9. Variant: a third-party brand mark

---

## 1. `src/lib/app-icon/drawing.ts`

One function draws every variant on a 512 × 512 canvas. Colors are copied from the tokens
because a PNG cannot read CSS variables; the test in §7 keeps them honest.

```ts
/**
 * PNG output can't read CSS tokens, so the colors are copied from `src/app/globals.css`
 * (`--paper`, `--ink`, `--accent`…). drawing.test.ts checks they still match.
 */
export const ICON_COLORS = {
  paper: "#f3ead6",
  ink: "#1f1c19",
  accent: "#b23324",
} as const;

export type AppIconVariant = "app" | "maskable" | "favicon";

/**
 * - app: manifest 192/512 and apple-icon; the mark fills ~78 % of the height.
 * - maskable: Android crops to a circle (or other shapes); the mark fits the 80 % safe circle.
 * - favicon: the tab at 32 px; heavier stroke so thin lines survive.
 */
const VARIANTS: Record<AppIconVariant, { scale: number; stroke: number }> = {
  app: { scale: 1.2, stroke: 1 },
  maskable: { scale: 1, stroke: 1 },
  favicon: { scale: 1.25, stroke: 2.4 },
};

export function appIconSvg(variant: AppIconVariant): string {
  const { scale, stroke } = VARIANTS[variant];
  const { paper, ink, accent } = ICON_COLORS;
  return [
    `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">`,
    `<rect width="512" height="512" fill="${paper}"/>`, // full bleed: the OS rounds the corners
    `<g transform="translate(256 256) scale(${scale}) translate(-256 -256)">`,
    // Replace these two paths with the mark: centered on (256, 256), widths multiplied by `stroke`.
    `<path d="M256 96V416" fill="none" stroke="${ink}" stroke-width="${10 * stroke}"/>`,
    `<path d="M136 256H376" fill="none" stroke="${accent}" stroke-width="${12 * stroke}"/>`,
    `</g>`,
    `</svg>`,
  ].join("");
}

export function appIconDataUri(variant: AppIconVariant): string {
  return `data:image/svg+xml;base64,${Buffer.from(appIconSvg(variant)).toString("base64")}`;
}
```

Why a string of SVG rendered through `<img>` rather than JSX `<svg>` inside `ImageResponse`:
Satori (the renderer behind `ImageResponse`) supports only part of SVG and CSS. An SVG data URI
is rasterized whole, so transforms, ellipses and stroke joins come out exactly as in the
option sheet.

Keep text out of the mark. `ImageResponse` needs font files loaded by hand for any text, and
outlined paths render identically everywhere. A monogram becomes paths before it ships.

## 2. `src/lib/app-icon/render.tsx`

```tsx
import { ImageResponse } from "next/og";
import { appIconDataUri, type AppIconVariant } from "./drawing";

/** Square PNG of the icon, generated at build time by the icon routes. */
export function renderAppIcon(side: number, variant: AppIconVariant = "app") {
  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex" }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={appIconDataUri(variant)} alt="" width={side} height={side} />
      </div>
    ),
    { width: side, height: side },
  );
}
```

## 3. The icon routes

| File | Size | Variant | Becomes |
|---|---|---|---|
| `src/app/icon1.tsx` | 32 | `favicon` | `<link rel="icon" sizes="32x32">` (the tab) |
| `src/app/icon2.tsx` | 192 | `app` | `<link rel="icon">` + manifest |
| `src/app/icon3.tsx` | 512 | `app` | `<link rel="icon">` + manifest |
| `src/app/apple-icon.tsx` | 180 | `app` | `<link rel="apple-touch-icon">` |
| `src/app/icon-maskable/route.tsx` | 512 | `maskable` | manifest only |

Numbered `icon*.tsx` files are how Next.js emits several icons; they sort lexically, so the
favicon is `icon1`. Each one:

```tsx
import { renderAppIcon } from "@/lib/app-icon/render";

export const size = { width: 32, height: 32 };
export const contentType = "image/png";

export default function Icon() {
  return renderAppIcon(size.width, "favicon");
}
```

`apple-icon.tsx` is the same with `size = 180` and the default `app` variant.

The maskable icon is a plain route handler, not an `icon*.tsx`, so it does not show up as a
`<link rel="icon">` (a shrunken mark in the tab looks wrong):

```tsx
import { renderAppIcon } from "@/lib/app-icon/render";

// Not an icon*.tsx, so it isn't emitted as <link rel="icon">. Reads nothing from the request,
// so it is generated at build time.
export const dynamic = "force-static"; // delete this line if next.config has cacheComponents

export function GET() {
  return renderAppIcon(512, "maskable");
}
```

Check `next.config` for `cacheComponents` before keeping the `dynamic` line:

- **`cacheComponents: true`:** delete it. The build rejects that export, and the route is
  prerendered anyway because it reads nothing at request time.
- **Without it:** keep it. `GET` handlers are dynamic by default since Next.js 15.

Delete `src/app/favicon.ico` if `create-next-app` left one: it wins in some browsers and shows
the Next.js logo.

## 4. `src/app/manifest.ts`

Name and description in the app's own language. Colors from `ICON_COLORS`, never retyped.

```ts
import type { MetadataRoute } from "next";
import { ICON_COLORS } from "@/lib/app-icon/drawing";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "…",
    short_name: "…", // what shows under the home-screen icon: ≤ 12 characters
    description: "…",
    lang: "es",
    start_url: "/",
    display: "standalone",
    background_color: ICON_COLORS.paper,
    theme_color: ICON_COLORS.paper,
    icons: [
      { src: "/icon2", sizes: "192x192", type: "image/png" },
      { src: "/icon3", sizes: "512x512", type: "image/png" },
      { src: "/icon-maskable", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
  };
}
```

## 5. `src/app/layout.tsx`

```tsx
import type { Metadata, Viewport } from "next";
import { ICON_COLORS } from "@/lib/app-icon/drawing";

export const metadata: Metadata = {
  title: "…",
  description: "…",
  appleWebApp: { capable: true, title: "…", statusBarStyle: "default" },
};

// Browser bar and installed-app chrome in the background color.
export const viewport: Viewport = {
  themeColor: ICON_COLORS.paper,
};
```

With a dark theme, give `themeColor` both schemes, each from its token:

```ts
themeColor: [
  { media: "(prefers-color-scheme: light)", color: "#ffffff" },
  { media: "(prefers-color-scheme: dark)", color: "#0c0c0b" },
],
```

`statusBarStyle: "black-translucent"` lets content run under the iOS status bar; use it only
when the layout already pads for the safe area.

## 6. Proxy exception (protected apps)

Browsers request the manifest without cookies, always, and the login screen needs its own
favicon. Exclude the icon routes and the manifest from the access check, each one **anchored**
so `/iconX` or `/icon-secret` stay protected:

```ts
// src/proxy.ts (Next.js 16; `middleware.ts` in older projects)
export const config = {
  matcher: [
    "/((?!login$|_next/static/|_next/image$|favicon\\.ico$|manifest\\.webmanifest$|icon(?:\\d+|-maskable)?$|apple-icon$).*)",
  ],
};
```

Adapt the login path and any other public paths the app already has. Test the anchoring (§
Verification in SKILL.md): `/iconX` must still redirect.

## 7. `src/lib/app-icon/drawing.test.ts`

Vitest. Adjust the token-file path and the regex if tokens are not plain `#rrggbb`.

```ts
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { appIconSvg, ICON_COLORS } from "./drawing";

const css = readFileSync(join(process.cwd(), "src/app/globals.css"), "utf8");

function token(name: string): string | undefined {
  return css.match(new RegExp(`--${name}:\\s*(#[0-9a-fA-F]{6})`))?.[1]?.toLowerCase();
}

describe("app icon", () => {
  it("uses the same colors as the tokens", () => {
    for (const [name, value] of Object.entries(ICON_COLORS)) {
      expect(token(name), name).toBe(value);
    }
  });

  it("uses no color outside the tokens", () => {
    for (const variant of ["app", "maskable", "favicon"] as const) {
      const colors = appIconSvg(variant).match(/#[0-9a-fA-F]{6}/g) ?? [];
      for (const color of colors) expect(Object.values(ICON_COLORS)).toContain(color);
    }
  });

  it("thickens the stroke in the favicon", () => {
    expect(appIconSvg("app")).toContain('stroke-width="10"');
    expect(appIconSvg("favicon")).toContain('stroke-width="24"');
  });

  it("draws the maskable mark smaller than the app mark", () => {
    expect(appIconSvg("maskable")).toContain("scale(1)");
    expect(appIconSvg("app")).toContain("scale(1.2)");
  });
});
```

Keys of `ICON_COLORS` named exactly like the CSS custom properties make the first test a loop
with no mapping table.

## 8. Variant: the mark comes from SVG files

When the mark was drawn elsewhere (Quiver, Figma, an illustrator), keep two files in
`src/lib/app-icon/` and scale them instead of transforming paths:

- `mark.svg`: the full drawing, for `app` and `maskable`.
- `glyph.svg`: a simpler filled version for the favicon, because a detailed illustration does not
  read at 16–32 px. Crop its `viewBox` to a square around the shape, so it fills the tab.

`drawing.ts` keeps only `ICON_COLORS` and `AppIconVariant`. This `render.tsx` replaces the one in
§2 with the same signature, so the routes in §3 don't change:

```tsx
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ImageResponse } from "next/og";
import { ICON_COLORS, type AppIconVariant } from "./drawing";

// Share of the square each file takes. Measure the art inside its own box and adjust: the whole
// mark has to fit the 80 % safe circle in `maskable`.
const ART: Record<AppIconVariant, { file: string; scale: number }> = {
  app: { file: "mark.svg", scale: 0.9 },
  maskable: { file: "mark.svg", scale: 0.77 },
  favicon: { file: "glyph.svg", scale: 0.96 },
};

// Synchronous on purpose: with cacheComponents, an async file read makes the route dynamic.
function svgDataUri(file: string) {
  const data = readFileSync(join(process.cwd(), "src/lib/app-icon", file));
  return `data:image/svg+xml;base64,${data.toString("base64")}`;
}

/** Square PNG of the icon, generated at build time by the icon routes. */
export function renderAppIcon(side: number, variant: AppIconVariant = "app") {
  const { file, scale } = ART[variant];
  const drawn = Math.round(side * scale);
  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex", alignItems: "center",
        justifyContent: "center", background: ICON_COLORS.paper }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={svgDataUri(file)} alt="" width={drawn} height={drawn} />
      </div>
    ),
    { width: side, height: side },
  );
}
```

If `mark.svg` paints its own background, it has to be the same token as the square behind it, or
the edge shows.

The test keeps the first case of §7 and replaces the others with one that reads the files:

```ts
it("uses only token colors in the SVG files", () => {
  const allowed = ["none", ...Object.values(ICON_COLORS)];
  for (const file of ["mark.svg", "glyph.svg"]) {
    const svg = readFileSync(join(process.cwd(), "src/lib/app-icon", file), "utf8");
    const colors = [...svg.matchAll(/(?:fill|stroke|stop-color)\s*[=:]\s*["']?([^"';}]+)/g)];
    expect(colors.length, file).toBeGreaterThan(0);
    for (const [, color] of colors) expect(allowed, file).toContain(color.trim().toLowerCase());
  }
});
```

It also rejects `currentColor`, which turns black inside an `<img>`. Generated SVGs often use it,
or a near-miss of the ink: replace both with the token value. A shape with no `fill` at all also
paints black, and the test can't see it, so look at the PNG.

## 9. Variant: a third-party brand mark

When the icon carries another brand's mark (the product is about that brand), copy the official
SVG paths verbatim from the brand's own asset (keep the file in `public/brand/`), and note the
source in a comment. Never redraw or approximate it. Everything else about the pipeline is
unchanged.
