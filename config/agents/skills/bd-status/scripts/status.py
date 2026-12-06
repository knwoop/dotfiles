#!/usr/bin/env python3
"""Progress of the bd parent issues that have a worktree, as one table.

Read-only: runs bd list, git worktree list and tmux ls (and gh with
--with-pr), and changes nothing. Everything is fetched again on every run;
there is no cache. Run it from the repository (or any of its worktrees).

  status.py [--period all|today|yesterday|<N>d] [--children]
            [--state open|closed|all] [--with-pr] [--json]

PRs are not fetched unless --with-pr is given: asking GitHub about every
open PR is what makes a run slow.

All times are shown in Japan time; bd stores UTC.
"""

import argparse
import collections
import concurrent.futures
import datetime as dt
import json
import os
import subprocess
import sys
import time
import zoneinfo

JST = zoneinfo.ZoneInfo("Asia/Tokyo")
STATUS = {"open": "未着手", "in_progress": "作業中", "blocked": "停止中", "closed": "close"}
CHECK_FAILED = {"FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE"}
CHECK_PENDING = {"", "PENDING", "IN_PROGRESS", "QUEUED", "WAITING", "REQUESTED", "EXPECTED"}
PR_LIMIT = 300
RECENT_DAYS = 3


def run(args):
    p = subprocess.run(args, capture_output=True, text=True)
    return p.returncode, p.stdout, p.stderr


def gh(args):
    """gh with retries: GitHub answers 502 now and then. None when it never worked."""
    err = ""
    for wait in (0, 1, 2, 4):  # the first try and three retries
        time.sleep(wait)
        code, out, err = run(["gh"] + args)
        if code == 0:
            return json.loads(out)
    print(f"gh {' '.join(args[:2])} が失敗: {err.strip()[:200]}", file=sys.stderr)
    return None


