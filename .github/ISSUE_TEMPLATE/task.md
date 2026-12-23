---
name: Task
about: One unit of work for a coding agent. One issue, one branch, one pull request.
title: ""
assignees: julian-palomo
---

<!--
The issue is the spec: the agent that implements it reads nothing else about
what to build. Fill in every section; write "None" instead of deleting one.
AGENTS.md section 2 and the implement-issue skill say how an issue is worked on.
The issue is public: nothing private in it.
-->

## Goal

<!-- One or two sentences: what exists when this is done, and who it is for. -->

## Context

<!--
"Part of #N" when it belongs to an epic, the records in docs/adr/ it builds on,
the issues or pull requests it follows, and the rows of docs/tech-debt.md it
comes from.
-->

## Out of scope

<!-- What looks like part of this and is not. Each line saves a question. -->

## Requirements

<!-- What must be true, one line each. Decisions already taken go here, with their link. -->

## Done when

<!--
Checks that can be run, one per line: a command and what it shows, or a test
and what it proves. "It works" is not a check. Anything a visitor sees also
needs its e2e spec and `pnpm test:e2e`.
-->

- [ ]

## Plan review

<!--
`reviewer`: the plan-reviewer subagent may approve the plan. `owner`: the plan
waits for the owner. The reviewer reads the plan either way. A plan that
touches the claims, the bot's prompt, tools, model or settings, evals/,
migrations/ or D1, Cloudflare, CI, dependencies or .claude/ goes to the owner
whatever this says.
-->

reviewer

## What this practises

<!-- The concept this issue is a chance to learn, in one line. The pull request says how it was applied. -->
