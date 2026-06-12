---
name: reed-gh
description: Use when asked to "create issue", "create a GitHub issue", "file bug", "file a bug", "open PR", "open a pull request", "create pull request", "create an epic", "open a task", "break work into issues", or "/reed-gh". Triggered by issue creation, bug reporting, work breakdown, or PR creation for the reed repo.
---

# Reed GitHub Operations

Interactive GitHub issue and pull request creation for the reed repo. Creates well-structured issues and PRs with proper types via GraphQL, labels, sub-issue linking, and consistent formatting.

## When to Use

- User asks to create a GitHub issue (task, bug, feature, or epic)
- User wants to break work into trackable issues
- User reports a bug that needs tracking
- User says "create an epic", "file a task", "open an issue"
- User asks to create a PR, open a pull request
- After implementation work is done and needs review
- Invoked as `/reed-gh`

## Invocation

`/reed-gh` with optional args:

| Arg | Behavior |
|-----|----------|
| (none) | Interactive — ask what to create (issue or PR) |
| `epic` or `epic <desc>` | Start Epic creation flow |
| `task` or `task <desc>` | Start standalone Task/Bug/Feature creation flow |
| `pr` or `pr <desc>` | Start PR creation flow |
| `labels` | Ensure all labels exist on the repo |

---

# PRE-FLIGHT (ALL flows)

Run before creating anything. **The repo is NOT hardcoded — it is detected from the configured remote.**

