# The cloud review applies fixes only when they close it

- **Status:** Accepted
- **Date:** 2026-12-17

## Context

Two kinds of agent work on this repo. Local Claude Code sessions implement an
issue and open its PR. A cloud session, a thread in a Claude project that holds
the design context, reviews the PR. Both post from Julian's GitHub account.

After a review, the session that wrote the code has to notice it and come
back; the mailbox pointers and `wait-for-reply.sh` exist for that. Many
reviews ask only for small changes: a typo, a link, a line in a doc. If both
sessions could push whenever they liked, they could push to the same branch at
once. form-at settled the same question on 15 December 2026; this brings the
rule here.

## Decision

- **The cloud review starts with its verdict**: `Verdict: changes requested` or `Verdict: ready for the owner`. A review with no verdict line is Julian writing by hand.
- **One driver at a time.** The session that opened the PR drives its branch.
- **The cloud session pushes fixes only when every point of its review is mechanical**: spelled out exactly (the text to write, or the one command), needing no judgement and changing no behaviour, such as a typo, a doc or comment line, a link or formatting. Then its verdict is `ready for the owner` and it says it pushed.
- **Otherwise it pushes nothing**, its verdict is `changes requested`, and the whole review goes back to the driver.
- After a cloud push, the driver stays the same and runs `git merge origin/<branch>` before its next commit.
- A `Verdict:` review ends a wait and is the review to act on, but it is never an OK for a plan or a merge. Only Julian merges.

## Alternatives considered

- **The driver applies every fix.** The simplest rule, but every typo waits for the driving session to come back.
- **The cloud session applies every small fix.** Fewer waits, but "small" is vague and both sessions could push at the same time.

## Consequences

- A branch still has one driver; only mechanical commits come from elsewhere.
- "Mechanical" is a judgement call at the edge. When in doubt, the review goes back.
- No other agent reviews the cloud session's fixes. CI and Julian's merge check them.
- The cloud session doesn't run this repo's Claude Code hooks, so it checks its own commits against `AGENTS.md` by hand.
