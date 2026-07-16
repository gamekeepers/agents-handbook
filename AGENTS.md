# Agent Guide — Agents Handbook

Instructions for AI agents contributing to this repo. Read [CONTRIBUTING.md](CONTRIBUTING.md) first — this adds the machine-specific rules.

## What you may add

- **Paper notes** in `docs/papers/` — one file per paper, from [`_template.md`](docs/papers/_template.md), filename `<arxiv-id>-<slug>.md`.
- **Syntheses** in `docs/syntheses/` — cross-paper writeups.
- **Concept pages** in `foundations/`, `architecture/`, `evaluation/`, `patterns/` — only when you have consolidated material, not empty stubs.
- **Glossary entries** in `docs/glossary.md` — add a term with a one-paragraph definition and an anchor.

## Rules

1. **Consolidate in your own words.** Never paste abstracts or copyrighted text. Summaries must be substantially shorter and reworded.
2. **One idea per page.** Keep pages focused.
3. **Every new term → the glossary**, defined once; link to it elsewhere with a relative link `../glossary.md#term`.
4. **Cite.** Link claims back to the paper note (`../papers/<id>-<slug>.md`) that supports them.
5. **Relative links only** — no Obsidian `[[wikilinks]]`.
6. **It must build.** Run `mkdocs build --strict`; broken links or nav warnings fail CI. Fix before opening the PR.
7. **Open a PR; do not push to `main`.** A human reviews for accuracy.
8. **Don't rewrite the `nav`** — awesome-pages picks up new files. Only add a folder `.pages` if order genuinely matters.

## Authorship

- Authored pages set `authors` (the writers) and `reviewers`; a byline renders from them. Communal pages (glossary, indexes) set **neither**.
- When *you* (an agent) generate a page, **do not put a human's name in `authors`** unless a human actually wrote it — that would be false credit. Leave `authors: []` for a human to claim on review, and record your involvement in the PR description instead.
- On paper notes, the writer's byline ("Notes by …") is separate from the **paper's** authors, which go in the `!!! quote "Paper"` citation card in the body. Never conflate them.

## Frontmatter for paper notes

```yaml
---
title: <Short paper title>
arxiv: <id>
tags: [agents, evaluation, ...]   # for the tags index; reuse existing tags
authors: []                       # human note writer(s); leave empty if agent-drafted
reviewers: []
status: draft                     # draft | reviewed
---
```

## House style

Prefer short paragraphs, bulleted takeaways, and admonitions (`!!! note`, `!!! warning`) for emphasis. Use mermaid fenced blocks for diagrams. Keep a "Relevance to our work" section on paper notes — that's what makes this a *lab* handbook, not a generic wiki.
