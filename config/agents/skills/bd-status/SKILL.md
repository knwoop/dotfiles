---
name: bd-status
description: List the progress of the beads (bd) parent issues that have a worktree (epics and single issues cut by bd-dev) as one table, fetched fresh every run from bd, git, and tmux — parents whose children are all closed, what moved recently and what has stalled, plus what could be cleaned up. PRs are left out unless asked for. Read-only. The numbers come from a fixed script, never from ad-hoc counting. Trigger on "/bd-status", "進捗を確認して", "worktree がある親 issue の一覧", "今日作った親 issue", "close していない親 issue", or when the user asks how their bd work is going.
---

# bd-status

Shows where every bd parent issue with a worktree stands. A parent is an
issue with no `parent`; it has a worktree when its `plan_worktree` or
`work_worktree` metadata (written by bd-dev and bd-go) points at a worktree
that exists. Run it from the repository or any of its worktrees.

## Run

```bash
python3 ~/.agents/skills/bd-status/scripts/status.py [--period ...] [--children] [--state ...] [--with-pr]
```

By default it reads only bd, git, and tmux and finishes in a second or two.
It does not look at GitHub, so it says nothing about PRs: not whether one
is open, approved, failing checks, or merged.

Map what the user asked to the arguments; the defaults cover "進捗を確認して".

| Ask | Argument | Default |
|---|---|---|
| period of creation: today / yesterday / last N days / all | `--period today`, `yesterday`, `<N>d`, `all` | `all` |
| parents only, or with their children | `--children` | parents only |
| state: not closed / closed / all | `--state open`, `closed`, `all` | `open` |
| PRs too (slow) | `--with-pr` | no PRs |

For example, "今日作った親 issue" is `--period today --state all`, and
"close していない親 issue" is the default.

Add `--with-pr` only when the user asks about PRs across their parents
("PR が open のもの", "check が落ちているもの", "merge できるもの"). It
fetches the user's PRs and the checks of every open one among the parents
shown, which takes 10 to 30 seconds; narrow it with `--period` when you can.
It adds a PR column and a first section for parents with an open PR.

When the question is about the PRs of one or a few issues (whether they can
be merged, why a check fails), do not run `--with-pr`. Take the issue's
short hash from the table and look at its PRs directly, read-only. Their
branch names start with `<repo>-<short>-`; GitHub search does not match a
branch prefix, so filter the list instead: `gh pr list --author @me --state
all --limit 1000 --json number,state,headRefName -q '.[] |
select(.headRefName | startswith("<repo>-<short>-"))'`. Then `gh pr view
<number>` and `gh pr checks <number>`.
The user can ask for anything else in plain words ("check が落ちている PR
だけ", "この epic の子も", "work worktree があるもの", "承認済みで merge
できるもの", "1 週間以上動いていない作業中の親"). When the table above does
not answer it, run the script with `--json` (plus whichever arguments narrow
the set) and answer from that: it holds every matching parent with its
dates (Japan time), status, worktrees, session, and children, and `errors`
says what could not be fetched. PRs (review, merge state, failing checks)
are in it only with `--with-pr`; `with_pr` says which. Filter, sort, group, and count from it, and show the result in the
same row form as the table.

Every number comes from the script, in either mode. Do not query bd, git,
tmux, or gh yourself for these numbers, and do not count or fill in anything
the output does not hold; when a question needs data the script does not
collect, say so. If the script fails, show its error.

## Output

Show the script's output as it is. It starts with when it was fetched, how
many parents matched, and whether PRs were fetched, then three sections,
each parent in the first one that fits, newest first:

1. every child is closed but the parent is not (candidates to close),
2. moved in the last 3 days (in bd: the parent or a child changed),
3. has not moved for 3 days or more.

With `--with-pr`, a section comes first for parents with an open PR
(approved, waiting for review, failing checks, and the most common failing
checks), and the others move down by one.

and ends with cleanup candidates: closed parents whose worktree is still
there, worktrees no issue points to, and open parents with a worktree but no
tmux session.

After it, add a few lines that lead with the conclusion (what needs the
user now), in Japanese, with no bold or other decoration. Without PRs, that
is parents to close, work that has stalled, and cleanup; say nothing about
PRs, reviews, checks, or merging, and say that PRs were not looked at. With
`--with-pr`, add failing checks and PRs ready to merge. When something could
not be fetched, the output says so ("取得失敗", "不明", "未取得"); repeat
that, and never present it as zero.

## Rules

- Read-only. Never close an issue, run `bd update`, merge, or delete a
  worktree, a tmux session, or a branch. When something looks worth doing,
  suggest it and wait for the user.
- Do not bring the names of non-public matters into the output or into
  anything written to an issue. Titles the user already masked are shown as
  they are; when a title gives such a name away, mask it in what you show.
- Do not touch changes in other worktrees without asking.
- Output in Japanese, conclusion first, no bold or other decoration.
