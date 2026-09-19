# Glossary

The single source of truth for terminology. Define a term **once** here; link to it from everywhere else (`../glossary.md#term`). Keep definitions to a short paragraph. Add the source paper where a term originates.

!!! note "Status: seed"
    Seeded with a starter set. The [reading-consolidation task](syntheses/agents-and-evaluation.md) will expand this to the shared vocabulary for the Agentic Evaluation project (target ≥12 terms).

### Agent
An LLM-driven system that pursues a goal by iterating over a loop of *perceive → plan → act*, using tools and memory rather than producing a single response. See [the agent loop](foundations/agent-loop.md).

### Agent loop
The control cycle an agent runs: observe state, decide the next action (often via reasoning), execute it (a tool call or message), observe the result, repeat until done. ReAct is one instantiation.

### Code-as-action
A tool-calling paradigm where the model writes a snippet of code (e.g. Python) that calls the available tools directly, instead of emitting a single structured tool-call object (JSON name + arguments) per turn. Lets the model compose several tool calls, intermediate variables, and control flow in one turn, at the cost of needing a constrained execution environment to run arbitrary model-generated code safely. Source: smolagents.

### Edit format
The text convention a harness uses to get a code change out of the model, in place of a JSON tool-call schema — e.g. SEARCH/REPLACE blocks, whole-file rewrites, or unified diffs. The model writes the edit as part of a normal chat completion and the harness parses it back out, rather than the model calling an "edit" tool directly. 
Source: aider.

### Memory
Mechanisms that let an agent carry information across steps. Commonly split into **short-term** (the working context / scratchpad) and **long-term** (retrievable external store, often vector-indexed).

### Planning
Deciding a sequence of actions toward a goal before (or while) acting — from simple step-by-step reasoning to explicit task decomposition and re-planning on failure.

### Reflection
A harness re-sending itself a synthetic follow-up message after a turn, to correct or continue the previous action — e.g. surfacing a lint error, a test failure, or a malformed edit back to the model as if it were the next turn's input. Distinct from a retry: the message content differs from the original prompt, and it counts against its own bound rather than the turn cap. 
Source: aider.

### Tool use
Also called *tool learning*. An agent invoking external functions (search, code execution, APIs) to act on the world or fetch information beyond the model's parameters.

### LLM-as-judge
Using an LLM to score or compare outputs against a rubric, in place of (or alongside) human raters. Fast and scalable, but carries biases (position, verbosity, self-preference) that must be controlled for.

<!-- Add new terms alphabetically-ish; each gets an H3 so it has a #anchor to link to. -->