def jst(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(JST)


def load_issues():
    code, out, err = run(["bd", "list", "--json", "-n", "0", "--all"])
    start = out.find("[")
    if code != 0 or start < 0:
        sys.exit(f"bd list が失敗: {err.strip()[:300]}")
    # bd mixes log lines and raw newlines into its output.
    return json.loads(out[start:], strict=False)


def repo_root():
    code, out, _ = run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"])
    if code != 0:
        sys.exit("git リポジトリの中で実行してください")
    return os.path.dirname(out.strip())


def worktrees():
    code, out, _ = run(["git", "worktree", "list", "--porcelain"])
    return {line[9:] for line in out.splitlines()
            if line.startswith("worktree ") and os.path.isdir(line[9:])}


def sessions():
    """Session names, or None when tmux could not be asked."""
    code, out, err = run(["tmux", "ls", "-F", "#{session_name}"])
    if code != 0:
        return set() if "no server running" in err or "error connecting" in err else None
    return set(out.split())


def checks(pr):
    """Latest result per check: (failed names, pending count)."""
    latest = {}
    for c in pr.get("statusCheckRollup") or []:
        name = c.get("name") or c.get("context") or "?"
        key = (c.get("workflowName") or "", name)
        when = c.get("startedAt") or c.get("createdAt") or ""
        if key not in latest or when >= latest[key][0]:
            latest[key] = (when, name, (c.get("conclusion") or c.get("state") or "").upper())
    failed = [name for _, name, v in latest.values() if v in CHECK_FAILED]
    pending = sum(1 for _, _, v in latest.values() if v in CHECK_PENDING)
    return failed, pending


def load_prs(wanted):
    """(PRs, error): the user's PRs; the open ones wanted(headRefName) picks carry their checks."""
    fields = ["--json", "number,state,headRefName,updatedAt,reviewDecision,mergeStateStatus,isDraft"]
    recent = gh(["pr", "list", "--author", "@me", "--state", "all", "--limit", str(PR_LIMIT)] + fields)
    # Open PRs separately and without a practical limit: an old PR still open
    # falls outside the newest PR_LIMIT.
    opened = gh(["pr", "list", "--author", "@me", "--state", "open", "--limit", "1000"] + fields)
    if recent is None or opened is None:
        return None, "PR 一覧が取れなかった"
    prs = opened + [p for p in recent if p["state"] != "OPEN"]

    def view(pr):
        got = gh(["pr", "view", str(pr["number"]), "--json",
                  "statusCheckRollup,reviewDecision,mergeStateStatus"])
        if got is None:
            pr["checks"] = None
        else:
            pr.update(got)
            pr["checks"] = checks(got)
        return pr

    opened = [p for p in prs if p["state"] == "OPEN" and wanted(p["headRefName"])]
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        list(pool.map(view, opened))
    return prs, None


def in_period(created, period, today):
    d = created.date()
    if period == "all":
        return True
    if period == "today":
        return d == today
    if period == "yesterday":
        return d == today - dt.timedelta(days=1)
    return d > today - dt.timedelta(days=int(period[:-1]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--period", default="all", help="all, today, yesterday, or <N>d")
    ap.add_argument("--children", action="store_true", help="list each parent's children")
    ap.add_argument("--state", default="open", choices=["open", "closed", "all"])
    ap.add_argument("--with-pr", action="store_true",
                    help="also fetch the user's PRs and the checks of the open ones (slow)")
    ap.add_argument("--json", action="store_true",
                    help="every matching parent with all its fields, for questions the table does not answer")
    a = ap.parse_args()
    if a.period not in ("all", "today", "yesterday") and not (
            a.period.endswith("d") and a.period[:-1].isdigit()):
        ap.error("--period は all / today / yesterday / <N>d")

    now = dt.datetime.now(JST)
    issues = load_issues()
    root = repo_root()
    repo = os.path.basename(root)
    trees = worktrees()
    live = sessions()
    today = now.date()

    children = collections.defaultdict(list)
    for i in issues:
        if i.get("parent"):
            children[i["parent"]].append(i)

    referenced = set()
    units = []
    for i in issues:
        meta = i.get("metadata") or {}
        paths = {k: os.path.join(root, meta[k]) for k in ("plan_worktree", "work_worktree") if meta.get(k)}
        referenced |= set(paths.values())
        if i.get("parent"):
            continue
        have = [k.split("_")[0] for k, p in paths.items() if p in trees]
        if not have:
            continue
        prefix, short = i["id"].rsplit("-", 1)
        kids = children[i["id"]]
        units.append({
            "issue": i, "short": short, "branch": f"{prefix}-{short}-", "kids": kids, "prs": [],
            "worktree": "+".join(have), "created": jst(i["created_at"]),
            "updated": max([jst(i["updated_at"])] + [jst(c["updated_at"]) for c in kids]),
            "session": None if live is None else any(s.startswith(f"{repo}/{short}-") for s in live),
        })

    shown = [u for u in units
             if in_period(u["created"], a.period, today)
             and (a.state == "all" or (u["issue"]["status"] == "closed") == (a.state == "closed"))]
    shown.sort(key=lambda u: u["created"], reverse=True)

    prs, pr_error = None, None
    if a.with_pr:
        # Checks only for the open PRs of the parents shown.
        prs, pr_error = load_prs(lambda head: any(head.startswith(u["branch"]) for u in shown))
        for u in shown:
            u["prs"] = [] if prs is None else [p for p in prs if p["headRefName"].startswith(u["branch"])]
            u["updated"] = max([u["updated"]] + [jst(p["updatedAt"]) for p in u["prs"]])

    if a.json:
        def pr_json(p):
            out = {k: p.get(k) for k in ("number", "state", "headRefName", "isDraft", "reviewDecision", "mergeStateStatus")}
            out["updated"] = jst(p["updatedAt"]).isoformat()
            if p["state"] == "OPEN":
                out["checks_failed"] = None if p.get("checks") is None else sorted(set(p["checks"][0]))
                out["checks_pending"] = None if p.get("checks") is None else p["checks"][1]
            return out

        def parent_json(u):
            out = {
                "id": u["issue"]["id"], "short": u["short"], "title": u["issue"]["title"],
                "status": u["issue"]["status"], "type": u["issue"].get("issue_type"),
                "created": u["created"].isoformat(), "updated": u["updated"].isoformat(),
                "worktree": u["worktree"], "session": u["session"],
                "children": [{"id": c["id"], "short": c["id"].rsplit("-", 1)[1], "title": c["title"],
                              "status": c["status"], "updated": jst(c["updated_at"]).isoformat()}
                             for c in sorted(u["kids"], key=lambda c: c["created_at"])],
            }
            if a.with_pr:
                out["prs"] = None if prs is None else [pr_json(p) for p in u["prs"]]
            return out

        out = {"fetched": now.isoformat(), "repo": repo, "with_pr": a.with_pr,
               "errors": {"tmux": None if live is not None else "tmux のセッション一覧が取れなかった"}}
        if a.with_pr:
            out["errors"]["prs"] = pr_error
            out["pr_limit"] = PR_LIMIT
        out["parents"] = [parent_json(u) for u in shown]
        json.dump(out, sys.stdout, ensure_ascii=False, indent=1)
        print()
        return

    def pr_cell(u):
        if prs is None:
            return "取得失敗"
        return f"{sum(p['state'] == 'OPEN' for p in u['prs'])}/{sum(p['state'] == 'MERGED' for p in u['prs'])}"

    def row(u):
        kids = u["kids"]
        done = sum(c["status"] == "closed" for c in kids)
        session = "不明" if u["session"] is None else ("あり" if u["session"] else "なし")
        cells = [
            u["created"].strftime("%m-%d"), u["updated"].strftime("%m-%d %H:%M"), u["short"],
            STATUS.get(u["issue"]["status"], u["issue"]["status"]), u["worktree"],
            f"{done}/{len(kids)}" if kids else "-",
        ]
        if a.with_pr:
            cells.append(pr_cell(u))
        return " | ".join(cells + [session, u["issue"]["title"]])

    def pr_detail(p):
        review = {"APPROVED": "承認済み", "CHANGES_REQUESTED": "修正依頼"}.get(p.get("reviewDecision"), "承認待ち")
        parts = [f"#{p['number']}", "draft" if p.get("isDraft") else review]
        if p.get("checks") is None:
            parts.append("check 取得失敗")
        elif p["checks"][0]:
            parts.append("check 失敗: " + ", ".join(sorted(set(p["checks"][0]))[:3]))
        elif p["checks"][1]:
            parts.append("check 実行中")
        if p.get("mergeStateStatus") == "DIRTY":
            parts.append("conflict")
        return " ".join(parts)

    def lines(group):
        out = []
        for u in group:
            out.append(row(u))
            for p in u["prs"]:
                if p["state"] == "OPEN":
                    out.append("    " + pr_detail(p))
            if a.children:
                for c in sorted(u["kids"], key=lambda c: c["created_at"]):
                    out.append(f"    └ {c['id'].rsplit('-', 1)[1]} {STATUS.get(c['status'], c['status'])} {c['title']}")
        return out or ["(なし)"]

    # Each unit lands in the first section it fits. Without PRs there is no
    # "a PR is open" section: nothing in bd says whether a PR is open.
    sections = {"pr": [], "done": [], "recent": [], "idle": []}
    for u in shown:
        if any(p["state"] == "OPEN" for p in u["prs"]):
            sections["pr"].append(u)
        elif u["kids"] and all(c["status"] == "closed" for c in u["kids"]) and u["issue"]["status"] != "closed":
            sections["done"].append(u)
        elif now - u["updated"] < dt.timedelta(days=RECENT_DAYS):
            sections["recent"].append(u)
        else:
            sections["idle"].append(u)

    period = {"all": "全期間", "today": "今日作成", "yesterday": "昨日作成"}.get(a.period, f"直近 {a.period[:-1]} 日に作成")
    state = {"open": "未完了", "closed": "close 済み", "all": "全状態"}[a.state]
    print(f"取得時刻 {now:%Y-%m-%d %H:%M} (日本時間)  {repo}")
    print(f"対象: worktree がある親 issue、{period}、{state}。{len(shown)} 件 (worktree がある親は全部で {len(units)} 件)")
    if not a.with_pr:
        print("PR: 未取得 (--with-pr で取る)。PR の列、「PR が open」の区分、check の集計は出していない。PR が無いという意味ではない")
    elif pr_error:
        print(f"PR: {pr_error}。PR の列は「取得失敗」で、0 件という意味ではない")
    else:
        print(f"PR: open は自分の PR を全部、merged は自分の PR の新しい {PR_LIMIT} 件から数えた。それより古い merged は数に入らない")
    if live is None:
        print("tmux: セッション一覧が取れなかった")
    if a.with_pr:
        print("最終更新は親・子・PR の中で一番新しい時刻。bd の一斉更新 (10/13 12:3x など) で動いて見えるものがあるので目安")
    else:
        print("最終更新は親と子の中で一番新しい時刻 (PR の更新は含まない)。bd の一斉更新 (10/13 12:3x など) で動いて見えるものがあるので目安")
    print()
    print("列: 作成 | 最終更新 | issue | 状態 | worktree | 子 close/全部 | "
          + ("PR open/merged | " if a.with_pr else "") + "session | 題名")

    opened = [p for u in sections["pr"] for p in u["prs"] if p["state"] == "OPEN"]
    failed = collections.Counter(n for p in opened if p.get("checks") for n in set(p["checks"][0]))
    drafts = sum(bool(p.get("isDraft")) for p in opened)
    approved = sum(p.get("reviewDecision") == "APPROVED" and not p.get("isDraft") for p in opened)
    broken = sum(bool(p.get("checks") and p["checks"][0]) for p in opened)
    unknown = sum(p.get("checks") is None for p in opened)
    n = 0
    if a.with_pr:
        n += 1
        print()
    if a.with_pr and pr_error:
        print("1. PR が open: 取得失敗 (PR が取れなかったので、ここが空でも PR が無いとは限らない)")
    elif a.with_pr:
        print(f"1. PR が open: {len(sections['pr'])} 件 (PR {len(opened)} 本。承認済み {approved}、承認待ち {len(opened) - approved - drafts}、draft {drafts}、check 失敗 {broken}"
              + (f"、check 取得失敗 {unknown}" if unknown else "") + ")")
    if failed:
        print("   失敗の多い check: " + ", ".join(f"{name} {c}" for name, c in failed.most_common(5)))
    if a.with_pr:
        print("\n".join(lines(sections["pr"])))
    for key, title in (("done", "子がすべて close で親だけ残っている (close の候補)"),
                       ("recent", f"直近 {RECENT_DAYS} 日に動いた"),
                       ("idle", f"{RECENT_DAYS} 日以上動いていない")):
        n += 1
        print()
        print(f"{n}. {title}: {len(sections[key])} 件")
        print("\n".join(lines(sections[key])))

    # Cleanup candidates look at every unit, whatever the filters.
    closed = [u for u in units if u["issue"]["status"] == "closed"]
    stray = sorted(trees - referenced - {root})
    in_repo = [p for p in stray if p.startswith(os.path.join(root, ".worktree") + os.sep)]
    lonely = [u for u in units if u["issue"]["status"] != "closed" and u["session"] is False]
    print()
    print("掃除の対象 (提案のみ。消すかどうかは人が決める)")
    print(f"- close 済みなのに worktree が残っている: {len(closed)} 件")
    for u in sorted(closed, key=lambda u: u["created"], reverse=True):
        print(f"    {u['short']} {u['worktree']} {u['issue']['title']}")
    print(f"- どの issue にも対応しない worktree: {len(stray)} 件 (.worktree/ の下 {len(in_repo)}、それ以外 {len(stray) - len(in_repo)})")
    if live is None:
        print("- worktree があるのに tmux セッションがない: 不明 (tmux が取れなかった)")
    else:
        print(f"- worktree があるのに tmux セッションがない (未完了のもの): {len(lonely)} 件")
        for u in sorted(lonely, key=lambda u: u["created"], reverse=True):
            print(f"    {u['short']} {u['worktree']} {u['issue']['title']}")


if __name__ == "__main__":
    main()
