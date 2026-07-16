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

## Navigation

Nav order is controlled by [`docs/.pages`](docs/.pages) (awesome-pages plugin). New pages appear automatically inside their section — you usually don't touch nav. Reorder a section by adding a `.pages` file in that folder.
