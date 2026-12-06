#!/usr/bin/env python3
"""Where the bd parent issues stand, read from bd alone.

Read-only: runs `bd list` and `bd ready` and changes nothing. Everything is
fetched again on every run; there is no cache. Run it from the repository
(or any of its worktrees).

  status.py [--close-days N] [--stale-days N] [--json]

A parent is an issue with no parent. Children are not listed, only counted.
All times are shown in Japan time; bd stores UTC.
"""

import argparse
import collections
import datetime as dt
import json
import subprocess
import sys
import zoneinfo

JST = zoneinfo.ZoneInfo("Asia/Tokyo")
READY_SHOWN = 5
NEXT_SHOWN = 3


def bd(args):
    """(parsed JSON list, None) from bd, or (None, error)."""
    p = subprocess.run(["bd"] + args, capture_output=True, text=True)
    start = p.stdout.find("[")
    if p.returncode != 0 or start < 0:
        return None, (p.stderr.strip() or p.stdout.strip())[:300]
    # bd mixes log lines and raw newlines into its output.
    return json.loads(p.stdout[start:], strict=False), None


def jst(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(JST)


def short(issue_id):
    return issue_id.rsplit("-", 1)[1]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--close-days", type=int, default=7, help="list parents closed in the last N days")
    ap.add_argument("--stale-days", type=int, default=3,
                    help="remind about in-progress parents that have not moved for N days or more")
    ap.add_argument("--json", action="store_true",
                    help="every section with all its fields, for questions the text does not answer")
    a = ap.parse_args()
    if a.close_days < 1 or a.stale_days < 1:
        ap.error("--close-days と --stale-days は 1 以上")

    now = dt.datetime.now(JST)
    # One after the other: run side by side, the two slow each other down.
    issues, list_error = bd(["list", "--json", "-n", "0", "--all"])
    if issues is None:
        sys.exit(f"bd list が失敗: {list_error}")

    ready, ready_error = bd(["ready", "--json", "-n", "0"])

    kids = collections.defaultdict(list)
    for i in issues:
        if i.get("parent"):
            kids[i["parent"]].append(i)
    parents = {i["id"]: i for i in issues if not i.get("parent")}

    def unit(i):
        ks = kids[i["id"]]
        closed_at = i.get("closed_at")
        return {
            "id": i["id"], "short": short(i["id"]), "title": i["title"], "status": i["status"],
            "priority": i.get("priority"), "created": jst(i["created_at"]),
            "updated": max([jst(i["updated_at"])] + [jst(k["updated_at"]) for k in ks]),
            "closed": jst(closed_at or i["updated_at"]) if i["status"] == "closed" else None,
            "closed_guessed": i["status"] == "closed" and not closed_at,
            "kids": len(ks), "kids_closed": sum(k["status"] == "closed" for k in ks),
        }

    units = [unit(i) for i in parents.values()]
    active = sorted((u for u in units if u["status"] == "in_progress"),
                    key=lambda u: u["updated"], reverse=True)
    closed = sorted((u for u in units if u["closed"] and now - u["closed"] < dt.timedelta(days=a.close_days)),
                    key=lambda u: u["closed"], reverse=True)
    for u in active:
        u["stale_days"] = (now - u["updated"]).days
    # Partly done first (some children closed, some not): closest to finished.
    stale = sorted((u for u in active if u["stale_days"] >= a.stale_days),
                   key=lambda u: (not (0 < u["kids_closed"] < u["kids"]), -u["stale_days"]))
    picks = None
    if ready is not None:
        # Ready means open and not blocked by a dependency, nothing more.
        candidates = [unit(parents[r["id"]]) for r in ready
                      if not r.get("parent") and r["id"] in parents and r.get("status") != "in_progress"]
        picks = sorted(candidates, key=lambda u: (u["priority"] if u["priority"] is not None else 99, u["created"]))

    if a.json:
        def js(u):
            out = dict(u)
            for k in ("created", "updated", "closed"):
                out[k] = out[k].isoformat() if out[k] else None
            return out
        json.dump({
            "fetched": now.isoformat(), "close_days": a.close_days, "stale_days": a.stale_days,
            "errors": {"ready": ready_error},
            "in_progress": [js(u) for u in active], "closed": [js(u) for u in closed],
            "stale": [js(u) for u in stale], "ready": None if picks is None else [js(u) for u in picks],
        }, sys.stdout, ensure_ascii=False, indent=1)
        print()
        return

    def children(u):
        return f"{u['kids_closed']}/{u['kids']}" if u["kids"] else "-"

    def priority(u):
        return f"P{u['priority']}" if u["priority"] is not None else "P-"

    def block(rows):
        print("\n".join(rows) if rows else "なし")

    # Conclusion first.
    print(f"取得時刻 {now:%Y-%m-%d %H:%M} (日本時間)。bd の親 issue (parent を持たない issue) だけを数えている")
    print()
    print(f"結論: 進行中 {len(active)} 件、うち {a.stale_days} 日以上動いていないもの {len(stale)} 件。"
          f"直近 {a.close_days} 日に close したもの {len(closed)} 件。")
    if picks is None:
        print("次に始めてよさそうな候補: bd ready が取れなかったので出せない")
    elif picks:
        print("次に始めてよさそうな候補 (依存がなく、優先度の高い順): "
              + "、".join(f"{u['short']} {u['title']}" for u in picks[:NEXT_SHOWN]))
    else:
        print("次に始めてよさそうな候補: なし (依存のない未着手の親がない)")

    print()
    print(f"1. 進行中: {len(active)} 件 (最終更新の新しい順。最終更新は親と子の中で一番新しい時刻)")
    print("   作成 | 最終更新 | issue | 子 close/全部 | 題名")
    block([" | ".join([u["created"].strftime("%m-%d"), u["updated"].strftime("%m-%d %H:%M"),
                       u["short"], children(u), u["title"]]) for u in active])

    print()
    print(f"2. 直近 {a.close_days} 日に close した親: {len(closed)} 件 (close 日時の新しい順)")
    if any(u["closed_guessed"] for u in closed):
        print("   * は closed_at が無く、updated_at を close 日時の代わりにしたもの")
    print("   close 日時 | issue | 題名")
    block([" | ".join([u["closed"].strftime("%m-%d %H:%M") + ("*" if u["closed_guessed"] else ""),
                       u["short"], u["title"]]) for u in closed])

    print()
    print(f"3. 残作業のリマインド: 進行中のまま {a.stale_days} 日以上動いていない親 {len(stale)} 件"
          " (子が一部だけ close のものが先、その中は停滞の長い順)")
    print("   停滞日数 | 残りの子 | issue | 題名")
    block([" | ".join([f"{u['stale_days']} 日", str(u["kids"] - u["kids_closed"]) if u["kids"] else "-",
                       u["short"], u["title"]]) for u in stale])

    print()
    if picks is None:
        print(f"4. 未着手のレコメンド: 取得失敗 (bd ready が失敗: {ready_error})。候補が無いという意味ではない")
    else:
        print(f"4. 未着手のレコメンド: 依存のない未着手の親 {len(picks)} 件のうち最大 {READY_SHOWN} 件"
              " (根拠は依存がないことだけ。優先度の高い順、同じなら古い順)")
        print("   優先度 | 作成 | issue | 題名")
        block([" | ".join([priority(u), u["created"].strftime("%m-%d"), u["short"], u["title"]])
               for u in picks[:READY_SHOWN]])


if __name__ == "__main__":
    main()
