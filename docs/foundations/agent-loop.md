---
tags: [foundations]
status: stub
---
# The agent loop

An agent doesn't answer in one shot — it runs a control loop:

```mermaid
flowchart LR
    O[Observe state] --> P[Plan / reason]
    P --> A[Act: tool call or message]
    A --> R[Observe result]
    R --> O
    P -->|goal met| D[Done]
```

Terms used here are defined in the [glossary](../glossary.md): [agent](../glossary.md#agent), [planning](../glossary.md#planning), [tool use](../glossary.md#tool-use--tool-learning), [memory](../glossary.md#memory).

!!! note "Status: stub"
    Flesh out from the [LLM-agent survey note](../papers/2308.11432-llm-agent-survey.md): the profile / memory / planning / action decomposition, and ReAct as the canonical loop.
