---
name: darumaotoshi
description: Merge a stack of pull requests for the user, bottom first, like knocking out the blocks of a daruma otoshi one at a time. It watches the bottom PR until it can merge (CI, reviews, conflicts, bot comments), fixes what is in the way, merges it the way this repository merges, syncs the stack, and moves on to the next one, until the stack is gone. How a PR gets merged differs per repository, so it first learns that from the repository's rules and its recently merged PRs, and confirms it with the user. Trigger on "/darumaotoshi", "merge the stack for me", or when the user asks to watch a stack and merge it bottom-up.
---

# darumaotoshi

Merge a stack of PRs bottom-up on the user's behalf. A stacked PR can only
merge once everything below it has, so someone has to keep coming back: wait
for CI, answer the review, merge, sync the stack, and start over on the next
one. This skill does that loop.

Running it is the user's permission to merge **the PRs of this one stack**,
and nothing else. It never merges a PR outside the stack.

## Where to run

In a worktree that has the stack checked out (`gh stack view --json` works).
An argument (a PR number or URL from the stack, or a stack number) picks the
stack; otherwise the current branch's stack. In a beads epic, run it in the
work session, which owns the stack (bd-go); its sweep closes the children as
their PRs merge.

`gh stack --version` must work; if not, tell the user
(`gh extension install github/gh-stack`).

## 1. Learn how this repository merges

Every repository has its own path to a merge: a required review, a label a
bot reads, an AI review that must be answered, a merge queue, a bot that
merges on its own. Find this one out from the repository itself, read-only:

- **Rules**: the base branch's protection and rulesets
  (`gh api repos/{owner}/{repo}/rules/branches/<base>`, and
  `gh api repos/{owner}/{repo}/branches/<base>/protection` if allowed):
  required checks, required approvals, code owners, up-to-date branches,
  merge queue. Allowed merge methods and auto-merge
  (`gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed,autoMergeAllowed,deleteBranchOnMerge`).
- **What the repository reacts to**: workflows triggered by labels, reviews,
  or comments (`on: pull_request: types: [labeled]`, `pull_request_review`,
  `issue_comment`), and what they do: approve, enable auto-merge, run a
  review, hold.
- **What recent merges looked like**: the user's last merged PRs into the
  same base (`gh pr list --state merged --author @me --base <base> --limit 20
  --json number,labels,reviews,mergedBy,mergedAt`, and the timeline of a
  few of them, `gh api repos/{owner}/{repo}/issues/<n>/timeline`): who
  approved, which labels were added and removed and when, who merged (the
  user, a bot, auto-merge, a queue), and what happened after a fix was
  pushed.
- **What the repository says**: AGENTS.md, CLAUDE.md, CONTRIBUTING, the PR
  template.

Write it down as the **merge recipe**: what has to be true before a PR can
merge, who or what does the merge, and what has to be redone after pushing
a fix. For example, in a repository where a bot approves on an
`auto-approve` label and a new push invalidates the approval, the recipe
says: take the label off before pushing a fix, push, put it back once CI is
green, and let the bot merge.

Keep it at `${XDG_STATE_HOME:-$HOME/.local/state}/darumaotoshi/<owner>/<repo>.md`
with the date it was learned. On a later run, read it, check it against the
repository again, and point out what changed.

**Show the recipe and the stack (bottom to top: PR, title, state) to the
user and wait for a yes before the first merge.** What the user corrects
goes into the recipe file.

## 2. Knock out the bottom PR, then the next

Work on the lowest open PR of the stack only; the ones above it wait.
Repeat until it is merged:

- **Waiting** (checks running, a bot or reviewer yet to respond, a queue):
  wait in the background, not in a busy loop (`gh pr checks <n> --watch`,
  or a check every few minutes). Say what you are waiting for.
- **A check failed**: read why (`gh run view <run> --log-failed`). Caused
  by the PR → fix it on that branch, following the recipe for what to undo
  before the push and redo after it. Push with `gh stack push` (or
  `gh stack sync` when the layers above need the change rebased in). Not
  caused by the PR (an outage, a flaky test that passes on its base) →
  rerun it once (`gh run rerun <run> --failed`); still failing → ask the
  user.
- **Review comments, from people or bots**: fix what is clearly right, and
  reply on the thread with what was changed. A comment that asks for a
  decision (design, scope, a trade-off) goes to the user. Never resolve a
  thread you did not answer.
- **Conflict, or the base moved and the recipe requires up-to-date
  branches**: `gh stack sync`; on a rebase conflict, `gh stack rebase`,
  resolve, `gh stack rebase --continue`, `gh stack push`.
- **Ready**: merge it as the recipe says: `gh stack merge <n> --yes
  --merge-method <method>` (merges this one PR, since everything below
  it is already merged), or add the label / enable auto-merge and let the
  repository merge it. Then confirm `gh pr view <n> --json state` is
  `MERGED`.

After each merge:

1. If the recipe says something runs after merge (deploy, apply, release),
   check that it started and passed (`gh run list --commit <merge sha>`);
   if it failed, stop and tell the user before merging more.
2. `gh stack sync --prune`, so the next PR is rebased onto the base and
   retargeted. Its CI runs again; that is expected.
3. One line to the user: what merged, what is next.

When the stack is empty, report every merged PR in order, and anything the
recipe says is left to do by hand.

## Stop and ask

- A review needs a person (a required approval from someone who has not
  given it). Ask them, or tell the user, and keep waiting; never approve your
  own PR.
- A comment or failure needs a decision, or a fix would change the PR's
  scope.
- A PR in the stack was closed without merging, is a draft, or the stack
  diverged (`gh stack sync` aborts).
- The recipe and what the repository does disagree (the bot did not react
  the way the recipe says).
- Something would need more than the user's normal rights.

On "continue", pick up from the same PR.

## Never

- Merge with `--admin`, bypass a rule, or dismiss someone else's review.
- Force-push other than what `gh stack sync` / `gh stack push` do after a
  rebase (they use force-with-lease).
- Merge a PR from outside this stack, or more than the next one before the
  previous one's post-merge checks pass.

## Notes

- `gh stack merge` merges everything up to the given PR in one atomic step
  and uses the merge queue if the base has one; `--yes` skips its prompts.
  It checks only that the PRs are open and not drafts; GitHub enforces the
  rules and reports a refusal back.
- Keep `bd-go` in sync: it leaves merging to the user, or to this skill
  when the user runs it.
