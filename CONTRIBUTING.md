# Contributing

The handbook grows one page at a time. A few rules keep it coherent instead of sprawling.

## The golden rules

1. **One page = one idea.** A concept, a paper, a pattern. Don't dump.
2. **Consolidate, don't copy.** Write in your own words. If a sentence could be lifted verbatim from the source, rewrite it.
3. **Define terms once, in the [glossary](docs/glossary.md).** Everywhere else, link to it: `[LLM-as-judge](../glossary.md#llm-as-judge)`.
4. **Cite sources.** Papers link to arXiv; claims link to the paper note that backs them.
5. **Relative links only** (this is MkDocs, not Obsidian — no `[[wikilinks]]`).

## Page types & templates

| Adding… | Put it in… | Start from |
| --- | --- | --- |
| A paper note | `docs/papers/` | [`docs/papers/_template.md`](docs/papers/_template.md) |
| A synthesis | `docs/syntheses/` | copy an existing one |
| A concept | `foundations/` · `architecture/` · `evaluation/` | the section's `index.md` lists what's wanted |
| A pattern | `docs/patterns/` | — |

Filenames: lowercase-kebab-case. Paper notes are prefixed with the arXiv id, e.g. `2308.11432-llm-agent-survey.md`.

## Workflow

1. Branch, add/edit pages, run `make build` (strict — it must pass).
2. `make serve` to eyeball it locally.
3. Open a PR. A maintainer reviews for accuracy and fit. For learning tasks, this review **is** the verification step.

## Authorship & credit

Authored pages carry a **byline** rendered from frontmatter — credit for you, accountability for the claims (your name is on them; be ready to defend them).

```yaml
authors: ["Your Name"]     # who wrote THIS page
reviewers: ["AC"]          # who reviewed / vouched for it
```

- **Individual/team pages** (paper notes, syntheses, concept pages, patterns) **must** set `authors`. The byline shows **"By …"**, or **"Notes by …"** on paper notes.
- **Communal pages** (glossary, `index.md`, section landings) carry **no** byline — they're collectively owned; git history is their record. Don't add `authors` to them.
- **Author vs editor.** `authors` = whoever wrote substantial content. Small fixes/typos are credited by git history, **not** by adding yourself to `authors`. If you materially rewrite a page, add yourself.
- **A byline is not ownership.** It records who wrote *this version* — anyone may improve any page. Don't treat a page as "yours".

### Paper notes: don't confuse note authors with the paper's authors

On a paper note, two different sets of people appear — keep them distinct:

- The **byline** ("Notes by …") = you, the note writer. Rendered from `authors`.
- The **paper's own authors** = named in the `!!! quote "Paper"` citation card in the body (e.g. *Wang et al. (2023)*). Edit them directly in that card.

Never label the note writer "Author" on a paper note — always "Notes by".

## Navigation

Nav order is controlled by [`docs/.pages`](docs/.pages) (awesome-pages plugin). New pages appear automatically inside their section — you usually don't touch nav. Reorder a section by adding a `.pages` file in that folder.
