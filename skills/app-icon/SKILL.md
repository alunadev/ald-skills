---
name: app-icon
description: >
  Designs and ships a product's mark as favicon, iPhone home-screen icon and PWA manifest
  icons: option sheets derived from ART-DIRECTION.md and DESIGN.md, Adrián picks, variants,
  final drawing, then build-time PNGs from one token-bound SVG (Next.js ImageResponse by
  default), manifest, theme color and the proxy exception for protected apps. Use when a
  project needs its icon or favicon for the first time, or is replacing a placeholder one.
  Not for in-app UI icons (use the project's icon set) or for setting the visual identity
  itself (use `art-direction`, then `design-md`).
---

# App icon

One drawing, three jobs: the browser tab at 16–32 px, the home screen at 180–512 px with the
corners rounded by iOS, and the Android launcher cropping it to a circle. The method below
shipped in three projects; each step exists because skipping it cost a round trip in one of
them.

**The skill proposes, Adrián decides.** Every option sheet ends with his choice, never with
yours. Write your preference as a *recommendation* next to the options.

## When to use this

- A project with a visual identity but no icon, or still showing the framework's default
  favicon.
- A placeholder icon (a photo crop, a letter in a circle) being replaced by a real mark.

**Not for:** icons inside the UI (use the project's icon set, Lucide or similar), or a project
with no visual identity yet (see Prerequisites).

## Prerequisites

Read, in this order:

1. `ART-DIRECTION.md` — the central idea, the visual attributes and **§6 "what we don't
   want"**. The icon has to pass §6 like everything else.
2. `DESIGN.md` and the token file it points to (in Next.js, usually `src/app/globals.css`).
   These are the only colors and fonts the icon may use.
3. The project's `constraints.md`, if any, and whatever icon or favicon exists today.

If they are missing:

- **No `ART-DIRECTION.md` and no `DESIGN.md`:** stop and propose `art-direction` → `design-md`
  first. An icon designed before the identity gets redesigned after it.
- **`DESIGN.md` but no art direction:** proceed from the tokens and the product's own
  vocabulary (its domain objects, its metaphors), and say so on the first sheet.
- **Neither, and Adrián wants an icon anyway:** ask for the background color, one ink color
  and at most one accent, write them as tokens in the token file first, then design with them.

Brand rules that apply to the icon as much as to the UI:

- **Tokens only.** Every color in every sheet and in the shipped SVG is a token value. No
  "slightly darker" ink for the small size.
- **No type unless it's outlined.** A monogram is fine; it ships as paths, in a family and
  weight already in `DESIGN.md` (the three-weight cap counts the icon too).
- **Official brand assets.** If the icon carries a third-party mark (the product is about that
  brand), use the official SVG paths verbatim. Never redraw them.

## Process

### Drawing the candidates: Quiver first

Adrián's first choice for drawing candidates is Quiver (Arrow, text-and-image to SVG), because
its results have been very good. It's the default, not a requirement: drawing by hand in SVG is
fine when the mark is simple geometry or Adrián prefers it.

- Call it through the Vercel AI Gateway as a chat model (`generateText` with
  `quiverai/arrow-2.5`, or the newest Arrow), asking for "only the SVG markup" and extracting
  `<svg>…</svg>`. It accepts images, so pass Adrián's photos or references with the prompt.
- One fixed style block (the identity's line, ground and accent, from the tokens) plus one
  short, concrete subject per call. Several separate calls give more varied candidates than
  one long prompt.
- Expect to normalize the output: it ignores stroke width, leaves wide margins and sometimes
  returns a broken element (a `<rect>` without size). Peñascales' `tools/iconos/ajustar.py`
  fits, re-strokes and flags broken SVGs.
- The key is `AI_GATEWAY_API_KEY`, loaded by the script from an env file and never printed.
- Check the model's price on the Gateway before running. If it isn't free, **ask before
  spending** and state the estimated cost (Arrow 2 was about 0.07 $ per icon).
- Recolor the chosen SVG to token values before it goes on a sheet.

### 1. First option sheet: three directions

Build one static HTML sheet with **three conceptually different directions**, not three
colorways of one idea. Good spreads that worked:

- an abstract mark from the product's own vocabulary (a pattern piece, a seam allowance);
- a monogram or typographic mark;
- an object or subject from the product's world (drawn in the identity's style).

Show every option in every context it will live in: 512 square, iPhone (rounded 22.5 %),
Android (circle), and the favicon at 32 and at 16 inside a mock browser tab. Hand-tune the
32 px version from the start (heavier stroke, fewer details): a sheet that only shows 512 picks
a mark that dies in the tab. HTML skeleton: [references/option-sheet.md](references/option-sheet.md).

Check each direction against `ART-DIRECTION.md` §6 before showing it. If the strongest idea
breaks a §6 rule (a needle when "sewing objects as logo" is banned), show it anyway, **flag
the conflict on the sheet**, and let Adrián decide. If he grants an exception, write it into
§6 scoped to the icon only, with the date and that he decided it.

Send the sheet to Adrián (file or artifact), with one line per option and your recommendation.

### 2. Rounds until a direction sticks

Expect two to four sheets. In practice the winning direction came from Adrián's reaction to
the first sheet ("none of these, but the objects one with a reference I'll send you"), not
from the first sheet itself. Treat his references and photos as the brief for the next sheet.

When he sends a reference, feed it to Quiver with the next round's prompts (Peñascales: two
photos of the house front gave 11 candidates in 5 calls). Adrián still picks from what comes
back.

### 3. Variants of the chosen direction

Once a direction is picked, one sheet of 4–8 named variants of it (composition, weight,
how much accent, crop). Name each one ("One single S") so the choice is unambiguous in the
log. Adrián picks one.

### 4. Final drawing

Write the chosen variant as code (or keep it as SVG files, if drawn elsewhere) with three
variants of the same mark:

| Variant | Used for | Rule |
|---|---|---|
| `app` | manifest 192/512, apple-icon 180 | Mark fills ~75–80 % of the height. Full-bleed square with the background color. |
| `maskable` | manifest `purpose: "maskable"` | Whole mark inside the **80 % safe circle** (in practice scale ~0.77–0.83 of `app`). |
| `favicon` | the tab, 32 px | Strokes ~2–2.5× heavier, or a separate simplified glyph; enlarge it until it nearly fills the square. |

Always a full-bleed square with an opaque background: iOS and Android round or crop the
corners themselves, and iOS fills transparent pixels with black.

## Implementation (Next.js App Router by default)

The mark is drawn once, as an SVG built from token values, and rendered to PNG **at build
time** with `ImageResponse` from `next/og`. No PNGs are committed; changing a token and
rebuilding changes every icon.

Files:

| File | Size | Role |
|---|---|---|
| `src/lib/app-icon/drawing.ts` | 512 canvas | `ICON_COLORS` copied from the tokens; `appIconSvg(variant)` |
| `src/lib/app-icon/render.tsx` | — | `renderAppIcon(side, variant)` → `ImageResponse` |
| `src/lib/app-icon/drawing.test.ts` | — | token test (below) |
| `src/app/icon1.tsx` | 32 | favicon variant |
| `src/app/icon2.tsx` | 192 | app variant |
| `src/app/icon3.tsx` | 512 | app variant |
| `src/app/apple-icon.tsx` | 180 | app variant (iOS rounds it) |
| `src/app/icon-maskable/route.tsx` | 512 | maskable; a route, not `icon*.tsx`, so it isn't a `<link rel="icon">` |
| `src/app/manifest.ts` | — | name, short name, description in the app's language; `display: "standalone"`; colors from `ICON_COLORS`; icons 192, 512, maskable |
| `src/app/layout.tsx` | — | `metadata.appleWebApp` (`capable`, `title`, `statusBarStyle`) and `viewport.themeColor` (both schemes if the app has a dark theme) |
| `src/proxy.ts` | — | only if access is protected: anchored exclusions for `icon*`, `apple-icon`, `manifest.webmanifest` |

Delete the framework's default `favicon.ico`. Code templates for every file:
[references/nextjs-implementation.md](references/nextjs-implementation.md).

**Other stacks:** keep the same contract — one SVG source bound to tokens, PNGs generated at
build (e.g. a `sharp` script in the build step), the same five sizes, a web manifest with a
separate maskable icon, `theme-color` and `apple-touch-icon` in `<head>`, and public access to
all of them.

**The token test.** `ICON_COLORS` is a copy of token values, because a PNG cannot read CSS.
A test reads the token file and fails if any value drifted, and fails if any color in any
variant's SVG is not in `ICON_COLORS`. Name the keys exactly like the CSS custom properties.

## Verification

Done means all of this was seen, not assumed:

1. `lint`, `typecheck`, `test` (with the token test) and `build` green. The build output lists
   the icon routes as static.
2. Production server (`next build && next start`) **with access protection switched on** (the
   access-code env var set). Without a session:
   - `/icon1`, `/icon2`, `/icon3`, `/apple-icon`, `/icon-maskable` → `200 image/png`;
   - `/manifest.webmanifest` → `200`;
   - `/` still redirects to the login screen, and `/iconX` still redirects (the exclusion is
     anchored).
3. `<head>` of the login page has `link rel="icon"` for 32/192/512, `apple-touch-icon`,
   `manifest` and `theme-color`.
4. Every PNG opened and looked at in a browser: 512, 192, 180 under an iOS rounded mask,
   maskable under a circle mask, favicon at 32 and at 16.
5. Log what could not be verified locally: the installed icon on a real iPhone and Android.
   iOS caches the home-screen icon; to see a new one, remove the app from the home screen and
   add it again.

Record in the session log the sheets shown, what Adrián chose at each round, and any §6
exception. `ART-DIRECTION.md` is a product-decision document: a PR that edits it is reviewed
and merged by Adrián.

## Last step: the Notion icon

Every project has a row in Adrián's Notion database **All my projects**. Once the icon is
chosen, set it as that page's icon, so the database shows each project's real mark:

- Use the `app` variant as a square PNG (512 px), not the favicon.
- With the Notion connector: find the project's page, upload the PNG and set it as the page
  icon. If the connector can't set an uploaded image as the icon, hand Adrián the PNG path
  and ask him to set it (page icon → Upload).
- Replacing an emoji or an older custom icon on that page is expected; say which one it
  replaced in the session log.

## What went wrong before

- **Protected app, icons behind the login.** The browser fetches the manifest without
  cookies, so the manifest and every icon 302'd to the login page and the login page had no
  favicon. Fix: proxy exclusions. Then the first exclusions were prefixes (`icon`) that also
  let `/iconX` through; anchor each one.
- **A detailed illustration as favicon.** It turns into a smudge at 16–32 px. The fix was a
  separate filled glyph enlarged to fill the square; for a line drawing, a heavier stroke
  (×2.4) did it.
- **One image for `any` and `maskable`.** A mark sized for the square can lose its edges in
  Android's circle. It fit once by luck; generate a separate maskable variant and check it
  under a circle mask instead.
- **Showing only the 512 version.** Options that look good large and fail in the tab waste a
  round. Every sheet shows 32 and 16 from the first one.
- **Starting from abstract ideas when the owner had a concrete image in mind.** Twice the
  winner came from a photo or reference Adrián brought after the first sheet. Ask early
  whether he already has a picture of it in his head.
- **Colors retyped in the manifest or the layout.** They drift from the tokens. Import
  `ICON_COLORS` everywhere a color is needed outside CSS.
- **Expecting the new icon on the phone right away.** iOS keeps the old one until the
  shortcut is removed and re-added.
