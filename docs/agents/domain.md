# Domain Docs

How the engineering skills should consume this repository's domain documentation when exploring the codebase.

## Layout

This is a single-context repository:

- `CONTEXT.md` at the repository root contains the domain vocabulary.
- `docs/adr/` contains architectural decision records.

## Before exploring

Read:

- `CONTEXT.md`
- ADRs under `docs/adr/` that concern the area being changed

If these files do not exist, proceed silently. Do not suggest creating them upfront. The `domain-modeling` skill creates them lazily when terms or decisions are resolved.

## Use the glossary’s vocabulary

When output names a domain concept—in an issue title, refactor proposal, hypothesis, or test name—use the term defined in `CONTEXT.md`. Do not drift toward synonyms the glossary explicitly avoids.

If a needed concept is absent, reconsider whether the term belongs to the project or note the gap for `domain-modeling`.

## Flag ADR conflicts

If proposed work contradicts an existing ADR, surface the conflict explicitly rather than silently overriding the decision.
