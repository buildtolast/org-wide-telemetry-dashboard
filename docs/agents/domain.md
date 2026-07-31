# Domain docs

Single-context layout: one `CONTEXT.md` and one `docs/adr/` at the repo root.

- `CONTEXT.md` — glossary and ubiquitous language only. No implementation details.
- `docs/adr/` — architectural decisions: hard to reverse, surprising without context, and the result of a real trade-off.

When implementing a feature in this repo, read `CONTEXT.md` for vocabulary and check `docs/adr/` for decisions already made in the area you're touching before proposing new ones.
