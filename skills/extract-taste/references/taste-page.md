# The taste page — `taste/TASTE.md`

One page that says how the user wants things to look and move, and shows it. It is plain
Markdown, so any agent or model can read it. `extract-taste` and `refine-taste` feed it,
`design-lab` builds from it, `learn-taste` proposes changes to it.

It holds personal taste, so it lives in the user's own project or private notes, never in a
public repo unless they ask.

## Format

```markdown
# Taste

## Confirmed

- **What you tap becomes the next screen; one thing stays still.** Always on the main action.
  Why: "I never lose where I am."
  See: [Motion · card to detail](some-source/index.html?solo=card-to-detail)
  <!-- 2026-01-15 · from: canvas review -->

## To confirm

- **Warm off-white grounds, never pure white.** Why: *inferred*, 3 of 4 kept pieces share it.
  See: [Palette](some-source/index.html?solo=palette)

## Rejected

- **Serif headlines in tools.** "It slows me down in a tool." <!-- 2026-01-15 -->
```

The entries above are examples of the shape, not anyone's taste.

## Rules

1. **Only the user moves a line to Confirmed.** Whatever an agent deduces waits in *To confirm*
   until they say yes. Silence is not a yes.
2. **Every rule shows itself.** Link the live piece (`?solo=<id>`) or an image. A rule nobody can
   see goes back to `extract-taste` to be built.
3. **Every rule has a why**, in the user's own words when they gave them, else marked *inferred*.
4. **Five to twelve confirmed rules.** Past that, propose what to merge or drop.
5. **Keep the rejections.** They stop the same proposal from coming back.
6. **Build from Confirmed only.** *To confirm* may inspire one variant, labelled as such.
7. **`DESIGN.md` wins inside a product.** When the two disagree, say so and let the user decide.
