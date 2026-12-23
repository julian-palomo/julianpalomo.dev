# julianpalomo.dev

Hi! This is the source code of my personal website,
[julianpalomo.dev](https://julianpalomo.dev).

It's a small site with an AI assistant you can ask about my experience. The
twist: it only answers from facts I've confirmed myself, shows where each
answer comes from, and says "I don't know" when it doesn't. I built it with
Claude Code, under a written set of rules, hooks and reviewers that live in
this repo too.

![The home page: the live Glasgow glen at dusk, the portrait and the chat with the cow](public/images/projects/site-home.png)

<img src="public/images/projects/site-home-phone.png" width="320" alt="The home page on a phone, in the dark theme">

## Status

It's a TanStack Start app (React, TypeScript in strict mode, Tailwind CSS)
that runs on Cloudflare Workers, in English at `/` and Spanish at `/es`.
Visitors in Spain get Spanish by default, everyone else English, and the
language toggle always wins. [`DESIGN.md`](DESIGN.md) describes how it looks,
moves and sounds.

- **The home page:** my pixel-art portrait, my name, my role, the chat with
  the assistant, and a card for each page below. "CV" gets my CV as a PDF,
  with no phone number or email address in it. "Contact" opens a form that
  emails me, protected by Cloudflare Turnstile and a limit of 5 messages a
  day per visitor; the message is never stored
  ([`docs/contact.md`](docs/contact.md)). "GitHub" opens my GitHub profile in
  a new tab.
- **Projects** (`/projects`, `/es/projects`): this site and Form:at, each
  with why I made it and what it does, taken from the facts I've confirmed.
- **How it's built** (`/how-its-built`, `/es/how-its-built`): for people who
  don't program, how the assistant is kept from making up my experience, and
  how I built the site with Claude Code.
- **The glen:** the hero is a live Highland glen. Its season follows the
  date, its sky the sun's real height over Glasgow, and its weather Glasgow's
  own: clouds, rain, snow, wind and haar, with leaves, petals, midges or frost
  by season. A small herd grazes, and with a mouse the glen notices the
  pointer: the midges chase it, the herd looks up and the pines sway. A gear
  lets visitors play with the sky on their own screen until they go back to
  live Glasgow.
- **The theme** follows day and night in Glasgow. A visitor who picks one
  with the toggle keeps it until Glasgow's next dusk or dawn, and the sun
  sets when they switch to the dark theme.
- **The assistant** is a Highland cow on the chat's edge. It listens while
  you type, chews while it looks things up, talks while the answer types
  itself out, licks its lips when it's done, and lowers its head when
  something goes wrong.
- **The wait for an answer** says what's happening: a status line ("Reading
  3 confirmed facts…") and the facts it's reading, as chips. After 3 seconds
  with no word, the cow puts on its glasses and reads a notebook.
- **The first visit** introduces the page in order: who I am, the glen
  waking up, then the cow, which says hello big in the hero and flies down to
  the chat. Later visits that week get a 2s version, and any tap ends it.
- **Sounds:** quiet CC0 sounds answer what the visitor does, such as a pop
  when they ask, a soft typing loop while the answer types itself out, a
  chime when it ends and a moo when they pat the cow. They're on by default,
  and a mute button in the hero turns them off.
- **Moving between pages** is a short view transition where the browser
  supports one, and links to other sites open in a new tab.

The weather comes from [Open-Meteo](https://open-meteo.com/) through our
Worker, at `GET /api/weather`, so the visitor's IP never reaches Open-Meteo.
The Worker keeps each answer for 30 minutes (5 after a failure), so the site
calls Open-Meteo at most about 48 times a day per Cloudflare data centre, and
needs no key and no cron. The page fetches it after it loads and keeps a clear
sky when it fails. The footer credits Open-Meteo, as its CC BY 4.0 terms ask.

You ask a question and the answer streams in from Claude (Sonnet 5.5, through
the Vercel AI SDK), which can only look up the facts I've confirmed. A
suggested question asked again replays the model's stored answer at once,
with no call and no cost. Answers type themselves out word by word and are
followed by more questions to ask. On a phone the chat gets a compact bar and
a composer fixed above the keyboard; screen readers hear each answer once,
whole.

Each fact an answer cites shows as a numbered citation, and a "Check
sources" link under the answer unfolds a chip for each one, such as "1 · CV ·
Cazoo · Redux → Zustand". A citation only counts if the model looked that
fact up while answering. Tapping a number or a chip opens the claim as I
confirmed it, with the date I confirmed it; the model never sees that date.
[`docs/architecture.md`](docs/architecture.md) follows one question all the
way.

Every question goes through two daily limits kept in Cloudflare D1: 30
questions per visitor, and about $1 of model spend across everyone. Visitors
are counted by a hash that changes every day, never by their IP. The live
site has its API key and its limits in place, so the chat answers on
[julianpalomo.dev](https://julianpalomo.dev); without a key it says it isn't
available.

A shared link shows a preview card in its language, the tab shows the cow's
head, and search engines get a sitemap and a schema.org `Person`.

The site counts how it's used with its own small event log in D1, read with
`pnpm stats`: where visits come from, what visitors ask, which questions had
no claim to answer them, how far they get and which toys they play with. No
IP, user agent or cookie id is stored. Question text is kept anonymously for
90 days, and the composer says so; events are kept for 13 months. Only the
real site counts, bots and headless browsers are dropped, and `?notrack`
leaves a browser out. Cloudflare Web Analytics stays as a rough second opinion
on visit counts ([`docs/analytics.md`](docs/analytics.md)).

What exists around it:

- Biome for lint and format, `tsc` for types, knip for unused code and
  dependencies
- A data file with those facts (claims), a Zod schema that validates it, and a
  filter that hands out only the facts I've confirmed
- The chat endpoint, with three read-only tools that hand the model those
  confirmed facts and nothing else, the daily limits in D1, a cache in D1
  that answers a suggested question asked again at once, and a demo mode for
  previews and tests
- Vitest for unit tests, and Playwright for every page, the chat (in demo
  mode) and a check that the browser bundle holds no API key or claims data
- Evals: questions asked to the real assistant through the same code as the
  chat, with code checks and a second model that judges every answer sentence
  by sentence, calibrated before each run, and a score and a cost per run
- lefthook, which runs Biome on staged files before each commit
- GitHub Actions, which run the checks, the unit tests, knip, the Claude Code
  hook tests and the Playwright tests on every pull request to `main`, and the
  evals when the `run-evals` label is added to one that touches the assistant,
  its claims or the evals
- Cloudflare Workers Builds, which deploys `main` and gives every pull request
  its own preview URL
- Instructions and tooling for AI coding agents: [`AGENTS.md`](AGENTS.md) (also
  read as `CLAUDE.md`, a symlink to it), plus rules, hooks, skills and reviewer
  subagents for Claude Code in [`.claude/`](.claude/README.md)

### Working with Claude Code

The repo is built with Claude Code, and the setup is part of the project:
[`.claude/README.md`](.claude/README.md) explains every piece. If you clone it
and use Claude Code yourself, you can add a `CLAUDE.local.md` at the root for
your own preferences, for example "Talk to me in Spanish. Write everything that
goes into the repo in English." It's gitignored, so it never reaches the repo.

### Running it

You need the Node version in [`.node-version`](.node-version) and pnpm (the
version is pinned in `package.json`). Then:

```sh
pnpm install
pnpm dev
```

| Command                 | What it does                                                                                                                                                              |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `pnpm dev`              | Starts the dev server. Add `--host` to open it from a phone on the same wifi.                                                                                             |
| `pnpm build`            | Builds the app for production into `dist/`.                                                                                                                               |
| `pnpm preview`          | Serves the last build in the local Workers runtime. Run `pnpm build` first.                                                                                               |
| `pnpm check`            | Runs Biome (lint and format), then `tsc`.                                                                                                                                 |
| `pnpm test`             | Runs the unit tests once with Vitest.                                                                                                                                     |
| `pnpm test:e2e`         | Builds, serves and runs the Playwright tests in Chromium.                                                                                                                 |
| `pnpm test:hooks`       | Runs the tests for the Claude Code hooks in `.claude/hooks/` and two skill scripts, `wait-for-reply.sh` and `create-check.sh`.                                            |
| `pnpm eval`             | Asks the real assistant the eval cases and has a second model judge the answers. Costs money: about $0.09, then $0.01–0.02 a case. `-t <case-id>` runs one.               |
| `pnpm knip`             | Reports unused files, exports and dependencies.                                                                                                                           |
| `pnpm verify`           | Runs Biome without fixing, `tsc`, knip, the unit tests and the hook tests: what CI checks short of the build, e2e and the evals.                                          |
| `pnpm db:migrate:local` | Applies the D1 migrations to the local database in `.wrangler/state`.                                                                                                     |
| `pnpm og`               | Rewrites the link preview images and the icons in `public/` from a card drawn with the site's own components (`scripts/og/`). Run it after changing the name or the role. |
| `pnpm sounds`           | Builds the sound sprite in `public/sounds/` from one file per sound in `sounds/` (`docs/sounds.md`). Needs ffmpeg.                                                        |
| `pnpm stats`            | Prints the analytics report for the last 7 and 30 days from the production D1 (needs a Cloudflare login); `--local` reads the local one (`docs/analytics.md`).            |

To try the assistant locally, copy `.dev.vars.example` to `.dev.vars` (it's
gitignored), put an Anthropic API key in it, and set `VISITOR_SALT` to any long
random string (the salt for the visitor hash). Then run `pnpm db:migrate:local`
once to create the tables in the local D1. With a key but no salt, `/api/chat`
answers "not available", so the model is never called without its limits.
Without a key it answers "not available" too; with `BOT_DEMO=1` instead of a
key, it answers in demo mode, as on previews. `pnpm test:e2e` never uses your key: it builds with
`wrangler.jsonc`'s `e2e` environment, which loads no secrets and runs in demo
mode.

The contact form needs two more secrets in production: `TURNSTILE_SECRET_KEY`,
the Turnstile widget's secret, and `CONTACT_TO`, the verified Email Routing
address that messages go to. Locally and on previews, `CONTACT_DEMO=1` checks
Turnstile with Cloudflare's test keys and sends nothing
([`docs/contact.md`](docs/contact.md)).

`pnpm eval` reads the API key from `.dev.vars` too, asks the assistant every
case in [`evals/`](evals/) through the same code as `/api/chat`, checks each
answer in code (citations, length, no contact details, no Markdown), and then
has a second model, Claude Sonnet 5.5, judge every answer sentence by
sentence against the claims it used: a sentence that says more than its claim
("managed" where the claim says "technical lead") fails the case. Before any
case, the judge must get a set of calibration answers right, or the run stops.
The report gives the score and the estimated cost. Results also go to
`evals/results/`, which is gitignored. `EVAL_REPEAT=2 pnpm eval` asks each case
twice, as a baseline does. A run passes when every critical case passes every
time and at least 90% of all runs pass; it stops at $2 of estimated cost per repeat ($4 for a baseline). A
run in which the model API failed (no credit, a bad key, a rate limit, an
overload) is inconclusive, neither a pass nor a failure of the bot.
[`docs/evals.md`](docs/evals.md) has every baseline so far.

CI runs `pnpm eval` once when the `run-evals` label is added to a pull
request that changes the assistant's code, the claims, the evals or the
dependencies, never on a push. It runs on a separate API key and writes the
score, the critical failures and the cost to the job's summary.
There a pass rate below 90% is a warning, not a failure: one run of 72 answers
is too small to tell a real drop from noise. Every other reason still fails
the job.

The first time you run `pnpm test:e2e`, install the browser with
`pnpm exec playwright install chromium`. It serves its own build on a port of
its own (4173 in CI, one per worktree locally, or `E2E_PORT`) and stops at once
if something else is already there, such as a `pnpm preview`, so it never tests
a build it didn't make. To fix
formatting yourself, run
`pnpm exec biome check --write`.

### Deploys and previews

Cloudflare's Git integration for Workers
([Workers Builds](https://developers.cloudflare.com/workers/ci-cd/builds/))
builds the repository on every push. Nothing deploys from GitHub Actions, and
no Cloudflare credentials live in GitHub.
[The ADR](docs/adr/2026-10-27-deploy-with-workers-builds.md) explains why.

- **Production:** a merge to `main` runs `wrangler deploy`, which updates
  [julianpalomo.dev](https://julianpalomo.dev). The custom domain is declared
  in [`wrangler.jsonc`](wrangler.jsonc).
- **Previews:** every push to any other branch builds a preview that doesn't
  touch the live site. Cloudflare comments on the pull request with the build
  status and the preview URL, on `workers.dev`, which opens on a phone like any
  other link. Preview URLs are public. Previews have no API key, so the chat
  there answers in demo mode: a scripted answer that says it's a demo and
  quotes one confirmed fact, without calling the model.

The build settings live in the `julianpalomo-dev` Worker's settings in the
Cloudflare dashboard, not in the repo:

| What                     | Value                                                             |
| ------------------------ | ----------------------------------------------------------------- |
| Production branch        | `main`                                                            |
| Build command            | `pnpm run build`                                                  |
| Deploy command           | `npx wrangler deploy` (Cloudflare's default)                      |
| Builds on other branches | On, with `npx wrangler preview` (Cloudflare's default, open beta) |

The build image reads the Node version from `.node-version` and the pnpm
version from `packageManager` in `package.json`.

## The plan

The home page, Projects and How it's built are done. What's next:

- **Asking by voice** ([#141](https://github.com/julian-palomo/julianpalomo.dev/pull/141), a draft):
  record a question, transcribe it in our Worker, and put the text in the
  composer to send.
- **More claims,** so the assistant can answer more about my work.
- **The final pass** ([#115](https://github.com/julian-palomo/julianpalomo.dev/issues/115)):
  a code review, true docs, and then performance.

Each piece of work is a
[GitHub issue](https://github.com/julian-palomo/julianpalomo.dev/issues), and
each decision is recorded as it's made, one file each, in
[`docs/adr/`](docs/adr/README.md).

## Docs

- [`AGENTS.md`](AGENTS.md): instructions for AI coding agents working on the
  repo.
- [Glossary](GLOSSARY.md): one word for each concept of the site and of
  how it's built, and the words to avoid.
- [How a question is answered](docs/architecture.md): the path of one question
  through the limits, the model, its tools and the citation check.
- [`DESIGN.md`](DESIGN.md): how the site looks, moves and sounds: colours,
  type, the live Highland landscape, the cow and the chat.
- [Sounds](docs/sounds.md): where each sound came from, its licence, and how
  to replace one and rebuild the sprite.
- [Analytics](docs/analytics.md): what the site counts and never counts, how
  long it keeps it, who is left out, and how to read `pnpm stats`.
- [Evals](docs/evals.md): how the assistant is tested against its claims,
  and the score of every baseline.
- [Architecture decision records](docs/adr/README.md): what was decided,
  what else was considered, and why.
- [The contact form](docs/contact.md): how a message reaches me, what is
  checked on the way, and what is never kept.
- [Performance](docs/performance.md): how fast each page loads, what it loads,
  and how to measure it again.
- [Tech debt](docs/tech-debt.md): shortcuts taken on purpose, and their status.

## Licence

The code is MIT. My personal content (facts and texts about me, CV documents,
photos) is not licensed for reuse. [`LICENSE`](LICENSE) has the exact split.

## Contact

[LinkedIn](https://www.linkedin.com/in/julianpalomo) ·
[GitHub](https://github.com/julian-palomo)
