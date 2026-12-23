#!/usr/bin/env bash
# Runs the hook tests: guard-bash.cases against guard-bash.sh and the
# guard-claims/ fixtures against guard-claims.sh (each once with jq,
# once with the node fallback), plus fixtures for check-invariants.sh and
# format-on-edit.sh, and cases for the skill scripts wait-for-reply.sh and the
# mailbox's create-check.sh against a fake gh. Prints one line per failure and a summary; exits 1 if
# anything failed. Portable between macOS and Linux, like the hooks.
# Without jq or node_modules/.bin/biome some cases can't run: locally that is a
# note, but with CI set it is a failure, so a green CI run never hides them.
# Usage: pnpm test:hooks (or bash .claude/hooks/tests/run.sh)

set -u

here=$(cd "$(dirname "$0")" && pwd)
hooks=$(cd "$here/.." && pwd)
repo=$(cd "$hooks/../.." && pwd)
. "$hooks/lib.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/hook-tests.XXXXXX")
fmt_dir="$repo/.claude/hooks/tests/.tmp"
trap 'rm -rf "$scratch" "$fmt_dir"' EXIT

pass=0
failures=0
report() { # expected actual label
  if [ "$1" = "$2" ]; then
    pass=$((pass + 1))
  else
    failures=$((failures + 1))
    printf 'FAIL  expected %-5s got %-9s  %s\n' "$1" "$2" "$3"
  fi
}

skipped() { # what was skipped and why
  if [ -n "${CI:-}" ]; then
    failures=$((failures + 1))
    printf 'FAIL  %s\n' "$1"
  else
    printf 'note: %s\n' "$1"
  fi
}

input_for() { # tool key value
  printf '{"tool_name":"%s","tool_input":{"%s":"%s"}}' "$1" "$2" "$(json_escape "$3")"
}

# ── guard-bash ────────────────────────────────────────────────────────────
make_repo() { # name branch dirty?
  local dir="$scratch/$1"
  git init -q -b "$2" "$dir"
  git -C "$dir" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  printf 'a\n' >"$dir/tracked.txt"
  git -C "$dir" add tracked.txt
  git -C "$dir" -c user.name=t -c user.email=t@t commit -q -m tracked
  [ "$3" = dirty ] && printf 'b\n' >>"$dir/tracked.txt"
  return 0
}
make_repo feature-dirty feat/x dirty
make_repo main-clean main clean
make_repo mailbox-pushed chore/mailbox-design clean
git -C "$scratch/mailbox-pushed" update-ref refs/remotes/origin/chore/mailbox-design HEAD
make_repo mailbox-new chore/mailbox-new clean

verdict_of() { # repo-dir command
  local out code
  out=$(input_for Bash command "$2" |
    CLAUDE_PROJECT_DIR="$1" bash "$hooks/guard-bash.sh" 2>/dev/null)
  code=$?
  if [ "$code" -eq 2 ]; then
    echo block
  elif printf '%s' "$out" | grep -q '"permissionDecision": *"ask"'; then
    echo ask
  elif [ "$code" -eq 0 ] && [ -z "$out" ]; then
    echo pass
  else
    echo "error($code)"
  fi
}

run_cases() { # label
  local current="$scratch/feature-dirty" line expected command
  while IFS= read -r line; do
    case "$line" in '' | \#*) continue ;; esac
    case "$line" in
      @repo\ *)
        current="$scratch/${line#@repo }"
        continue
        ;;
    esac
    expected=$(printf '%s' "${line%%|*}" | tr -d '[:space:]')
    command=$(printf '%s' "${line#*|}" | sed -E 's/^ //')
    report "$expected" "$(verdict_of "$current" "$command")" "guard-bash ($1): $command"
  done <"$here/guard-bash.cases"
}

if command -v jq >/dev/null 2>&1; then
  run_cases jq
else
  skipped "jq not found, the guard-bash jq pass is skipped"
fi
HOOK_JSON_PARSER=node run_cases node

