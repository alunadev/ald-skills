Activates the App Icon skill to design and ship a product's favicon, iPhone
home-screen icon and PWA manifest icons.

Usage: /app-icon [the project, or what the icon should evoke]

What it does:
1. Loads the app-icon skill
2. Reads ART-DIRECTION.md, DESIGN.md and the token file (stops and proposes
   `art-direction` / `design-md` first if there is no identity yet)
3. Builds a first option sheet with three different directions, each shown at
   512, on the iPhone, in the Android circle and as a 32/16 favicon. Candidates
   are drawn with Quiver (Arrow) through the AI Gateway by default
4. Iterates sheets until Adrián picks a direction, then a sheet of named
   variants; Adrián picks one
5. Writes the final mark as one token-bound SVG with app, maskable and favicon
   variants
6. Wires it in: build-time PNGs with ImageResponse, manifest, themeColor,
   appleWebApp, and the proxy exception for protected apps
7. Verifies: token test, build, every icon 200 without a session, and each PNG
   looked at
8. Offers to set the icon as the project's page icon in Notion, and asks first

When to use:
- A project with an identity but no icon, or still on the default favicon
- Replacing a placeholder icon with a real mark

When not to use:
- Icons inside the UI — use the project's icon set
- No visual identity yet — run `art-direction`, then `design-md`
