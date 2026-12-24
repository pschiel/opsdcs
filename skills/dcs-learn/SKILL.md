---
name: dcs-learn
description: |
  Use for every edit to dcs skills, stubs or their examples, and to save verified DCS results. Defines what belongs in the skills and where, how to work new results into their structure, and the approval and review steps for small edits and larger rewrites.
---

## Model

These skills give agents reliable DCS knowledge quickly and with few tokens. Each part has its own job:

| Part | Job |
| --- | --- |
| `dcs` | Always loaded first. Shows what the repository offers, which skills a task needs and how to search. Topic knowledge belongs in the other skills. |
| Topic skill | Explains in plain sentences how the whole topic works, then follows the build order. Holds the rules most of its tasks need. |
| Stub | Source of truth for names, signatures, fields, values and their effects. |
| Reference | A large topic that only some tasks need. The skill keeps a short summary and says when to read it. |
| Example, mod, script | Working code, with its own values and choices explained beside it or in its `README.md`. The skill links to it where a step needs it. |

Each fact has one owner; other places link to it.

**Work results into the structure; do not just append them. Afterwards, the skill must read as if the result had always been known.** Read the whole owning skill and the related stub parts first, then start from what a reader needs, not from the list of findings:

- If the result changes how the topic works, rewrite the model and every section it affects.
- If it corrects or repeats existing text, replace or merge that text.
- If it only defines a field or explains an example, change only the stub or example.
- If it fits nowhere, propose a better structure. Do not add a section for leftovers, such as "Notes" or "Findings".
- If it does not help with a real task, change nothing.

## What to write

Skills fill gaps that public documentation and training data leave. Keep a statement if a modder who was not in the session can use it as written, and if removing it would lose a name, value, constraint, step, or a connection needed to understand the topic.

- Write behavior as a rule with its condition: `timer.scheduleFunction(fn, args, time)` calls `fn(args)` at absolute model time `time`.
- Use plain sentences for how things work together, and a stub, table or definition for exact data.
- State a fact positively in the section or field that does it, not as "X does not do Y" somewhere else. Name DCS-specific traps where they occur.
- A result that worked is the rule: state it as fact, without hedging or evidence. If it later proves wrong, correct it. Do not turn an untested guess into a fact. If a stub field needs an entry but its effect is not known, mark it `unknown` or `untested`.
- Publish only independently written, modder-useful behavior that is supported by practical use, tests, user confirmation or a publishable source. Leave out unnecessary implementation details.
- When shortening, keep every verified name, value, condition, scope, exception and source pointer.

Leave out:

- Session and test history: `we`, `I found`, `probe showed`, `Mod X showed 3.4 for param Y`. State the rule and link the example.
- Values and details of one mod or module: they belong beside its code.
- `can`, `may`, `might` or `usually` without when and how.
- Generic agent behavior: guard, check, verify, checklists.
- Logs, dumps, timestamps, transcripts and session files, anywhere in the repository.
- Open questions: put them in the reply, and add them to a todo list only if the user wants that. Do not start new research from them. Report only gaps with a concrete modding or scripting use.

## Where

- **Description:** the first 80 characters or so say when to use the skill and what it provides, in concrete task words, file names, APIs and environments. The rest adds scope and resources. Only `dcs` says to load it first. Which skills belong together is in the `dcs` routing table and the skills' routing text, not in descriptions.
- **`dcs`:** routes, search, shared tools, locations and reload rules. API facts belong in the stubs.
- **Topic skill:** use, integration and edge cases. Signatures and field schemas belong in its stubs. Short choosers and core rules stay in the skill.
- **Reference:** only if it saves real reading, from about 2 KB.
- **Stub:** `skills/<owner>/references/stubs/*.lua`, with LuaCATS (LuaLS) annotations. No workflow prose.
  - `---@meta` is the first line. Write `---@tag` without a space; descriptions are plain text after the type, or `# text` on `@return`. A global table gets `---@class X` directly above `X = {}`.
  - Use one `@param`, `@return` or `@field` per item. Put modes and exceptions there when they change the call.
  - `skills/<runtime-owner>/references/stubs/<environment>.lua` lists the globals and APIs of one Lua environment. `skills/<domain-owner>/references/stubs/<schema>.lua` holds reusable table shapes of that domain, even when they are passed through another environment's API. Environment stubs reference schema types instead of copying their fields (`add_aircraft(data: AircraftData)`, `make_flyable(..., fm: FM, ...)`). A large domain catalog can get its own stub (`dcs-sse/references/stubs/ai-tasking.lua`).
  - Package stub headers (`dcs-lua/references/stubs/packages/`): `Module: require("...")` for modules loaded with `require`, `Global: name` for global tables, `Global/module: name` when it depends on the environment.
  - Document the fields modders configure, such as aircraft, weapon and unit tables.
- **`examples/`:** code and files that users or agents run, inject, load, build or adapt, in the skill that owns their environment or topic. Lua for several environments goes to `dcs-lua/examples/`. **`scripts/`** holds tools for agents and maintainers, not Lua that DCS runs.
- **Explanations of examples:**
  - A single-file example, script or mission file starts with its purpose, environment and how to run it, so that `rg` finds it. Name its main stub or skill if that helps. Comment each code block briefly beside it.
  - A mod or script project has a `README.md` with what it is and how to use it. Explanations go in its code comments; its files need no such header.
- **Links:** name a file only when it is the reference for a step in the skill, not just to make it findable. Prefer maintained, documented examples from this repository. Use external ones only if they add substantial information or a working example that is missing here. A link does not replace the rules needed to do the task.

## Edit

Edit the source under `$OPSDCS_ROOT/skills/`, not the installed copies. If the user has already approved an edit or chosen another process, follow that.

**Small edit:** show the exact lines and where they go, and wait for approval. `yes` or `ok` approves those lines. Then edit.

**Larger change,** such as the results of longer research or a rewrite:

1. Work on one skill at a time, with its stubs and what directly belongs to it. Read related skills for context, but do not rework them.
2. Show a short outline: what changes in the model, where the facts go, and what is moved or removed. Approval of the outline covers the edits within it; ask again if the plan changes.
3. Edit, then compare the old and new text sentence by sentence, including stubs. Remove only filler and duplicates. Compare again after every later fix.
4. Have a fresh subagent review the whole skill and its stubs without editing: do they follow this skill, are there contradictions, and was anything lost?
5. Judge the findings, because reviewers nitpick and make mistakes. Settle unclear facts with existing evidence or a quick test; ask before bigger tests. Tell the user if a tested fact turns out to be very different. Stop when another round would bring only nitpicks.
6. Give the user one summary for the final review. Only the user decides that the work is finished.

**After every edit:** reread the diff in its context against this skill. From the repository root, run `python skills/dcs/scripts/setup_dcs.py skills all`. Reply with the changed files and any open questions.