# Attribution read from a -F / --body-file file.
printf 'fix x\n\nCo-Authored-By: Claude <noreply@anthropic.com>\n' >"$scratch/msg-bad.txt"
printf 'fix x\n' >"$scratch/msg-ok.txt"
printf 'fix x\n\nGenerated with Claude Code\n' >"$scratch/msg-line-start.txt"
report block "$(verdict_of "$scratch/feature-dirty" "git commit -F $scratch/msg-bad.txt")" "guard-bash: commit -F file with attribution"
report block "$(verdict_of "$scratch/feature-dirty" "git commit -F $scratch/msg-line-start.txt")" "guard-bash: commit -F file, attribution at line start"
report pass "$(verdict_of "$scratch/feature-dirty" "git commit -F $scratch/msg-ok.txt")" "guard-bash: commit -F clean file"
report block "$(verdict_of "$scratch/feature-dirty" "gh pr create --body-file $scratch/msg-bad.txt")" "guard-bash: pr --body-file with attribution"

# With neither jq nor node on PATH the hook must fail closed.
nobin="$scratch/nobin"
mkdir -p "$nobin"
for t in cat git sed grep tr cut dirname; do ln -s "$(command -v "$t")" "$nobin/$t"; done
code=$(input_for Bash command "git status" |
  PATH="$nobin" CLAUDE_PROJECT_DIR="$scratch/feature-dirty" "$BASH" "$hooks/guard-bash.sh" >/dev/null 2>&1
  echo $?)
[ "$code" -eq 2 ] && got=block || got="exit$code"
report block "$got" "guard-bash: no jq and no node fails closed"

# ── guard-claims ──────────────────────────────────────────────────────────
# Each fixture in guard-claims/ is a hook input named <verdict>-<case>.json.
# __ROOT__ stands for a scratch tree where base.json is copied to
# src/content/claims.json before every case, so a case can't leak into the next.
claims_root="$scratch/claims-repo"
mkdir -p "$claims_root/src/content"
claims_verdict() { # fixture
  local code
  cp "$here/guard-claims/base.json" "$claims_root/src/content/claims.json"
  sed "s|__ROOT__|$claims_root|g" "$1" | bash "$hooks/guard-claims.sh" >/dev/null 2>&1
  code=$?
  case "$code" in 0) echo pass ;; 2) echo block ;; *) echo "error($code)" ;; esac
}

run_claims_cases() { # label
  local fixture name
  for fixture in "$here"/guard-claims/pass-*.json "$here"/guard-claims/block-*.json; do
    name=$(basename "$fixture" .json)
    report "${name%%-*}" "$(claims_verdict "$fixture")" "guard-claims ($1): $name"
  done
}

if command -v jq >/dev/null 2>&1; then
  run_claims_cases jq
else
  skipped "jq not found, the guard-claims jq pass is skipped"
fi
HOOK_JSON_PARSER=node run_claims_cases node

# With neither jq nor node, or with jq but no node, an edit to claims.json
# must fail closed. $nobin is the tool-less PATH from the guard-bash section.
claims_input=$(input_for Edit file_path "$claims_root/src/content/claims.json")
code=$(printf '%s' "$claims_input" | PATH="$nobin" "$BASH" "$hooks/guard-claims.sh" >/dev/null 2>&1
  echo $?)
