# Every plan is reviewed by a second agent

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Since the issue workflow arrived
([`2026-10-26-git-rules-and-issue-workflow.md`](2026-10-26-git-rules-and-issue-workflow.md)),
a local Claude Code session posts its plan on the issue and waits for an OK
before writing code: Julian's, or the cloud session's, which a mailbox pointer
wakes. Every plan waits for one of them, the small, well specified ones
included, and the agent that wrote a plan judges it generously.

Julian's other two repos work differently. paste-and-taste has had a plan
reviewer since 15 November 2026, and form-at adopted it on 15 December 2026: a
read-only subagent that didn't write the plan reads it in a fresh context,
against the issue and the code, before anyone else does. This decision brings
the three repos into line.

## Decision

- **Every plan is read by the `plan-reviewer` subagent** (`.claude/agents/plan-reviewer.md`) before any code is written. It answers `APPROVED`, `CHANGES` or `OWNER` in a fixed shape, with a "Needs a run" list for what only running something can show, and `/implement-issue` posts the answer on the issue as `Plan review from local Claude Code`. `wait-for-reply.sh` never takes that comment for an OK.
- **The reviewer may approve a plan** whose issue says `reviewer` in its "Plan review" section. Two reviews at most; a second that doesn't approve sends the plan to Julian.
- **Some plans always wait for Julian**, after one review: the issue says `owner` or has no such section, or the plan touches the claims, the bot's prompt, tools, model or settings, `evals/`, `migrations/` or D1, Cloudflare, CI, dependencies or `.claude/`. These are where a mistake puts a false sentence in Julian's mouth, costs money, loses data or weakens the guards.
- **A plan that waits gets the mailbox pointer** `plan: #N`, after its review is on the issue, so the cloud session reads a plan that has already been checked. An approved plan wakes nobody.
- **The reviewer runs on Opus**, Julian's choice, as in form-at. It reads the web to check versions and documentation, and runs nothing.
- **Issues follow `.github/ISSUE_TEMPLATE/task.md`**, whose "Done when" lists checks that can be run: the reviewer measures the plan against them.
- **Teach as you go, test first, root cause before a fix** join `AGENTS.md` §2, so the three repos are worked the same way.

## Alternatives considered

- **Julian or the cloud session approves every plan**, as before. The safest, and one of them becomes the queue for every issue, the well specified ones included.
- **Review only the plans the reviewer can approve.** One subagent run fewer, but the riskiest plans would be the only ones without a second reader.
- **A different model for the reviewer than for the implementer**, as paste-and-taste does. A second model is less likely to share the author's blind spots, but it spends scarcer credits. Not chosen, as in form-at.
- **Give the reviewer a shell** so it can run checks. It could then change the repo; the hooks guard against mistakes, not a reviewer that edits.

## Consequences

- Every issue spends one or two reviewer runs on Opus.
- Plans in the listed areas still wait for Julian, so the riskiest work isn't faster; it arrives already checked.
- The reviewer and the implementer run on the same model and can share blind spots. Tests, the diff reviewers at handoff, the PR review and Julian's merge stay the safety net.
- The quality of the issue decides the quality of the review: an issue with no runnable "Done when" gives the reviewer nothing to measure.
- The How it's built cycle has a step for the plan reviewer, so the page keeps telling the truth about the loop.
