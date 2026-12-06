---
name: bd-status
description: Show where the beads (bd) parent issues stand, read from bd alone and fetched fresh every run — what is in progress, what closed recently, what has stalled with work left, and which unstarted parents could be picked up next because nothing blocks them. Read-only; worktrees, tmux sessions, and PRs are not looked at. The numbers come from a fixed script, never from ad-hoc counting. Trigger on "/bd-status", "進捗を確認して", "close していない親 issue", "次に何をやればいい", or when the user asks how their bd work is going.
---

# bd-status

Shows where the bd parent issues stand. A parent is an issue with no
`parent`; children are not listed, only counted per parent. bd is the only
source: worktrees, tmux sessions, and PRs are out of scope. Run it from the
repository or any of its worktrees.

## Run

```bash
python3 ~/.agents/skills/bd-status/scripts/status.py [--close-days N] [--stale-days N]
```

| Ask | Argument | Default |
|---|---|---|
| how far back to list closed parents | `--close-days N` | 7 |
| how long without a change counts as stalled | `--stale-days N` | 3 |

It reads `bd list` and `bd ready` and takes about two seconds.

For anything else asked in plain words ("子が全部 close の進行中の親",
"P1 の未着手", "先週 close したもの"), run the script with `--json` (plus
whichever arguments fit) and answer from that: it holds the in-progress,
closed, stalled, and ready parents with their dates (Japan time), priority,
and child counts, and `errors` says what could not be fetched. Filter, sort,
and count from it, and show the result in the same row form as the text.

Every number comes from the script. Do not query bd yourself for these
numbers, and do not count or fill in anything the output does not hold;
when a question needs data the script does not collect, say so. If the
script fails, show its error.

## Output

Show the script's output as it is. It leads with the conclusion (how many
parents are in progress, how many of them have stalled, how many closed
recently, and up to three parents to start next), then:

1. in progress: every in-progress parent, latest change first, with its
   creation date, last change (the parent's or any child's), children
   closed / all, and title,
2. closed in the last N days, latest first, with when it closed (from
   `closed_at`; marked when `updated_at` stood in for it),
3. reminders: in-progress parents unchanged for the stale days or more,
   those with some but not all children closed first, with days stalled
   and children left,
4. up to five unstarted parents that `bd ready` reports as unblocked,
   by priority. Being unblocked is the only reason they are listed.

An empty section says "なし". When `bd ready` could not be read, the output
says "取得失敗"; repeat that, and never present it as zero. Add nothing
beyond what the output says, unless the user asked a question it answers.

## Rules

- Read-only. Never close an issue, run `bd update` or `bd ready --claim`,
  merge, or delete a worktree, a tmux session, or a branch. When something
  looks worth doing, suggest it and wait for the user.
- Do not bring the names of non-public matters into the output or into
  anything written to an issue. Titles the user already masked are shown as
  they are; when a title gives such a name away, mask it in what you show.
- Do not touch changes in other worktrees without asking.
- Output in Japanese, conclusion first, no bold or other decoration.
