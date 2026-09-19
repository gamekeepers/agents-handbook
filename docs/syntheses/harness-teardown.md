---
title: Harness teardown — aider and smolagents
tags: [syntheses, agents, harness]
authors: [Ummesalma Diwan]
reviewers: [Ankush Chander]
status: draft
---
# Harness teardown: aider and smolagents

Two working agentic harnesses, read at the source. They are paired because they
disagree about how an agent takes an action: aider parses an [edit
format](../glossary.md#edit-format) out of prose, smolagents has the model
write [code-as-action](../glossary.md#code-as-action). Our own harness does
neither — it emits JSON tool calls — which makes this a three-way comparison,
not a two-way one.

## Scope

**Source read at these commits.** Every `file:line` below is only meaningful
against these SHAs; both repos move weekly.

| Harness | Repo | Commit |
| --- | --- | --- |
| aider | `Aider-AI/aider` | `5dc9490` |
| smolagents | `huggingface/smolagents` | `30bb116` |
| anatomy | `gamekeepers/agent-anatomy` | `e5bba69` |

*What was not read:* the non-default coders (`wholefile_coder.py`,
`udiff_coder.py` and their `_func`/`_fenced` variants), aider's GUI/voice
front ends, and smolagents' `CodeAgent` and `gradio_ui.py` — only
`ToolCallingAgent` was read in the depth this teardown needed.

The third column dates fastest, because it is the only one we can change. It
describes `anatomy` at `e5bba69` (2026-09-03), the commit that added stop
conditions and the logged failure taxonomy.

## The comparison

| | aider | smolagents | anatomy today |
| --- | --- | --- | --- |
| **1. The loop** — where it lives; every stop condition, beyond a turn cap | Three stop conditions beyond the turn cap, one of which resumes generation rather than stopping: `max_reflections=3` bounds the real agent loop ([base_coder.py:939][aider-loop-maxrefl]); a `ContextWindowExceededError` hard-stops with no retry ([base_coder.py:1464][aider-loop-ctxerr]); a `FinishReasonLength` cutoff resumes generation via assistant-prefill instead of stopping ([base_coder.py:1492][aider-loop-finish]). | The turn cap is `max_steps` ([agents.py:328][smol-loop-maxsteps2]), but the real exit is the model's own `final_answer` tool call ([agents.py:582][smol-loop-finalflag]); a failed validator doesn't stop the run, it's logged and the loop continues ([agents.py:597][smol-loop-checkscontinue]); hitting max_steps forces one more call for a soft-landing answer rather than a bare failure ([agents.py:625][smol-loop-softland]). | `run_task`, `agent.py:86`. Six endings actually reachable: 1. prose with no tool call is `completed`, or `non_attempt` if no tool was ever called (`:92`–`:101`); 2. `token_limit` (`:103`); 3. `no_progress` after N identical calls (`:146`); 4. `turn_limit` as the default fall-through (`:76`); 5. `harness_error` (`:160`). |
| **2. Error recovery** — what the model actually sees when a tool raises; does the second failure differ? | Two tiers, treated differently: transport errors are hand-classified with `retry: bool` and exponential backoff ([exceptions.py:13][aider-err-exceptions]); edit-application errors are engineered — the model is fuzzy-matched near-miss lines and told which blocks already applied, so the retry prompt differs from the first attempt ([editblock_coder.py:98][aider-err-editblock]). | Every failure is wrapped with tool name, arguments, and an instruction to retry or try another tool ([agents.py:1497][smol-err-wrapped]) — but **the second failure reads the same as the first**: the same static "try a completely different approach" suffix is appended every time, with no counter that escalates or reword it ([memory.py:138][smol-err-memory]). | `_dispatch` (`agent.py:215`) converts every exception to a string the model reads as a tool result (`:132`). **The second failure is worded identically to the first** — nothing escalates, nothing is rephrased. Only a hidden counter changes (`:139`), which stops the run rather than helping the model. |
| **3. Tool definition** — how a tool is declared and how its schema reaches the model | Mostly not a tool schema at all: the primary contract is the [edit format](../glossary.md#edit-format) itself, parsed out of a normal chat completion. A secondary JSON-schema function-calling family exists but is legacy ([editblock_func_coder.py:9][aider-tooldef-func]). | Generated from type hints plus a parsed Google-style docstring ([_function_type_hints_utils.py:97][smol-tooldef-schema]); a missing per-parameter description is a hard error, not a silently-thin schema ([_function_type_hints_utils.py:207][smol-tooldef-required]). | Hand-written JSON Schema: six literal `parameters={…}` blocks, `tools.py:101`–`157`, passed through `Tool.spec()` (`tools.py:34`). Nothing checks the schema against the function it describes. |
| **4. Tool results** — what enters the message list; what happens at 50KB | There's no single "tool result" channel — `repomap.py` sidesteps the 50KB question entirely by never including a full file, instead PageRank-ranking repo tags against a token budget ([repomap.py:629][aider-results-repomap]). | Hard character truncation, not summarization: `truncate_content()` keeps the first and last half of `MAX_LENGTH_TRUNCATE_CONTENT=20000` chars with an explicit truncation marker spliced in ([utils.py:257][smol-results-truncate]). | The whole result string, appended as a `tool_result` message (`agent.py:132`). No cap, so 50KB enters the context verbatim and stays for the rest of the run. Latency is logged as a literal `0.0` at both call sites (`:124`, `:131`). |
| **5. Context** — what gets dropped as history grows, and the exact line where | Actively managed, two-tier: messages split into done/current turns, checked against a token budget ([history.py:14][aider-context-toobig]), and when too big the head is LLM-summarized in a background thread while the tail stays verbatim ([history.py:27][aider-context-algo]) — nothing is silently dropped. | Nothing is dropped, but not by design in the aider sense — there is no in-run policy at all. Every step is replayed on every call, unconditionally, for the whole run ([agents.py:758][smol-context-write]); memory only resets between separate `.run()` calls, never within one ([agents.py:479][smol-context-reset]). | Nothing is dropped. The list starts at `agent.py:63` and only ever grows; the module docstring names this as the choice, not an oversight (`agent.py:5`). |
| **6. What surprised me** — expected and absent, or the reverse | See admonition below. | See admonition below. | The backend's `stop_reason` is captured (`client.py:62`) and written to the trajectory (`logger.py:83`), and `truncated` is a declared outcome (`logger.py:31`) — but no code branches on either. A final answer cut off at `max_tokens=1024` (`agent.py:87`) is scored `completed`. The slot exists; the detection does not. |

## Row detail

### 1. The loop

**aider.** Lives in `aider/coders/base_coder.py`. `run()` ([base_coder.py:876][aider-loop-run]) is the outer REPL loop, one iteration per user turn; `run_one()` ([base_coder.py:924][aider-loop-run1]) is the inner loop that matters — it loops `while message:` as long as `self.reflected_message` is set ([base_coder.py:932-944][aider-loop-reflect]). Stop conditions, beyond the turn cap, are genuinely plural:

- **`max_reflections = 3`** ([base_coder.py:939][aider-loop-maxrefl]) — the actual "agent loop" bound; a [reflection](../glossary.md#reflection) is aider re-sending itself a synthetic follow-up message (lint errors, test errors, malformed-edit-format errors, "you mentioned a file not in the chat").
- **`ContextWindowExceededError`** → `exhausted=True`, hard stop, no retry ([base_coder.py:1464-1466][aider-loop-ctxerr], [base_coder.py:1536-1547][aider-loop-ctxerr2]).
- **`FinishReasonLength`** (output-token cap hit) → stop, unless the model supports assistant-message prefill, in which case it *continues generating from where it left off* ([base_coder.py:1492-1505][aider-loop-finish]) — a stop condition that sometimes isn't one.
- **`KeyboardInterrupt`** → clean stop with a synthetic "I see you interrupted" message spliced into history ([base_coder.py:1489-1491][aider-loop-interrupt], [base_coder.py:1575-1583][aider-loop-interrupt2]).
- **`reply_completed()`** ([base_coder.py:1625][aider-loop-replycompleted]) — a no-op hook in the base class, overridden by subclasses (e.g. architect mode) to add a format-specific stop condition.

So: one real "agent" stop condition (reflections) plus at least four transport/output stop conditions, several of which reflect back into the loop as a new message rather than actually stopping it.

**smolagents.** `MultiStepAgent._run_stream()` in `agents.py` ([agents.py:540-611][smol-loop-main]): `while not returned_final_answer and self.step_number <= max_steps`. Stop conditions:

- `max_steps` (default 20, [agents.py:300][smol-loop-maxsteps], [agents.py:328][smol-loop-maxsteps2]) — the turn cap.
- The model calls the `final_answer` tool — every agent gets one injected automatically ([agents.py:402][smol-loop-finaltool]); `ActionOutput.is_final_answer` flips `returned_final_answer=True` ([agents.py:582-592][smol-loop-finalflag]).
- `final_answer_checks` — user-supplied validators run against the final answer ([agents.py:589-590][smol-loop-checks], [agents.py:613-618][smol-loop-checks2]); a failed check is wrapped as an `AgentError` and does **not** end the run — it's logged onto `action_step.error` and the loop continues ([agents.py:597-599][smol-loop-checkscontinue]), so validation failure is really a redirection, not a stop.
- **`AgentGenerationError`** — the one error type that is fatal and re-raised ([agents.py:594-596][smol-loop-generror], comment: "not caused by a Model error but an implementation error"); every other `AgentError` subtype is swallowed.
- **max_steps reached without a final answer** → not a bare failure: `_handle_max_steps_reached()` ([agents.py:625-637][smol-loop-softland]) makes one more forced call via `provide_final_answer()` to make the model produce *something*, then wraps it in an `AgentMaxStepsError` — a deliberate soft-landing stop condition.

### 2. Error recovery

**aider.** Two distinct tiers, and they are **not** treated the same way. Transport errors (rate limits, 5xx, timeouts) go through `LiteLLMExceptions` — a hand-classified table of ~20 litellm exception types, each tagged `retry: bool` and given a human-readable `description` ([exceptions.py:13-57][aider-err-exceptions]). Retryable ones get exponential backoff (`retry_delay *= 2`, capped at `RETRY_TIMEOUT = 60s`, [base_coder.py:1449][aider-err-retry], [base_coder.py:1470-1471][aider-err-retry2], [models.py:26][aider-err-models]). Edit-application errors are handled completely differently and are engineered, not `str(e)`: `find_original_update_blocks` raises a `ValueError` with a constructed message that (a) fuzzy-matches near-miss lines via `find_similar_lines` and asks "Did you mean to match some of these actual lines...?" ([editblock_coder.py:98-106][aider-err-editblock]), (b) tells the model which blocks *did* apply and instructs it "Don't re-send them" ([editblock_coder.py:117-123][aider-err-editblock2]) — i.e. the second attempt's prompt is different from the first, not just retried verbatim. Generic exceptions during `apply_updates()` ([base_coder.py:2321-2328][aider-err-generic]) fall back to raw `str(err)`, printed locally but not sent to the model.

**smolagents.** Also engineered, and structurally similar in spirit despite different code. `ToolCallingAgent.execute_tool_call()` ([agents.py:1453-1502][smol-err-execute]) never passes a bare exception back: unknown tool → explicit list of valid tool names ([agents.py:1466-1468][smol-err-unknowntool]); bad arguments → `AgentToolCallError`; execution exceptions get wrapped with tool name, arguments, exception type, and an explicit instruction — *"Please try again or use another tool"* ([agents.py:1493-1501][smol-err-wrapped]). Whether anything changes on the second failure is answered in `memory.py:138-144` ([memory.py:138][smol-err-memory]): every error, generically, gets the *same* fixed suffix appended — *"Now let's retry: take care not to repeat previous errors..."* There's no counter that escalates this message or changes its wording on attempt 2 vs attempt 5; the nudge is static and it's on the model to notice the repetition itself.

### 3. Tool definition

**aider.** Mostly not JSON-schema tool calls at all — the primary mechanism is a text convention: the model writes a fenced code block in a specific [edit format](../glossary.md#edit-format) (SEARCH/REPLACE, whole-file, unified diff) and aider parses it out of a normal chat completion. A JSON-schema function-calling path exists but is a secondary/legacy family of coders with hand-written schemas ([editblock_func_coder.py:9-52][aider-tooldef-func]). So aider's answer to "how does a tool schema reach the model" is really "it doesn't need to — the edit format itself is the contract."

**smolagents.** Generated from type hints plus a parsed docstring, not hand-written JSON schema and not aider's approach either: `get_json_schema()` ([_function_type_hints_utils.py:97][smol-tooldef-schema]) requires a Google-style docstring, regex-parses out the `Args:` block ([_function_type_hints_utils.py:235-238][smol-tooldef-regex]) to get per-parameter descriptions, and raises an error if any parameter lacks one ([_function_type_hints_utils.py:207][smol-tooldef-required], [_function_type_hints_utils.py:219][smol-tooldef-required2]) — the schema is only as good as the docstring, and an incomplete docstring is a hard error rather than a silently-thin schema.

### 4. Tool results

**aider.** There isn't a single "tool result" channel the way an agent framework has one — the closest analogues are file content injected into context and lint/test output fed back as a reflection message. Large file content isn't truncated on the way in; instead `repomap.py` avoids the problem entirely by never including the full file — it PageRank-ranks tags across the whole repo and binary-searches the number of tags included against a token budget (`get_ranked_tags_map_uncached`, [repomap.py:629-710][aider-results-repomap], esp. the search loop at [repomap.py:676-698][aider-results-repomap2]) so a 50KB file simply never enters the prompt as raw content unless it's explicitly added to the chat.

**smolagents.** Directly answers "what happens when a tool returns 50KB": hard character truncation, not summarization. `truncate_content()` ([utils.py:257-265][smol-results-truncate]), default cap `MAX_LENGTH_TRUNCATE_CONTENT = 20000` ([utils.py:254][smol-results-maxlen]) — keeps the first and last `max_length // 2` characters and splices an explicit `"...This content has been truncated..."` marker between them. Applied at [agents.py:1752-1753][smol-results-agentsapply] for code-agent execution output and inside `local_python_executor.py` ([local_python_executor.py:1644-1657][smol-results-executor]) for captured `print()` output.

### 5. Context

**aider.** Two-tier and actively managed. Messages split into `done_messages` (past turns) and `cur_messages` (this turn), checked against a token budget by `ChatSummary.too_big()` ([history.py:14-17][aider-context-toobig]). When too big, `summarize_start()` ([base_coder.py:1002][aider-context-summarizestart]) spins a background thread to summarize, not a blocking call — the next turn can proceed while it runs. The compaction algorithm ([history.py:27-90][aider-context-algo]) is real recursive design: split head/tail so the tail (most recent, `min_split=4` minimum) stays verbatim, LLM-summarize just the head down to `model_max_input_tokens - 512`, and recurse if the result is still too big. The exact discard line: nothing is silently dropped — everything either stays verbatim (tail) or gets compressed via an actual LLM call (head), never truncated blind.

**smolagents.** This is the standout finding relative to aider: there is no in-run context management at all. `write_memory_to_messages()` ([agents.py:758-769][smol-context-write]) replays *every* step in `self.memory.steps` on *every* call, unconditionally, for the whole run. The only place `summary_mode=True` is used is a special-case fallback prompt ([agents.py:886][smol-context-summary]) for `provide_final_answer` when max steps is hit — not during normal operation. Memory only resets between separate `.run()` calls ([agents.py:479][smol-context-reset]), never within one. Whatever the model's context window is, that's the hard ceiling; there's no sliding-window or summarization axis to ablate here at all in the base harness — it would have to be built.

### 6. What surprised me

!!! note "aider — context management that isn't truncation or summarization"
    `repomap.py` answers "how do you manage context" by not putting the file in
    context at all. It puts a relevance-ranked map of the repo in instead of any
    variant of truncate-or-summarize — it solves *relevance* in addition to
    *budget*, which the other two harnesses don't attempt.

!!! note "smolagents — the total absence of a context policy"
    I expected smolagents, being the newer, more "agentic-framework"-coded of
    the two, to have *some* context policy given how central "context
    management" is in the current framing of agents. It has none: no
    sliding-window, no summarization, nothing between full replay and hitting
    the model's raw context window. That's zero context-budgeting knob to turn
    for the local model.

## Code as action vs JSON tool calls

Why smolagents has the model write code instead of emitting a tool call —
answered from the source, not from the marketing.

- **What it buys:** the benefit shows up in the prompt templates.
  `code_agent.yaml`'s system prompt ([code_agent.yaml:1-11][smol-q7-codeprompt])
  lets the model chain multiple tool calls, intermediate variables, and control
  flow (loops, conditionals) in one turn, using `print()` to surface only what
  it wants into the next `Observation:`, versus
  `toolcalling_agent.yaml` ([toolcalling_agent.yaml:1-10][smol-q7-toolprompt])
  where each turn is exactly one `{"name": ..., "arguments": ...}` action and a
  result. That's the buy: fewer round-trips for multi-step data manipulation,
  because composition happens in Python instead of in N sequential tool calls.
- **What it costs:** the cost is concentrated entirely in
  `local_python_executor.py` ([local_python_executor.py][smol-q7-executor]),
  at 1,768 lines larger than `agents.py` itself. Running arbitrary
  model-generated Python safely requires a hand-rolled AST interpreter
  (`evaluate_ast`, not `exec()`/`eval()`), an import allowlist walked as a tree
  ([local_python_executor.py:360-386][smol-q7-importtree]), and an explicit
  `DANGEROUS_MODULES`/`DANGEROUS_FUNCTIONS` blocklist
  ([local_python_executor.py:130-149][smol-q7-dangerous]) including things
  like `builtins.__import__`. JSON tool calls need none of this — the dispatch
  table is just a fixed set of allowed functions; there is no
  adjacent-arbitrary-code-execution surface to fence off.
- **What it demands of the model that JSON does not:** reliable, syntactically
  valid Python generation under a constrained-builtins interpreter, which is a
  materially different capability than emitting one well-formed JSON object
  per turn — plausibly a much bigger ask for a 7–8B local model, which is
  exactly what H2 is testing. The 313-vs-242-line gap between the two prompt
  files (more few-shot examples needed to teach the code-writing pattern) is a
  small but concrete signal in the same direction.
- **Verdict for anatomy:** default to JSON tool calls — it matches what's
  already built, needs no sandboxing beyond what `anatomy` already has, and
  keeps the failure surface to "malformed JSON" rather than "arbitrary code
  escaped the interpreter." Code-as-action stays the ablation arm: exactly the
  axis H2 is designed to isolate.

## What this means for anatomy

Pointer to the decisions recorded in the project spec — not a copy of them.

Two rows above are already open work rather than settled design: row 2 (every
failure reads the same to the model) and row 6 (a truncated answer is scored as
a success). The teardown's job is to say what aider and smolagents put in those
cells, so the fix copies something that works instead of being invented here.

[aider-loop-run]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L876
[aider-loop-run1]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L924
[aider-loop-reflect]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L932-L944
[aider-loop-maxrefl]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L939
[aider-loop-ctxerr]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1464-L1466
[aider-loop-ctxerr2]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1536-L1547
[aider-loop-finish]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1492-L1505
[aider-loop-interrupt]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1489-L1491
[aider-loop-interrupt2]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1575-L1583
[aider-loop-replycompleted]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1625
[aider-err-exceptions]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/exceptions.py#L13-L57
[aider-err-retry]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1449
[aider-err-retry2]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1470-L1471
[aider-err-models]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/models.py#L26
[aider-err-editblock]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/editblock_coder.py#L98-L106
[aider-err-editblock2]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/editblock_coder.py#L117-L123
[aider-err-generic]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L2321-L2328
[aider-tooldef-func]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/editblock_func_coder.py#L9-L52
[aider-results-repomap]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/repomap.py#L629-L710
[aider-results-repomap2]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/repomap.py#L676-L698
[aider-context-toobig]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/history.py#L14-L17
[aider-context-summarizestart]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/coders/base_coder.py#L1002
[aider-context-algo]: https://github.com/Aider-AI/aider/blob/5dc9490/aider/history.py#L27-L90
[smol-loop-main]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L540-L611
[smol-loop-maxsteps]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L300
[smol-loop-maxsteps2]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L328
[smol-loop-finaltool]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L402
[smol-loop-finalflag]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L582-L592
[smol-loop-checks]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L589-L590
[smol-loop-checks2]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L613-L618
[smol-loop-checkscontinue]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L597-L599
[smol-loop-generror]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L594-L596
[smol-loop-softland]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L625-L637
[smol-err-execute]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L1453-L1502
[smol-err-unknowntool]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L1466-L1468
[smol-err-wrapped]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L1493-L1501
[smol-err-memory]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/memory.py#L138-L144
[smol-tooldef-schema]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/_function_type_hints_utils.py#L97
[smol-tooldef-regex]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/_function_type_hints_utils.py#L235-L238
[smol-tooldef-required]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/_function_type_hints_utils.py#L207
[smol-tooldef-required2]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/_function_type_hints_utils.py#L219
[smol-results-truncate]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/utils.py#L257-L265
[smol-results-maxlen]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/utils.py#L254
[smol-results-agentsapply]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L1752-L1753
[smol-results-executor]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/local_python_executor.py#L1644-L1657
[smol-context-write]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L758-L769
[smol-context-summary]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L886
[smol-context-reset]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/agents.py#L479
[smol-q7-codeprompt]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/prompts/code_agent.yaml#L1-L11
[smol-q7-toolprompt]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/prompts/toolcalling_agent.yaml#L1-L10
[smol-q7-executor]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/local_python_executor.py
[smol-q7-importtree]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/local_python_executor.py#L360-L386
[smol-q7-dangerous]: https://github.com/huggingface/smolagents/blob/30bb116/src/smolagents/local_python_executor.py#L130-L149