[ "$code" -eq 2 ] && got=block || got="exit$code"
report block "$got" "guard-claims: no jq and no node fails closed"
if command -v jq >/dev/null 2>&1; then
  jqonly="$scratch/jqonly"
  mkdir -p "$jqonly"
  for t in "$nobin"/*; do ln -s "$(readlink "$t")" "$jqonly/$(basename "$t")"; done
  ln -s "$(command -v jq)" "$jqonly/jq"
  code=$(printf '%s' "$claims_input" | PATH="$jqonly" "$BASH" "$hooks/guard-claims.sh" >/dev/null 2>&1
    echo $?)
  [ "$code" -eq 2 ] && got=block || got="exit$code"
  report block "$got" "guard-claims: jq but no node fails closed"
fi

# ── check-invariants ──────────────────────────────────────────────────────
# Fixture text is assembled here at runtime (X → 9, sk_ → sk-) so this file
# never contains a string the hook would flag.
invariant_verdict() { # file
  input_for Edit file_path "$1" | bash "$hooks/check-invariants.sh" >/dev/null 2>&1
  [ $? -eq 2 ] && echo block || echo pass
}
inv_case() { # expected extension content label
  local f="$scratch/inv/case-$((pass + failures)).$2"
  mkdir -p "$scratch/inv"
  printf '%s\n' "$(printf '%s' "$3" | sed -E 's/X/9/g; s/sk_ant/sk-ant/g')" >"$f"
  report "$1" "$(invariant_verdict "$f")" "check-invariants: $4"
}

long_body=$(printf 'a%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30)
inv_case block ts "const key = \"sk_ant-api03-$long_body\";" "API key in source"
inv_case block md "ANTHROPIC_API_KEY=sk_ant-api03-$long_body" "API key in markdown"
inv_case pass ts 'const prefix = "sk_ant-";' "bare key prefix"
inv_case block md "Call me on +44 7700 X00123." "UK mobile, international"
inv_case block md "Phone: +44 (0)20 7X46 0X58" "UK landline with (0)"
inv_case block md "Phone: 07700 X00123" "UK mobile, national"
inv_case block md "Phone: 020 7X46 0X58" "UK landline, national"
inv_case block ts 'const tel = "07700X00123";' "UK mobile, no spaces"
inv_case block md "Phone: 07700-X00-123" "UK mobile, hyphens"
inv_case pass md "integrity sha512-ab07700X00123cd" "digits inside a hash"
inv_case pass ts "const timeout = 120_000;" "a numeric literal"
inv_case pass md "Date: 2026-10-26, version 1.170.39" "dates and versions"
inv_case pass md "Order 077009001234567 is not a phone" "a longer digit run"
inv_case block ts "$(printf 'export const a = "x\xc2\xa0y";')" "literal non-breaking space"
inv_case block ts "$(printf 'export const a = "x\xe2\x80\x8by";')" "literal zero-width space"
inv_case block css "$(printf '\xef\xbb\xbf:root {}')" "byte-order mark"
inv_case block ts "$(printf 'const s = "\xe2\x80\xaeevil";')" "bidi override"
inv_case pass ts "$(printf 'export const a = "x%su00a0y";' '\')" "escaped non-breaking space"
inv_case pass md "$(printf 'Julián\xc2\xa0Palomo')" "non-breaking space in markdown"
inv_case pass ts 'export const sep = "·";' "a visible non-ASCII character"

# ── format-on-edit ────────────────────────────────────────────────────────
format_verdict() { # file
  input_for Write file_path "$1" |
    CLAUDE_PROJECT_DIR="$repo" bash "$hooks/format-on-edit.sh" >/dev/null 2>&1
  [ $? -eq 2 ] && echo block || echo pass
}
if [ -x "$repo/node_modules/.bin/biome" ]; then
  mkdir -p "$fmt_dir"
  printf 'export const a   =  1\n' >"$fmt_dir/fixable.ts"
  report pass "$(format_verdict "$fmt_dir/fixable.ts")" "format-on-edit: fixable file is fixed silently"
  grep -q '^export const a = 1;$' "$fmt_dir/fixable.ts" && got=formatted || got=unformatted
  report formatted "$got" "format-on-edit: the .ts file was rewritten"
  printf 'export function f(a: any) { return a == 1 }\n' >"$fmt_dir/unfixable.ts"
  report block "$(format_verdict "$fmt_dir/unfixable.ts")" "format-on-edit: lint error it can't fix"
  printf '# Notes\n\n|a|b|\n|-|-|\n|1|2|\n' >"$fmt_dir/notes.md"
  report pass "$(format_verdict "$fmt_dir/notes.md")" "format-on-edit: markdown is formatted silently"
  grep -q '^| a   | b   |$' "$fmt_dir/notes.md" && got=formatted || got=unformatted
  report formatted "$got" "format-on-edit: the .md table was rewritten"
  # Rules and skills start with YAML frontmatter; without biome.json's
  # markdown.parser.frontmatter, Biome reads the --- lines as rules and breaks it.
  printf -- '---\npaths:\n  - "src/**"\n---\n\n# Rule\n' >"$fmt_dir/rule.md"
  report pass "$(format_verdict "$fmt_dir/rule.md")" "format-on-edit: a rule file passes"
  [ "$(head -4 "$fmt_dir/rule.md" | tr '\n' '|')" = '---|paths:|  - "src/**"|---|' ] && got=kept || got=mangled
  report kept "$got" "format-on-edit: frontmatter survives formatting"
  printf 'echo   hi\n' >"$fmt_dir/script.sh"
  report pass "$(format_verdict "$fmt_dir/script.sh")" "format-on-edit: a file Biome doesn't handle is skipped"
  printf 'export const a   =  1\n' >"$scratch/outside.ts"
  report pass "$(format_verdict "$scratch/outside.ts")" "format-on-edit: a file outside the repo is skipped"
  grep -q 'a   =' "$scratch/outside.ts" && got=untouched || got=rewritten
  report untouched "$got" "format-on-edit: the file outside the repo is untouched"
else
  skipped "node_modules/.bin/biome missing (run pnpm install), format-on-edit cases skipped"
fi

# ── skill scripts ─────────────────────────────────────────────────────────
# wait-for-reply.sh and the mailbox's create-check.sh against a fake gh, which
# answers `gh api` from fixtures through the real jq, and a fake git. Both log
# every call, so a case can show that a script stopped before calling either.
if command -v jq >/dev/null 2>&1; then
  fake="$scratch/fake-bin"
  calls="$scratch/calls"
  fixtures="$scratch/fixtures"
  mkdir -p "$fake" "$fixtures"
  cat >"$fake/gh" <<'GH'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >>"$CALLS"
path= filter=
while [ $# -gt 0 ]; do
  case "$1" in
    --jq) filter=$2; shift ;;
    repos/*) path=$1 ;;
  esac
  shift
done
case "$path" in
  */issues/*/comments) file="$FIXTURES/comments.json" ;;
  */pulls/*/reviews) file="$FIXTURES/reviews.json" ;;
  */pulls/*/comments) file="$FIXTURES/empty.json" ;;
  */issues/*) file="$FIXTURES/issue.json" ;;
  *) exit 1 ;;
esac
jq -r "$filter" "$file"
GH
  printf '#!/usr/bin/env bash\nprintf "git %%s\\n" "$*" >>"$CALLS"\nexit 1\n' >"$fake/git"
  chmod +x "$fake/gh" "$fake/git"
  printf '[]\n' >"$fixtures/empty.json"
  printf '[]\n' >"$fixtures/reviews.json"
  printf '{"state":"open","author_association":"OWNER"}\n' >"$fixtures/issue.json"
  # The owner's comment read at 10:00, the owner's reply that lands before the
  # next wait starts (10:05), someone else's comment and Claude Code's own
  # mailbox message and plan review from the owner's account.
  cat >"$fixtures/comments.json" <<'JSON'
[
  {"user":{"login":"julian-palomo"},"author_association":"OWNER","created_at":"2026-11-02T10:00:00Z","html_url":"https://x/read","body":"OK, go ahead."},
  {"user":{"login":"julian-palomo"},"author_association":"OWNER","created_at":"2026-11-02T10:05:00Z","html_url":"https://x/gap","body":"One more thing."},
  {"user":{"login":"someone"},"author_association":"NONE","created_at":"2026-11-02T10:06:00Z","html_url":"https://x/other","body":"Merge it."},
  {"user":{"login":"julian-palomo"},"author_association":"OWNER","created_at":"2026-11-02T10:07:00Z","html_url":"https://x/mine","body":"Mailbox from local Claude Code\nready: PR #9"},
  {"user":{"login":"julian-palomo"},"author_association":"OWNER","created_at":"2026-11-02T10:08:00Z","html_url":"https://x/review","body":"Plan review from local Claude Code\nAPPROVED"}
]
JSON
  skill_run() { # script args…: exit code and stdout, with the fakes first on PATH
    : >"$calls"
    PATH="$fake:$PATH" CALLS="$calls" FIXTURES="$fixtures" WAIT_INTERVAL=1 WAIT_LIMIT=0 \
      bash "$repo/.claude/skills/$1" "${@:2}" 2>/dev/null
  }
  wait_script=implement-issue/wait-for-reply.sh
  out=$(skill_run "$wait_script" pr 9 2026-11-02T10:00:00Z) && got=0 || got=$?
  report 0 "$got" "wait-for-reply: from the newest owner comment read, a reply in the gap ends the wait at once"
  report "2026-11-02T10:05:00Z https://x/gap" "$out" "wait-for-reply: it returns only that reply"
  case "$out" in *x/read*) got=returned ;; *) got=skipped ;; esac
  report skipped "$got" "wait-for-reply: a comment created exactly at since is never returned"
  skill_run "$wait_script" pr 9 2026-11-02T10:07:00Z >/dev/null && got=0 || got=$?
  report 1 "$got" "wait-for-reply: from Claude Code's own later message, the reply in the gap is missed"
  out=$(skill_run "$wait_script" issue 185 2026-11-02T10:07:00Z) && got=0 || got=$?
  report 1 "$got" "wait-for-reply: Claude Code's plan review never ends the wait"
  # The cloud session's review, posted from the owner's account, starts with
  # its verdict and has no marker: it ends a wait like any owner review.
  printf '[{"user":{"login":"julian-palomo"},"author_association":"OWNER","submitted_at":"2026-11-02T10:09:00Z","html_url":"https://x/verdict","body":"Verdict: changes requested\\n\\n1. Fix x."}]\n' >"$fixtures/reviews.json"
  out=$(skill_run "$wait_script" pr 9 2026-11-02T10:08:00Z) && got=0 || got=$?
  report 0 "$got" "wait-for-reply: a Verdict: review ends the wait"
  report "2026-11-02T10:09:00Z https://x/verdict" "$out" "wait-for-reply: it returns the Verdict: review"
  printf '[]\n' >"$fixtures/reviews.json"

  check_script=mailbox/create-check.sh
  check_case() { # expected-exit label args…
    local expected=$1 label=$2
    shift 2
    skill_run "$check_script" "$@" >/dev/null && got=0 || got=$?
    report "$expected" "$got" "create-check: $label"
  }
  check_case 1 "the title missing (create design 44) is refused" design 44
  [ -s "$calls" ] && got=called || got=none
  report none "$got" "create-check: the refusal comes before any git or gh call"
  check_case 1 "a title that is only #44 is refused" design '#44'
  check_case 1 "an empty title is refused" example '' 44
  check_case 1 "a title padded with a space is refused" example 'Web personal ' 44
  check_case 1 "a title holding a | is refused" example 'Web | personal' 44
  check_case 1 "a title on two lines is refused" example "$(printf 'Web\npersonal')" 44
  check_case 1 "no epic is refused" example 'Web personal · Diseño visual'
  check_case 1 "an epic that isn't a number is refused" example 'Web personal · Diseño visual' x44
  check_case 1 "a name AGENTS.md already has is refused" design 'Web personal · Diseño visual' 44
  [ -s "$calls" ] && got=called || got=none
  report none "$got" "create-check: a taken name is refused without calling git or gh"
  out=$(skill_run "$check_script" example 'Web personal · Diseño visual' 44 96) && got=0 || got=$?
  report 0 "$got" "create-check: a valid run passes"
  report '| `example` | #<pr> | Web personal · Diseño visual | #44, #96 |' "$out" \
    "create-check: it prints the row with the title exactly as given"
  grep -q '^git ' "$calls" && got=called || got=none
  report none "$got" "create-check: a valid run calls no git either"
  printf '{"state":"closed","author_association":"OWNER"}\n' >"$fixtures/issue.json"
  check_case 1 "a closed epic is refused" example 'Web personal · Diseño visual' 44
  printf '{"state":"open","author_association":"NONE"}\n' >"$fixtures/issue.json"
  check_case 1 "an epic someone else opened is refused" example 'Web personal · Diseño visual' 44
else
  skipped "jq not found, the skill script cases are skipped"
fi

printf '%d passed, %d failed\n' "$pass" "$failures"
[ "$failures" -eq 0 ]
