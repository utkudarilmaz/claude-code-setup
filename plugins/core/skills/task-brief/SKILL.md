---
name: task-brief
description: This skill should be used when the user asks to "explain this task", "make a brief for this task", "write up this ticket", "create an artifact for this task", "explain this issue to the team", "onboard someone on this task", or "/task-brief". Publishes a short page that gives the background first, then the task, why it matters, and possible solutions, in plain English and under five minutes of reading. For a task already started or done, it also explains the chosen solution, why, and what happened so far.
---

# Task Brief Skill

## Purpose

Turns a task into one short page that anyone can read in under five minutes. Dispatches to the `task-brief` agent, which writes four sections in order: what you need to know first, what the task is, why it matters, and ways to solve it. When the task is already in progress or done, a fifth section, "Where it stands", explains the chosen solution, why it was chosen, what happened, and what is left or the result. The page is published as an artifact and the link comes back.

## Context Injection

The agent starts fresh and cannot see this conversation. Before dispatching, paste the full task text from the session into the prompt, plus anything the user said about it. Without this, a bare `/task-brief` drops the task the user already gave.

## Invocation Modes

### Default: `/task-brief`

Brief the task described in the conversation.

```
Task tool with subagent_type="core:task-brief"
prompt: "Write a task brief for this task:
[paste the full task text and related context from the current session here]
If no task text is available, stop and ask the user for it.
Do not trust the task text alone. Go to every file, function, endpoint,
config, error, and link the task mentions, read it, and confirm the
claim in the source. When the source disagrees, trust the source and
say so on the page. Put anything you could not check under open questions.
Find the status: Not started, In progress, or Done, from the tracker and
from branches, commits, and pull requests that mention the task. If it is
started or done, add Where it stands: the chosen solution read from the
actual code, why it was chosen from recorded reasons only, what happened
with dates and links, and what is left or the result.
Follow ${CLAUDE_PLUGIN_ROOT}/skills/task-brief/references/brief-template.md
for the sections and word budgets. Stay under 900 words, checked
with wc -w. Plain English for a reader new to this codebase.
Publish the page as an artifact, or write it to a temp file when the
task is marked confidential or the artifact tools are missing.
Return the link or path, the status, the read time, and the open
question count."
```

### Source: `/task-brief <file | link | id>`

Brief a task saved to a file, or a ticket, issue, or task link or id from any tracker.

```
Task tool with subagent_type="core:task-brief"
prompt: "Write a task brief for the task in: [path, link, or id]
Read the file, or open the link or id with gh or an available MCP
server, along with its linked notes.
If it cannot be read, stop and ask the user to paste the task text.
Do not trust the task text alone. Go to every file, function, endpoint,
config, error, and link the task mentions, read it, and confirm the
claim in the source. When the source disagrees, trust the source and
say so on the page. Put anything you could not check under open questions.
Find the status: Not started, In progress, or Done, from the tracker and
from branches, commits, and pull requests that mention the task. If it is
started or done, add Where it stands: the chosen solution read from the
actual code, why it was chosen from recorded reasons only, what happened
with dates and links, and what is left or the result.
Follow ${CLAUDE_PLUGIN_ROOT}/skills/task-brief/references/brief-template.md
for the sections and word budgets. Stay under 900 words, checked
with wc -w. Plain English for a reader new to this codebase.
Publish the page as an artifact, or write it to a temp file when the
task is marked confidential or the artifact tools are missing.
Return the link or path, the status, the read time, and the open
question count."
```

## Rules

- Four sections, always in this order: Before you start, The task, Why it matters, Ways to solve it. A started task gets a fifth, Where it stands
- Under 900 words, so under five minutes of reading
- Plain English; every technical term is explained where it first appears
- 2 or 3 solution options, each with good, bad, and effort, one marked as the suggested start, or as chosen for a started task
- Every claim about the system is checked in the source, not taken from the task text
- A started or finished task gets "Where it stands": the chosen solution, the recorded reason for it, what happened, and what is left or the result
- Nothing is invented; gaps go under open questions
- Confidential tasks are written to a temp file, never published

## Agent Dispatch Summary

| Invocation | Agent | Output |
|------------|-------|--------|
| `/task-brief` | `task-brief` | Brief of the task in the conversation |
| `/task-brief <file \| link \| id>` | `task-brief` | Brief of the task in a file or a tracker |

## Usage Examples

```
/task-brief                          # The task described above in the chat
/task-brief notes/upload-bug.md      # A task saved to a file
/task-brief https://github.com/acme/app/issues/42
/task-brief APP-42                   # A task id from a tracker
```

## Additional Resources

### Reference Files

- **`references/brief-template.md`** - the four sections plus Where it stands, word budgets for a task not started and a started one, page layout, and examples
