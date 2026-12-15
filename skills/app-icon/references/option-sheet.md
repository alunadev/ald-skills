# Option sheet — HTML skeleton

Read this when building the first option sheet. One static HTML file, no build step, opened in
a browser. Every option is shown in every context it will live in, side by side, so the choice
is made on the real sizes and not on a 512 px drawing.

Labels and descriptions in the project's working language. Colors only from the project's
tokens, declared once as CSS variables at the top; fonts only from `DESIGN.md`.

```html
<!doctype html>
<html lang="es"><head><meta charset="utf-8"><title>App icon — options</title>
<style>
  /* Copied from the project's token file. Nothing else gets a color. */
  :root { --paper:#F3EAD6; --surface:#F8F1DF; --ink:#1F1C19; --soft:#6B6357; --accent:#B23324 }
  body { margin:0; padding:2rem; background:var(--surface); color:var(--ink); font-family:system-ui }
  .row { display:flex; align-items:flex-end; gap:2rem; padding:1.5rem 0;
         border-top:1px dashed var(--soft); flex-wrap:wrap }
  .label { width:15rem } .label p { font-size:.85rem; line-height:1.4 }
  figure { margin:0; text-align:center; font-size:.75rem; color:var(--soft) }
  .ios  { border-radius:22.5%; overflow:hidden; display:block }   /* iOS home screen */
  .circ { border-radius:50%;   overflow:hidden; display:block }   /* Android maskable */
  .tab  { display:flex; align-items:center; gap:.4rem; background:#fff; padding:.35rem .7rem;
          border-radius:.5rem .5rem 0 0; font-size:.8rem }        /* browser tab mock: neutral */
</style></head><body>
<h1>App icon — three directions</h1>

<!-- One <symbol> per option at 512, plus a hand-tuned favicon symbol at 32 -->
<svg width="0" height="0" style="position:absolute"><defs>
  <symbol id="A" viewBox="0 0 512 512"> <!-- option A at 512 --> </symbol>
  <symbol id="Af" viewBox="0 0 32 32">  <!-- option A at 32, heavier stroke --> </symbol>
  <!-- B, Bf, C, Cf … -->
</defs></svg>

<div class="row">
  <div class="label"><b>A · Name</b><p>One line: what it is and why it fits the central idea.</p></div>
  <figure><svg width="192" height="192"><use href="#A"/></svg>512</figure>
  <figure><svg class="ios" width="120" height="120"><use href="#A"/></svg>iPhone</figure>
  <figure><svg class="circ" width="120" height="120"><use href="#A"/></svg>Android</figure>
  <figure><div class="tab"><svg width="16" height="16"><use href="#Af"/></svg>App name</div>tab 16</figure>
  <figure><svg width="32" height="32"><use href="#Af"/></svg>32</figure>
</div>
<!-- one .row per option -->
</body></html>
```

For the Android circle, draw the 80 % safe circle as a faint dashed outline on the variants
sheet, so the maskable fit is judged, not guessed. If the app has a dark theme, repeat the
iPhone and tab figures on a dark background.

Keep sheets outside the repo while exploring (a scratch or notes folder). When Adrián wants to
keep discarded-but-liked options, save their SVGs in the repo under `docs/design/icon/` with a
short README naming which option is in use.
