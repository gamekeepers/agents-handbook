---
title: Harness teardown — aider and smolagents
tags: [syntheses, agents, harness]
authors: []
reviewers: []
status: draft
---
# Harness teardown: aider and smolagents

Two working agentic harnesses, read at the source. They are paired because they
disagree about how an agent takes an action: aider parses edits out of prose,
smolagents has the model write Python. Our own harness does neither — it emits
JSON tool calls — which makes this a three-way comparison, not a two-way one.

!!! warning "Status: scaffold"
    The `aider` and `smolagents` columns are empty by design — created before the
    reading, filled by lookup, one file at a time. The `anatomy today` column is
    answered, because it is our own code and we can read it directly.

## Scope

**Source read at these commits.** Every `file:line` below is only meaningful
against these SHAs; both repos move weekly.

| Harness | Repo | Commit |
| --- | --- | --- |
| aider | `Aider-AI/aider` | `5dc9490` |
| smolagents | `huggingface/smolagents` | `30bb116` |
| anatomy | `gamekeepers/agent-anatomy` | `e5bba69` |

*What was not read:* _(name it — a few files out of tens of thousands of lines;
saying so is a credibility move, not an apology)_

The third column dates fastest, because it is the only one we can change. It
describes `anatomy` at `e5bba69` (2026-09-03), the commit that added stop
conditions and the logged failure taxonomy.

## The comparison

The payload. A reader should be able to skim this and stop.

| | aider | smolagents | anatomy today |
| --- | --- | --- | --- |
| **1. The loop** — where it lives; every stop condition, beyond a turn cap | | | `run_task`, `agent.py:86`. Six endings actually reachable: 1. prose with no tool call is `completed`, or `non_attempt` if no tool was ever called (`:92`–`:101`); 2. `token_limit` (`:103`); 3. `no_progress` after N identical calls (`:146`); 4. `turn_limit` as the default fall-through (`:76`); 5. `harness_error` (`:160`). |
| **2. Error recovery** — what the model actually sees when a tool raises; does the second failure differ? | | | `_dispatch` (`agent.py:215`) converts every exception to a string the model reads as a tool result (`:132`). **The second failure is worded identically to the first** — nothing escalates, nothing is rephrased. Only a hidden counter changes (`:139`), which stops the run rather than helping the model. |
| **3. Tool definition** — how a tool is declared and how its schema reaches the model | | | Hand-written JSON Schema: six literal `parameters={…}` blocks, `tools.py:101`–`157`, passed through `Tool.spec()` (`tools.py:34`). Nothing checks the schema against the function it describes. |
| **4. Tool results** — what enters the message list; what happens at 50KB | | | The whole result string, appended as a `tool_result` message (`agent.py:132`). No cap, so 50KB enters the context verbatim and stays for the rest of the run. Latency is logged as a literal `0.0` at both call sites (`:124`, `:131`). |
| **5. Context** — what gets dropped as history grows, and the exact line where | | | Nothing is dropped. The list starts at `agent.py:63` and only ever grows; the module docstring names this as the choice, not an oversight (`agent.py:5`). |
| **6. What surprised me** — expected and absent, or the reverse | | | The backend's `stop_reason` is captured (`client.py:62`) and written to the trajectory (`logger.py:83`), and `truncated` is a declared outcome (`logger.py:31`) — but no code branches on either. A final answer cut off at `max_tokens=1024` (`agent.py:87`) is scored `completed`. The slot exists; the detection does not. |

## Code as action vs JSON tool calls

Why smolagents has the model write code instead of emitting a tool call —
answered from the source, not from the marketing.

- **What it buys:**
- **What it costs:**
- **What it demands of the model that JSON does not:**
- **Verdict for anatomy** (name a default and an ablation):

## What this means for anatomy

Pointer to the decisions recorded in the project spec — not a copy of them.

Two rows above are already open work rather than settled design: row 2 (every
failure reads the same to the model) and row 6 (a truncated answer is scored as
a success). The teardown's job is to say what aider and smolagents put in those
cells, so the fix copies something that works instead of being invented here.