1. `gh auth status` — must succeed. If it fails, stop and tell the user to run `gh auth login`.
2. **Detect the remote** from the repo root:
   ```bash
   REPO=$(cd /home/wohl/W/projects/reed && gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)
   ```
   If this fails or returns empty, **STOP immediately** and report:
   > No GitHub remote is configured for this repo (or the GitHub repo doesn't exist yet). Create it and wire the remote first — e.g. `gh repo create <owner>/reed --private --source . --remote origin` or `git remote add origin <url>` — then re-run.

   NEVER guess a repo name. NEVER create the repo yourself without an explicit user ask.
3. **Resolve the repository node ID** (needed for GraphQL issue creation):
   ```bash
   REPO_ID=$(cd /home/wohl/W/projects/reed && gh repo view --json id -q .id)
   ```
4. **Resolve issue type IDs** (org-level feature; may not exist):
   ```bash
   OWNER="${REPO%/*}"; NAME="${REPO#*/}"
   gh api graphql -H "GraphQL-Features: issue_types" \
     -f owner="$OWNER" -f name="$NAME" \
     -f query='
     query($owner: String!, $name: String!) {
       repository(owner: $owner, name: $name) {
         issueTypes(first: 25) { nodes { id name } }
       }
     }'
   ```
   Map the returned names (`Task`, `Bug`, `Feature`, `Epic`) to their `id`s and save them as `ISSUE_TYPE_TASK`, `ISSUE_TYPE_BUG`, `ISSUE_TYPE_FEATURE`, `ISSUE_TYPE_EPIC`. If the query errors or returns no nodes, issue types are unavailable on this org — fall back to plain `gh issue create` plus a `type:*` label (see Labels).
5. **Ensure required labels exist** (see Labels section).

If any step fails, stop and report — do not create half-configured issues.

---

# ISSUES

## Issue Title Format

- **Tasks/Bugs/Features:** `[SCOPE] Area -- Description`, where SCOPE is `MOBILE`, `TUI`, `DOCS`, or `INFRA`
  - `[MOBILE] Engine -- ORP misaligns on words with trailing punctuation`
  - `[TUI] Rendering -- Focus line flickers on resize`
  - `[INFRA] CLI -- ./reed init fails when images already exist`
- **Cross-frontend:** `[MOBILE/TUI] Spec -- Pause model diverges on em-dashes`
- **Epics:** `EPIC: Descriptive title`

## Issue Body Templates

### Task / Bug / Feature

```markdown
> Epic: #N  <!-- only if it belongs to an Epic, omit if standalone -->

## Context
<!-- What's happening and why it matters (1-2 paragraphs) -->

## Technical Problem
<!-- The actual technical issue: what component, what behavior, what's broken at the code level -->

## Environment
- Scope: mobile / tui / docs / infra
- Area: <!-- engine (timing, ORP, chunking, pause), EPUB parsing, settings, theming, CLI/containers, ... -->
- Component: <!-- file, module, or widget if known -->

## Steps to Reproduce  <!-- only for bugs, remove section otherwise -->
1.
2.
3.

## Current Behavior
-

## Expected Behavior
-

## Evidence
<!-- Logs, test output, screenshots, error messages. "None provided" if absent -->

## Acceptance Criteria
- [ ] <!-- specific, testable criterion (a `./reed mobile test` / `./reed tui test` case when applicable) -->
- [ ] <!-- specific, testable criterion -->

## Notes
<!-- Dependencies, open questions, related issues, spec impact (docs/product/spec.md). "None" if empty -->
```

If the change touches reading-engine *behavior* (timing rules, ORP rules, pause model), the Notes section MUST say whether `docs/product/spec.md` needs an update — the spec is the contract between the two frontends.

### Epic

```markdown
## Source
<!-- What originated this Epic: spec section, QA session, feature idea, etc. -->

## Context
<!-- What theme or goal unites these issues (1-2 sentences) -->

## Tasks
_PLACEHOLDER_ (updated after all tasks are created)

## Out of Scope
<!-- What will NOT be addressed. "None" if nothing explicitly excluded -->
```

## GraphQL Functions

**CRITICAL: `gh issue create --type` does NOT work. Use these GraphQL mutations when issue types are available (pre-flight step 4).**

### Create Issue with Type

```bash
gh_issue_create_with_type() {
  local title="$1" body_file="$2" labels_csv="$3" type_id="$4"
  local body=$(cat "$body_file")
  local body_json=$(printf '%s' "$body" | python3 -c 'import sys,json; print(json.dumps(sys.stdin.read()))')
  local title_json=$(printf '%s' "$title" | python3 -c 'import sys,json; print(json.dumps(sys.stdin.read()))')

  local result=$(gh api graphql \
    -H "GraphQL-Features: issue_types" \
    -f query="
    mutation {
      createIssue(input: {
        repositoryId: \"$REPO_ID\",
        title: $title_json,
        body: $body_json,
        issueTypeId: \"$type_id\"
      }) {
        issue { id number url }
      }
    }
  " 2>&1)

  ISSUE_NUM=$(echo "$result" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['createIssue']['issue']['number'])")
  ISSUE_URL=$(echo "$result" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['createIssue']['issue']['url'])")
  ISSUE_NODE_ID=$(echo "$result" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['createIssue']['issue']['id'])")

  if [ -n "$labels_csv" ]; then
    # NOT `gh issue edit --add-label` — see "gh gotcha" below. Apply via REST.
    local label_args=()
    IFS=',' read -ra label_arr <<< "$labels_csv"
    for lbl in "${label_arr[@]}"; do label_args+=(-f "labels[]=$lbl"); done
    gh api -X POST "repos/$REPO/issues/$ISSUE_NUM/labels" "${label_args[@]}" >/dev/null
  fi
  echo "$ISSUE_URL"
}
```

### Fallback (no issue types on the org)

```bash
gh issue create --repo "$REPO" --title "<title>" --body-file <body_file> --label "type:bug"
```

Then apply remaining labels via REST as above.

### Add Sub-Issue (link Task to Epic)

```bash
gh_add_sub_issue() {
  local parent_id="$1" child_id="$2"
  gh api graphql \
    -H "GraphQL-Features: sub_issues" \
    -f parentIssueId="$parent_id" \
    -f childIssueId="$child_id" \
    -f query='
    mutation($parentIssueId: ID!, $childIssueId: ID!) {
      addSubIssue(input: {
        issueId: $parentIssueId,
        subIssueId: $childIssueId
      }) {
        issue { id title }
        subIssue { id title }
      }
    }
  '
}
```

If issue types are unavailable but sub-issue linking works, still link sub-issues — they are independent features. Resolve node IDs for fallback-created issues via `gh issue view <N> --repo "$REPO" --json id -q .id`.

## Epic + Tasks Flow

1. **Ask clarifying questions** using AskUserQuestion: source/origin, theme, scopes affected (mobile/tui/docs/infra), tech labels, size estimate, urgency
2. **Pre-flight** (full sequence above)
3. **Analyze input** — each distinct problem becomes exactly 1 Task
4. **Create the Epic** using `gh_issue_create_with_type` with `ISSUE_TYPE_EPIC` (or the fallback with `type:epic`) and `_PLACEHOLDER_` in the Tasks section. Save `EPIC_NODE_ID`.
5. **Create each Task** with the correct type (`ISSUE_TYPE_TASK`, `ISSUE_TYPE_BUG`, or `ISSUE_TYPE_FEATURE`; fallback `type:*` label). Save each `ISSUE_NODE_ID`.
6. **MANDATORY: Link each Task as sub-issue** via `gh_add_sub_issue "$EPIC_NODE_ID" "$TASK_NODE_ID"`
7. **Update the Epic body** — replace `_PLACEHOLDER_` with the actual task checklist:
   ```markdown
   ## Tasks
   - [ ] #12 [MOBILE] Engine -- ORP misaligns on words with trailing punctuation
   - [ ] #13 [TUI] Rendering -- Focus line flickers on resize
   ```
   Update the body via REST (NOT `gh issue edit` — see "gh gotcha" below):
   ```bash
   gh api -X PATCH "repos/$REPO/issues/<EPIC_NUM>" -f body="$(cat <updated_body>)"
   ```
8. **Verify** sub-issue links exist by querying the Epic

## Standalone Task/Bug/Feature Flow

1. **Ask clarifying questions**: problem description, type (task/bug/feature), scope (mobile/tui/docs/infra), tech labels, size
2. **Optionally ask** if it should belong to an existing Epic (list open Epics: `gh issue list --repo "$REPO" --state open -L 20 --json number,title`)
3. **Pre-flight** (full sequence above)
4. **Create the issue** with the correct type via GraphQL (or fallback)
5. **If an Epic was chosen**: link as sub-issue via `gh_add_sub_issue`, then add the new task to the Epic's checklist by editing its body via REST (`gh api -X PATCH "repos/$REPO/issues/<EPIC_NUM>" -f body="$(cat ...)"`, NOT `gh issue edit` — see "gh gotcha")

---

# PULL REQUESTS

## PR Title Format

Conventional-commit style, matching the repo's commit convention:

```
<type>(<scope>): <description>
```

Where type is one of `feat`, `fix`, `refactor`, `chore`, `docs`, `test`, `perf` and scope is one of `mobile`, `tui`, `docs`, `infra`.

**Examples:**
- `feat(mobile): chunked RSVP playback with adaptive pause model`
- `fix(tui): focus line flicker on terminal resize`
- `refactor(infra): split docker-compose services per frontend`
- `docs(docs): EPUB parsing gotchas from chapter-split debugging`

**Cross-scope:** `feat(mobile,tui): align em-dash pause behavior with spec`

## PR Body Template

```markdown
> Closes #N  <!-- link to issue/epic, omit if no linked issue -->

## Context
<!-- Why this change exists. Link to issue/epic. 1-2 sentences. -->

## Changes
<!-- Bullet summary of what changed and why -->
-
-

## Test Plan
<!-- How to verify this works — use the project's verification commands -->
- [ ] `./reed mobile test` green / `./reed tui test` green (whichever applies)
- [ ] `./reed mobile analyze` clean / `./reed tui clippy` clean (whichever applies)
- [ ]
```

## PR Pre-Flight

1. `gh auth status` — must succeed
2. **Detect the remote** (same rule as issues): `gh repo view --json nameWithOwner -q .nameWithOwner`. No remote → STOP with the same clear message. NEVER push anywhere guessed.
3. Verify the current branch is NOT `main` — if on main, stop and tell the user to create a feature branch first
4. Verify the branch is **rebased on latest main** (`git fetch origin main && git log --oneline main..HEAD` / check `git status` after `git rebase origin/main` if behind) — this repo ALWAYS rebases, never merges
5. Check for uncommitted changes — warn if any exist
6. Check the branch has a remote tracking branch — if not, it will need `git push -u origin <branch>`
7. Verify no commit message references Claude Code (no "Claude", no `Co-Authored-By: Claude`) — this repo NEVER references Claude Code in commits or PRs. If found, stop and reword before pushing.

## PR Creation Flow

1. **Ask clarifying questions** via AskUserQuestion: what changed, which scope(s), linked issue number, type (`feat`/`fix`/`refactor`/etc.)
2. **Pre-flight** (all 7 steps above)
3. **Push the branch** if needed: `git push -u origin <branch>`
4. **Generate the PR title** following `<type>(<scope>): <description>`
5. **Generate the PR body** using the template, filling Context from the linked issue if provided. No Claude Code references anywhere.
6. **Create the PR**:
   ```bash
   gh pr create --title "<title>" --body "$(cat <<'EOF'
   > Closes #N

   ## Context
   ...

   ## Changes
   ...

   ## Test Plan
   ...
   EOF
   )"
   ```
7. **Apply labels** (optional) via the issues REST endpoint — a PR is an issue (NOT `gh pr edit --add-label`, see "gh gotcha"):
   ```bash
   gh api -X POST "repos/$REPO/issues/<PR_NUM>/labels" \
     -f "labels[]=scope:mobile" -f "labels[]=flutter"
   ```
8. **Edit the PR body** after create (if needed) via REST — `gh pr edit` may silently no-op:
   ```bash
   gh api -X PATCH "repos/$REPO/pulls/<PR_NUM>" -f body="$(cat body.md)"
   ```
9. **Report** the PR URL back to the user

> **gh gotcha — `gh pr edit` / `gh issue edit` can silently no-op.**
> On pinned `gh 2.46.0` (Debian) they resolve a hardcoded `projectCards` field
> (Projects *classic*), which GitHub has sunset, so the underlying GraphQL request
> errors and gh **aborts the edit without applying it — while still exiting 0.**
> It looks like it worked; it didn't. `gh pr create`, `gh issue create`, the GraphQL
> mutations above, and `gh label create` are unaffected — they never touch
> `projectCards`. **Rule: every post-create mutation (body, labels) goes through
> `gh api` REST** (`/issues/<N>/labels`, `/issues/<N>` or `/pulls/<N>`). Newer gh
> drops the field, but REST is the portable fix. Always confirm an edit with a
> read-back (`gh api repos/$REPO/issues/<N> -q .body`).

---

# SHARED

## Labels

### Label Schema

| Category | Color | Labels |
|----------|-------|--------|
| **Size** | green `#0e8a16` | `size:small`, `size:medium`, `size:big` |
| **Scope** | purple `#7B61FF` | `scope:mobile`, `scope:tui`, `scope:docs`, `scope:infra` |
| **Tech stack** | gray `#6e7681` | `flutter`, `dart`, `rust`, `ratatui`, `android`, `docker`, `epub` |
| **Type (fallback)** | blue `#1d76db` | `type:task`, `type:bug`, `type:feature`, `type:epic` — applied ONLY when org issue types are unavailable |

### Size Definitions

- `size:small` — Hours, not days
- `size:medium` — 1-3 days
- `size:big` — 3+ days, probably needs breaking down

### Ensure Labels Exist

Run during pre-flight or when the `labels` arg is passed (`--force` makes it idempotent):

```bash
# Size labels
gh label create "size:small" --repo "$REPO" --color "0e8a16" --description "Hours, not days" --force
gh label create "size:medium" --repo "$REPO" --color "0e8a16" --description "1-3 days" --force
gh label create "size:big" --repo "$REPO" --color "0e8a16" --description "3+ days, probably needs breaking down" --force

# Scope labels
for scope in mobile tui docs infra; do
  gh label create "scope:$scope" --repo "$REPO" --color "7B61FF" --force
done

# Tech stack labels
for lbl in flutter dart rust ratatui android docker epub; do
  gh label create "$lbl" --repo "$REPO" --color "6e7681" --force
done

# Type fallback labels (only needed if org issue types are unavailable)
for t in task bug feature epic; do
  gh label create "type:$t" --repo "$REPO" --color "1d76db" --force
done
```

## Core Rules

- **No remote, no operation.** Every flow starts by detecting the remote via `gh repo view`; if there is none, fail with the exact message in Pre-Flight step 2. Never guess, never auto-create.
- **1 Task = 1 problem.** Never combine multiple problems into one issue.
- **Ask before creating.** Use AskUserQuestion to gather context BEFORE creating anything.
- **Types via GraphQL only.** The `gh issue create --type` flag does NOT work. Fallback labels only when the org has no issue types.
- **Sub-issue linking is MANDATORY** when tasks belong to an Epic.
- **Write for someone who wasn't there** — a dev should understand the problem in 1 minute.
- **Evidence over assumptions.** Use logs, test output, error messages.
- **Acceptance criteria must be testable** — ideally a `./reed mobile test` / `./reed tui test` case; no vague "improve the UX".
- **Technical Problem is KEY** — describe the code-level root cause, not just user-facing symptoms.
- **Engine behavior changes name the spec** — if timing/ORP/pause behavior changes, the issue/PR must say whether `docs/product/spec.md` is updated and whether the other frontend diverges.
- **PRs link to issues** — always ask if there's a related issue to close.
- **Never PR from `main`** — refuse if on main; feature branches only, always rebased.
- **Never reference Claude Code** in commit messages, PR titles, or PR bodies.

## Anti-Patterns

- Creating issues or PRs without asking clarifying questions first
- Hardcoding or guessing a repo name instead of detecting it via `gh repo view`
- Using `gh issue create --type` instead of GraphQL
- Combining multiple problems into a single task
- Vague acceptance criteria ("make it better", "improve performance")
- Missing the Technical Problem section or copying Context into it
- Skipping sub-issue linking when tasks belong to an Epic
- Creating labels with wrong colors or naming conventions
- Creating a PR from `main`, or merging instead of rebasing
- PR descriptions with no Context or Test Plan
- Any mention of Claude Code in commits or PRs

## Error Handling

- `gh auth status` fails: tell the user to run `gh auth login`
- `gh repo view` fails / no remote: STOP with the no-remote message from Pre-Flight step 2 — do not proceed with any creation
- Issue types query returns nothing: switch to the fallback path (`gh issue create` + `type:*` label), say so explicitly
- GraphQL mutation fails: print the raw error, verify the issue type ID is correct
- Label creation fails: check if the label exists with different casing
- Sub-issue linking fails: print the error, provide the manual command for retry
- Epic body update fails: print the error, provide the body content so the user can update manually
- PR creation fails: check branch state, remote tracking, and auth
- On `main` when creating a PR: tell the user to create a feature branch first
- `gh pr edit` / `gh issue edit` "succeeds" (exit 0) but the change isn't applied: the silent Projects-classic failure — re-run via `gh api` REST (see "gh gotcha") and confirm with a read-back

## Limitations

- Issue types require GraphQL — `gh issue create --type` is broken; and they only exist if the org defines them (fallback labels otherwise)
- GitHub Projects integration is not handled (use the GitHub UI)
- Cannot assign milestones via this flow
- Body edits via REST (`gh api -X PATCH .../issues/<N>`) overwrite the entire body — read the current body first if you mean to append
- `gh pr edit` / `gh issue edit` may silently no-op (Projects-classic deprecation on gh 2.46.0) — all post-create mutations use `gh api` REST instead (see "gh gotcha")
