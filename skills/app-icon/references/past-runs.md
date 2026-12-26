# Past runs — what was actually done, round by round

Read this before planning the rounds of a new icon, or when a round stalls. Three real runs,
with the projects made anonymous: what was shown, what Adrián answered (translated), which
tools were used, and what it cost.

| Run | Rounds | Drawn with | Winner came from |
|---|---|---|---|
| A · App about a car | 1 | Hand-written SVG around the official mark | The first sheet |
| B · App about a place | 3, over two days | Traced SVG, then Quiver | Photos he sent on day two |
| C · Craft-learning app | 4 sheets in ~17 minutes | Hand-written SVG | A reference image he sent |

## Tools, and what each was for

| Step | Tool |
|---|---|
| Study earlier implementations and the identity docs | Shell reads: earlier projects' icon files, `ART-DIRECTION.md`, `DESIGN.md`, the token file, the proxy, the Next.js docs in `node_modules/next/dist/docs` |
| Quick sheet, one round expected | `show_widget`: options drawn inside the chat (run A) |
| Full sheets | One HTML file per round in the scratch folder, served with `python3 -m http.server`, opened in the built-in browser (B, C) |
| Check the sheet before asking | Browser screenshot and zoom |
| The decision | `AskUserQuestion`, recommended option first and marked as such |
| Candidates of a figurative subject | Quiver through the Vercel AI Gateway, photo attached (B) |
| Verification | `next build` + `next start`, unauthenticated requests, `<head>` inspection, every PNG on one contact sheet |

## Run A — one round

1. He asked for a proposal: the brand's own mark could work, but he wanted an approach first.
2. Four options in the chat with `show_widget`, at home-screen and small sizes. The brand's
   paths were copied verbatim from the logo already in the repo.
3. "Option C": the official letter over a charge bar, black ground, one green accent.
4. One shared drawing rendered by `icon.tsx` (512) and `apple-icon.tsx` (180), plus the
   manifest. Checked by downloading the PNG without a session and opening it. Two minutes from
   choice to production.

It used one image for both `any` and `maskable`, and had no 32 px version. Runs B and C split
them; follow those.

## Run B — two failed rounds, then photos

1. **Brief:** the building's silhouette from above. The outline already in the repo cut off a
   round tower, so the roof was traced again over the aerial photo.
2. **Round 1:** three color treatments, first asked as text. He answered "I'd like to see the
   three options visually". Rebuilt as a page: light and dark home screen, a browser tab, real
   32 and 16 px. Then: "none, I don't like it; leave it and tomorrow I'll try to give you photos
   of the front". He did settle one thing: the favicon goes without margin.
3. **Day two:** he sent two phone photos (HEIC, which could not be opened from disk) and then a
   shared album link, which worked in the browser. He wanted a straight-on view, not the
   perspective from the ground.
4. **Round 2:** a flat elevation drawn by hand became a thin strip at icon size. Discarded
   before showing it as a candidate.
5. **Round 3:** "use Quiver if you need it", then "it can do illustrations too". Five calls with
   the photo attached: filled glyph, line icon, glyph with the tower as hero, ink illustration,
   color illustration. They returned **11 candidates for about $2.90**; the three glyph calls
   were about $0.63 of that, the illustrations the rest.
6. Some files held several `<svg>` blocks; they were split and put on one page. He asked where
   the page was, so it was opened next to the chat and its address given.
7. He kept four and chose the ink illustration "for now". The app icon uses it at 0.9 scale,
   maskable at 0.77. The favicon uses a filled glyph, because the illustration does not read at
   32 px. The other two stayed in the repo with a README.
8. Verification found the login screen still showing the old icon from a separate image.

The illustration shipped with its own background and greys, outside the tokens. That is the gap
the SVG-file color test now closes.

## Run C — four sheets in one sitting

1. **Sheet 1, three directions:** a pattern piece, a seam allowance, a serif monogram. "Show me
   alternatives of A and B, several of each. C is out."
2. **Sheet 2:** those alternatives were being drawn when he added "think of sewing objects".
   That replaced the round.
3. **Sheet 3, six objects:** needles, buttons, a pin, a spool. `ART-DIRECTION.md` §6 banned
   needles and spools as a logo, and the question said so. He sent a reference image instead of
   picking; it went on the sheet as option 7, with a second version that ended in a stitched
   line. The recommendation was the stitched one.
4. **Sheet 4, seven named variants:** "make alternatives of 7; it doesn't have to match the
   photo, it's for the concept". Then: "I like 2, I'll keep that one" ("One single S"), which was
   not the recommended direction.
5. The drawing became code with three variants (favicon stroke ×2.4, maskable at 1 against 1.2
   for the app icon). The §6 exception, scoped to the icon, went in the same PR for him to
   approve.
6. The first build failed on `export const dynamic` in the maskable route, because the project
   uses `cacheComponents`. Verified with the access code on, then a PR he merged. All sheets
   were kept in the notes folder.

## What the three have in common

- **Ask for the picture in his head first.** In B and C the winner came from something he sent
  after seeing options he did not want.
- **Show, then ask.** A question about options he cannot see only earns "show me".
- **His message mid-round replaces the round.** Stop the sheet in progress and follow it.
- **The recommendation is often not the choice.** Keep every option equally finished.
- **Say where the sheet is**, with its address, every time.
