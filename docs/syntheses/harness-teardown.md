# Harness teardown — aider vs smolagents

Source read: `Aider-AI/aider` @ `main`, `huggingface/smolagents` @ `main`. 
File/line refs below are against those checkouts as of 2026-08-26.

---

## aider

### 1. The loop

Lives in `aider/coders/base_coder.py`. `run()` (L876) is the outer REPL loop (one iteration per user turn); `run_one()` (L924) is the inner loop that matters — it runs `send_message()` and loops `while message:` as long as `self.reflected_message` is set (L932–944). Stop conditions, beyond a turn cap, are genuinely plural:
- **max_reflections = 3** (L101, checked L939) — the actual "agent loop"
  bound; a "reflection" is aider re-sending itself a synthetic follow-up
  message (lint errors, test errors, malformed-edit-format errors, "you
  mentioned a file not in the chat").
- **`ContextWindowExceededError`** → `exhausted=True`, hard stop, no retry (L1464–1466, L1536–1547).
- **`FinishReasonLength`** (output-token cap hit) → stop unless the model
  supports assistant-message prefill, in which case it *continues generating
  from where it left off* (L1492–1505) — a stop condition that sometimes
  isn't one.
- **KeyboardInterrupt** → clean stop with a synthetic "I see you interrupted"
  message spliced into history (L1489–1491, L1575–1583).
- **`reply_completed()`** (L1625) — a no-op hook in the base class, overridden
  by subclasses (e.g. architect mode) to add a stop condition specific to
  that edit format.
So: 1 real "agent" stop condition (reflections) + at least 4 transport/output
stop conditions, several of which reflect back into the loop as a new message
rather than actually stopping it.

### 2. Error recovery

Two distinct tiers, and they are **not** treated the same way. Transport
errors (rate limits, 5xx, timeouts) go through `LiteLLMExceptions`
(`aider/exceptions.py`) — a hand-classified table of ~20 litellm exception
types, each tagged `retry: bool` and given a human-readable `description`
(L13–57). Retryable ones get exponential backoff (`retry_delay *= 2`, capped
at `RETRY_TIMEOUT = 60s`, L1449, L1470–1471, `models.py` L26). Edit-application errors are handled
completely differently and are engineered, not `str(e)`:
`editblock_coder.py`'s `find_original_update_blocks` raises `ValueError` with
a constructed message that (a) fuzzy-matches near-miss lines via
`find_similar_lines` and asks "Did you mean to match some of these actual
lines...?" (L98–106), (b) tells the model which SEARCH/REPLACE blocks *did*
apply and instructs it "Don't re-send them" (L117–123) — i.e. the second
attempt's prompt is different from the first, not just retried verbatim.
Generic exceptions during `apply_updates()` (`base_coder.py` L2321–2328) fall
back to raw `str(err)` with a traceback printed locally but not sent to the
model.

### 3. Tool definition

Mostly not JSON-schema tool calls at all — the primary mechanism is a
text convention: the model writes a fenced code block in a specific format
(SEARCH/REPLACE, whole-file, unified diff) and aider parses it out of a
normal chat completion. There is a JSON-schema function-calling path but it's
a secondary/legacy family of coders (`editblock_func_coder.py`,
`wholefile_func_coder.py`) with hand-written schemas — see
`editblock_func_coder.py` L9–52 (`functions = [dict(name="replace_lines",
parameters=dict(...))]`). So aider's answer to "how does a tool schema reach
the model" is really "it doesn't need to — the edit format itself is the
contract".

### 4. Tool results

There isn't a single "tool result" channel the way an agent framework has
one — the closest analogues are (a) file content injected into context and
(b) lint/test output fed back as a reflection message. Large file content
isn't truncated on the way in; instead `repomap.py` avoids the problem
entirely by never including the full file — it PageRank-ranks tags across
the whole repo and binary-searches the number of tags included against a
token budget (`get_ranked_tags_map_uncached`, L629–710, esp. the search loop
at L676–698) so a 50KB file simply never enters the prompt as raw content
unless it's explicitly added to the chat.

### 5. Context

Two-tier and actively managed. Messages
split into `done_messages` (past turns) and `cur_messages` (this turn),
checked against a token budget by `ChatSummary.too_big()`
(`history.py` L14–17). When too big, `summarize_start()` (`base_coder.py`
L1002) spins a background thread to summarize, not a blocking call — the
next turn can proceed while it runs. The compaction algorithm
(`history.py` L27–90) is real recursive design: split head/tail so the tail
(most recent, `min_split=4` minimum) stays verbatim, LLM-summarize just the
head down to `model_max_input_tokens - 512`, and recurse (`depth+1`) if the
result is still too big. The exact discard line: nothing is silently
dropped — everything either stays verbatim (tail) or gets compressed via an
actual LLM call (head), never truncated blind.

### 6. What surprised me

The fact that `repomap.py` answers the question of managing context as not putting the file in the context at all. It puts a relevance-ranked map of the files in instead rather than any variant of truncate or summarize. It solves relevance in addition to solving budget.

---

## smolagents

### 1. The loop

`MultiStepAgent._run_stream()` in `agents.py` (L540–611):
`while not returned_final_answer and self.step_number <= max_steps`. Stop
conditions:
- `max_steps` (default 20, L300, L328) — the turn cap.
- Model calls the `final_answer` tool — every agent gets one injected
  automatically (`self.tools.setdefault("final_answer", ...)`, L402);
  `ActionOutput.is_final_answer` flips `returned_final_answer=True` (L582–592).
- `final_answer_checks` — user-supplied validator functions run against
  the final answer (L589–590, `_validate_final_answer` L613–618); a failed
  check is wrapped as an `AgentError` and does not end the run — it's
  logged onto `action_step.error` and the loop continues to the next step
  (L597–599), so validation failure is really a redirection, not a stop.
- **`AgentGenerationError`** — the one error type that is  fatal and
  re-raised (L594–596, comment: "not caused by a Model error but an
  implementation error"); every other `AgentError` subtype is swallowed.
- **max_steps reached without a final answer** → not a bare failure: 
  `_handle_max_steps_reached()` (L625–637) makes one more forced call via
  `provide_final_answer()` to make the model produce *something*, then wraps
  it in an `AgentMaxStepsError` — a deliberate soft-landing stop condition.

### 2. Error recovery

Also engineered, and structurally similar in spirit to aider despite
different code. `ToolCallingAgent.execute_tool_call()` (L1453–1502) never
passes a bare exception back: unknown tool → explicit list of valid tool
names (L1466–1468); bad arguments → `AgentToolCallError` from
`validate_tool_arguments`; execution exceptions get wrapped with tool name,
arguments, exception type, and an explicit instruction — *"Please try again
or use another tool"* (L1497–1501), or for managed agents, *"Please try
again or request to another team member"* (L1493–1496). The answer to does anything change on the second failure is in `memory.py` L138–144: every
error, generically, gets the *same* fixed suffix appended — *"Now let's
retry: take care not to repeat previous errors! If you have retried several
times, try a completely different approach."* There's no counter that
escalates this message or changes its wording on attempt 2 vs attempt 5; the
nudge is static and it's on the model to notice the repetition itself.

### 3. Tool definition

Generated from type hints + parsed docstring, not hand-written JSON
schema and not aider's approach either:
`_function_type_hints_utils.py` `get_json_schema()` (L97+) requires a
Google-style docstring, regex-parses out the `Args:` block
(`args_re`/`description_re`, L235–238) to get per-parameter descriptions, and raises error if any parameter lacks one (L207, L219) — the schema is only as
good as the docstring, and an incomplete docstring is a hard error rather
than a silently-thin schema.

### 4. Tool results

Directly answers "what happens when a tool returns 50KB": hard character
truncation, not summarization. `truncate_content()` (`utils.py` L257–265),
default cap `MAX_LENGTH_TRUNCATE_CONTENT = 20000` (L254) — keeps the first
and last `max_length // 2` characters and splices an explicit
`"...This content has been truncated..."` marker between them. Applied at
`agents.py` L1752–1753 for code-agent execution output and inside
`local_python_executor.py` (L1644–1657) for captured `print()` output.

### 5. Context

This is the standout finding relative to aider: there is no in-run context
management at all. `write_memory_to_messages()` (`agents.py` L758–769)
replays *every* step in `self.memory.steps` on *every* call, unconditionally,
for the whole run. The only place `summary_mode=True` is used is a
special-case fallback prompt (L886) for `provide_final_answer` when max
steps is hit — not during normal operation. Memory only resets between
separate `.run()` calls (`memory.reset()`, L479), never within one. Whatever
the model's context window is, that's the hard ceiling; there's no
sliding-window or summarization axis to ablate here at all in the base
harness — it would have to be built.

### 6. What surprised me

I expected smolagents, being the newer/more "agentic-framework"-coded of the
two, to have *some* context policy given how central "context management" is
in the framing of agents right now, but there is the total absence of
one. Smolagents as is gives us no context-budgeting knob to turn for the local model.

---

## 7. Why does smolagents have the model write code instead of a tool call?

From the source: the *benefit* shows up in the prompt
templates — `code_agent.yaml`'s system prompt (L1–11) lets the model chain
multiple tool calls, intermediate variables, and control flow (loops,
conditionals) in one turn, using `print()` to surface only what it wants
into the next `Observation:`, versus `toolcalling_agent.yaml` (L1–10) where
each turn is exactly one `{"name": ..., "arguments": ...}` action and a
result. That's the buy: fewer round-trips for multi-step data manipulation,
because composition happens in Python instead of in N sequential tool calls.

The *cost* is concentrated entirely in `local_python_executor.py`
(1,768 lines — larger than `agents.py` itself): running arbitrary
model-generated Python safely requires a hand-rolled AST interpreter
(`evaluate_ast`, not `exec()`/`eval()`), an import allowlist walked as a tree
(`build_import_tree`/`check_import_authorized`, L360–386), and an explicit
`DANGEROUS_MODULES`/`DANGEROUS_FUNCTIONS` blocklist (L130–149) including
things like `builtins.__import__`. JSON tool calls need none of this — the
dispatch table is just a fixed set of allowed functions; there is no
adjacent-arbitrary-code-execution surface to fence off. What it demands of
the model: reliable, syntactically valid Python generation under a
constrained-builtins interpreter, which is a materially different capability
than emitting one well-formed JSON object per turn — plausibly a much bigger
ask for a 7–8B local model, which is exactly what H2 is testing. The
313-vs-242-line gap between the two prompt files (more few-shot examples
needed to teach the code-writing pattern) is a small but concrete signal in
the same direction.

