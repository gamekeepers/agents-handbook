# Glossary

The single source of truth for terminology. Define a term **once** here; link to it from everywhere else (`../glossary.md#term`). Keep definitions to a short paragraph. Add the source paper where a term originates.

!!! note "Status: seed"
    Seeded with a starter set. The [reading-consolidation task](syntheses/agents-and-evaluation.md) will expand this to the shared vocabulary for the Agentic Evaluation project (target ≥12 terms).

### Agent
An LLM-driven system that pursues a goal by iterating over a loop of *perceive → plan → act*, using tools and memory rather than producing a single response. See [the agent loop](foundations/agent-loop.md).

### Agent loop
The control cycle an agent runs: observe state, decide the next action (often via reasoning), execute it (a tool call or message), observe the result, repeat until done. ReAct is one instantiation.

### Memory
Mechanisms that let an agent carry information across steps. Commonly split into **short-term** (the working context / scratchpad) and **long-term** (retrievable external store, often vector-indexed).

### Planning
Deciding a sequence of actions toward a goal before (or while) acting — from simple step-by-step reasoning to explicit task decomposition and re-planning on failure.

### Tool use
Also called *tool learning*. An agent invoking external functions (search, code execution, APIs) to act on the world or fetch information beyond the model's parameters.

### LLM-as-judge
Using an LLM to score or compare outputs against a rubric, in place of (or alongside) human raters. Fast and scalable, but carries biases (position, verbosity, self-preference) that must be controlled for.

<!-- Add new terms alphabetically-ish; each gets an H3 so it has a #anchor to link to. -->
