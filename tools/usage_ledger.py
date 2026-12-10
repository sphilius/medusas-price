#!/usr/bin/env python3
"""Usage ledger: record each Claude Code session's token and time totals.

Purpose
-------
Cloud thread machines are wiped, and their session transcripts go with them.
This script runs as a Claude Code Stop hook (see .claude/settings.json) at
the end of every turn, reads only the METADATA of the session transcript
(usage counters, model names, timestamps, entry types; never message text),
and saves one JSON file per session in a ledger folder that outlives the
machine.

Modes
-----
  (no args)            Hook mode. Reads the hook's JSON from stdin.
  --backfill FILE...   Record sessions from transcript files (e.g. the
                       ~/.claude/projects/*/*.jsonl files on a PC).
  --report             Print a Markdown table of every session in the ledger.
  --dir PATH           Ledger folder to use (any mode).

Ledger folder, first match wins
-------------------------------
  1. --dir PATH, or env MEDUSA_USAGE_DIR
  2. /mnt/project-files/medusas-price/ops/usage/   (cloud project threads;
     this folder is shared and survives the machine)
  3. <repo>/ops/usage/                              (local PCs; gitignored)

Design notes
------------
* One file per session (<session_id>.json), not one shared file: many threads
  write to the shared folder at once, and a network mount gives "last write
  wins" on a shared file.
* Each run MERGES with the session's existing file, keyed by API request id,
  so a transcript that is partial (machine resumed from a cache) never erases
  totals already recorded, and no request is counted twice.
* If the transcript is not on disk (seen on some cloud machines), the hook
  still records turn count, timestamps and configured effort, and sets
  transcript_status to "missing" with token fields left null. It never
  invents token totals.
* Never blocks the session: every failure is swallowed, exit code is 0.

Standard library only. Works with Python 3.8+ on Linux, macOS and Windows.
"""

import argparse
import datetime as dt
import glob
import json
import os
import sys
import tempfile

SCHEMA = 1
IDLE_GAP_S = 300  # gaps longer than this are idle, not active time
CLOUD_DIR = "/mnt/project-files/medusas-price/ops/usage"
REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN_KEYS = ("input", "cache_write_5m", "cache_write_1h", "cache_read", "output")


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------
def now_iso():
    return dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")[:-4] + "Z"


def parse_ts(s):
    """ISO-8601 string -> aware datetime, or None."""
    if not s:
        return None
    try:
        return dt.datetime.fromisoformat(str(s).replace("Z", "+00:00"))
    except ValueError:
        return None


def ledger_dir(cli_dir=None):
    if cli_dir:
        return cli_dir
    if os.environ.get("MEDUSA_USAGE_DIR"):
        return os.environ["MEDUSA_USAGE_DIR"]
    if os.path.isdir("/mnt/project-files"):
        return CLOUD_DIR
    return os.path.join(REPO_ROOT, "ops", "usage")


def environment_kind():
    if os.environ.get("CLAUDE_CODE_REMOTE") == "true":
        return "cloud"
    return {"win32": "windows", "darwin": "mac"}.get(sys.platform, "linux")


def atomic_write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), suffix=".tmp")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1, sort_keys=True)
    os.replace(tmp, path)


def read_json(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


# --------------------------------------------------------------------------
# transcript parsing (metadata only)
# --------------------------------------------------------------------------
def is_human_prompt(entry):
    """True for a message the person typed, not a tool result or system note."""
    if entry.get("type") != "user" or entry.get("isSidechain") or entry.get("isMeta"):
        return False
    content = (entry.get("message") or {}).get("content")
    if isinstance(content, str):
        return not content.lstrip().startswith(("<local-command", "<command-name>", "<system-reminder>"))
    if isinstance(content, list):
        kinds = {c.get("type") for c in content if isinstance(c, dict)}
        return "tool_result" not in kinds and bool(kinds & {"text", "image"})
    return False


def scan_transcript(path, sidechain=False):
    """Yield ('req', id, record) / ('prompt', id, ts) / ('ts', None, ts)
    from one JSONL transcript. Reads counters and types only."""
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                e = json.loads(line)
            except ValueError:
                continue
            if not isinstance(e, dict):
                continue
            ts = e.get("timestamp")
            if ts:
                yield ("ts", None, ts)
            if e.get("type") == "assistant":
                msg = e.get("message") or {}
                usage = msg.get("usage")
                model = msg.get("model")
                if not usage or model == "<synthetic>":
                    continue
                rid = msg.get("id") or e.get("requestId") or e.get("uuid")
                cc = usage.get("cache_creation") or {}
                cw_total = usage.get("cache_creation_input_tokens") or 0
                cw_1h = cc.get("ephemeral_1h_input_tokens") or 0
                cw_5m = cc.get("ephemeral_5m_input_tokens")
                if cw_5m is None:
                    cw_5m = max(cw_total - cw_1h, 0)
                tools = sum(
                    1 for c in (msg.get("content") or [])
                    if isinstance(c, dict) and c.get("type") == "tool_use"
                )
                yield ("req", rid, {
                    "ts": ts,
                    "model": model,
                    "side": bool(sidechain or e.get("isSidechain")),
                    "input": usage.get("input_tokens") or 0,
                    "cache_write_5m": cw_5m,
                    "cache_write_1h": cw_1h,
                    "cache_read": usage.get("cache_read_input_tokens") or 0,
                    "output": usage.get("output_tokens") or 0,
                    "tools": tools,
                })
            elif is_human_prompt(e):
                yield ("prompt", e.get("uuid") or ts, ts)


def merge_request(old, new):
    """One API response is split over several transcript entries that repeat
    its usage; keep the largest counters and add up tool calls."""
    if not old:
        return new
    out = dict(old)
    for k in TOKEN_KEYS:
        out[k] = max(old.get(k) or 0, new.get(k) or 0)
    out["tools"] = (old.get("tools") or 0) + (new.get("tools") or 0)
    out["ts"] = old.get("ts") or new.get("ts")
    return out


def collect(transcript_path):
    """Return (requests, prompts, timestamps) for a transcript and any
    subagent transcripts stored beside it."""
    reqs, prompts, stamps = {}, {}, set()
    files = [(transcript_path, False)]
    stem = os.path.splitext(transcript_path)[0]
    for sub in sorted(glob.glob(os.path.join(stem, "subagents", "*.jsonl"))):
        files.append((sub, True))
    seen_in_this_scan = {}
    for path, side in files:
        for kind, key, val in scan_transcript(path, side):
            if kind == "ts":
                stamps.add(val)
            elif kind == "prompt":
                prompts[key] = val
            elif kind == "req":
                seen_in_this_scan[key] = merge_request(seen_in_this_scan.get(key), val)
    reqs.update(seen_in_this_scan)
    return reqs, prompts, stamps, len(files) - 1


# --------------------------------------------------------------------------
# summary
# --------------------------------------------------------------------------
def summarize(rec):
    reqs = rec.get("requests") or {}
    prompts = sorted(t for t in (rec.get("prompts") or {}).values() if t)
    stamps = sorted(
        d for d in (parse_ts(t) for t in rec.get("timestamps") or []) if d
    )
    s = {}
    if rec.get("transcript_status") == "missing" and not reqs:
        for k in TOKEN_KEYS + ("requests", "tool_calls", "subagent_requests"):
            s[k] = None
        s["models"] = {}
    else:
        for k in TOKEN_KEYS:
            s[k] = sum(r.get(k) or 0 for r in reqs.values())
        s["requests"] = len(reqs)
        s["subagent_requests"] = sum(1 for r in reqs.values() if r.get("side"))
        s["tool_calls"] = sum(r.get("tools") or 0 for r in reqs.values())
        models = {}
        for r in reqs.values():
            m = models.setdefault(r.get("model") or "unknown", {"requests": 0, "output": 0})
            m["requests"] += 1
            m["output"] += r.get("output") or 0
        s["models"] = models
        total_in = s["input"] + s["cache_write_5m"] + s["cache_write_1h"] + s["cache_read"]
        s["cache_hit_ratio"] = round(s["cache_read"] / total_in, 4) if total_in else None
    s["human_prompts"] = len(prompts) if prompts else None
    if stamps:
        s["first_ts"] = stamps[0].isoformat()
        s["last_ts"] = stamps[-1].isoformat()
        s["wall_minutes"] = round((stamps[-1] - stamps[0]).total_seconds() / 60, 1)
        active = sum(
            g for g in ((b - a).total_seconds() for a, b in zip(stamps, stamps[1:]))
            if g <= IDLE_GAP_S
        )
        s["active_minutes"] = round(active / 60, 1)
        # Autonomous episodes: each human prompt until the last event before
        # the next prompt (or the end).
        pts = [parse_ts(p) for p in prompts]
        pts = [p for p in pts if p]
        eps = []
        for i, p in enumerate(pts):
            nxt = pts[i + 1] if i + 1 < len(pts) else None
            last = max((t for t in stamps if t >= p and (nxt is None or t < nxt)), default=p)
            eps.append(round((last - p).total_seconds() / 60, 1))
        s["episode_minutes"] = eps
    else:
        s["wall_minutes"] = s["active_minutes"] = None
        s["episode_minutes"] = []
    return s


def update_ledger(session_id, transcript_path, folder, effort=None, event="Stop", cwd=None):
    path = os.path.join(folder, "%s.json" % session_id)
    rec = read_json(path) or {
        "schema": SCHEMA,
        "session_id": session_id,
        "created": now_iso(),
        "requests": {},
        "prompts": {},
        "timestamps": [],
        "hook_events": 0,
    }
    rec["environment"] = environment_kind()
    rec["project"] = os.path.basename(cwd or REPO_ROOT)
    if effort:
        rec["effort_configured"] = effort
    rec["hook_events"] = (rec.get("hook_events") or 0) + (1 if event else 0)
    if event == "Stop":  # one Stop per turn; SessionEnd is not a turn
        rec["turns"] = (rec.get("turns") or 0) + 1
    rec["last_event"] = event
    stamps = set(rec.get("timestamps") or [])

    if transcript_path and os.path.isfile(transcript_path):
        reqs, prompts, tstamps, n_sub = collect(transcript_path)
        old = rec.get("requests") or {}
        for k, v in reqs.items():
            # Keep the largest counters seen in any scan, so a partial
            # transcript can never lower what was already recorded.
            prev = old.get(k)
            if prev:
                v = dict(v)
                for c in TOKEN_KEYS + ("tools",):
                    v[c] = max(prev.get(c) or 0, v.get(c) or 0)
            old[k] = v
        rec["requests"] = old
        rec.setdefault("prompts", {}).update(prompts)
        stamps |= tstamps
        rec["subagent_transcripts"] = max(rec.get("subagent_transcripts") or 0, n_sub)
        rec["transcript_status"] = "read"
    else:
        # No transcript on disk: the hook firing is the only clock we have,
        # so each turn end becomes a timestamp. Token fields stay null.
        if event:
            stamps.add(now_iso())  # turn end or session end
        if not rec.get("requests"):
            rec["transcript_status"] = "missing"
            rec["transcript_path_given"] = bool(transcript_path)

    # Keep the timestamp list small: only what the time maths needs.
    rec["timestamps"] = sorted(stamps)
    rec["updated"] = now_iso()
    rec["summary"] = summarize(rec)
    atomic_write_json(path, rec)
    return rec


# --------------------------------------------------------------------------
# report
# --------------------------------------------------------------------------
def fmt(n):
    if n is None:
        return "UNKNOWN"
    if isinstance(n, float):
        return "%.1f" % n
    return "{:,}".format(n)


def report(folder):
    rows = []
    for p in sorted(glob.glob(os.path.join(folder, "*.json"))):
        r = read_json(p)
        if r and "summary" in r:
            rows.append(r)
    rows.sort(key=lambda r: r["summary"].get("first_ts") or "")
    cols = ["first_ts", "env", "models", "effort", "turns", "prompts", "requests", "tools",
            "input", "cache_w5m", "cache_w1h", "cache_read", "output", "hit%",
            "active_min", "wall_min", "transcript"]
    out = ["| " + " | ".join(cols) + " |", "|" + "---|" * len(cols)]
    tot = dict.fromkeys(TOKEN_KEYS, 0)
    for r in rows:
        s = r["summary"]
        hit = s.get("cache_hit_ratio")
        out.append("| " + " | ".join([
            (s.get("first_ts") or "")[:16],
            r.get("environment", ""),
            ", ".join(sorted(s.get("models") or {})) or "UNKNOWN",
            r.get("effort_configured") or "UNKNOWN",
            fmt(r.get("turns")),
            fmt(s.get("human_prompts")), fmt(s.get("requests")), fmt(s.get("tool_calls")),
            fmt(s.get("input")), fmt(s.get("cache_write_5m")), fmt(s.get("cache_write_1h")),
            fmt(s.get("cache_read")), fmt(s.get("output")),
            "UNKNOWN" if hit is None else "%.1f" % (hit * 100),
            fmt(s.get("active_minutes")), fmt(s.get("wall_minutes")),
            r.get("transcript_status", ""),
        ]) + " |")
        for k in TOKEN_KEYS:
            tot[k] += s.get(k) or 0
    out.append("")
    out.append("%d sessions. Totals [CALCULATED, sessions with transcripts only]: %s" % (
        len(rows), ", ".join("%s %s" % (k, fmt(v)) for k, v in tot.items())))
    print("\n".join(out))


# --------------------------------------------------------------------------
# entry points
# --------------------------------------------------------------------------
def hook_main(folder):
    raw = sys.stdin.read()
    payload = json.loads(raw) if raw.strip() else {}
    sid = payload.get("session_id") or os.environ.get("CLAUDE_CODE_SESSION_ID")
    if not sid:
        return
    update_ledger(
        sid,
        payload.get("transcript_path"),
        folder,
        effort=os.environ.get("CLAUDE_EFFORT"),
        event=payload.get("hook_event_name") or "Stop",
        cwd=payload.get("cwd"),
    )


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dir")
    ap.add_argument("--report", action="store_true")
    ap.add_argument("--backfill", nargs="+", metavar="FILE")
    args = ap.parse_args()
    folder = ledger_dir(args.dir)
    if args.report:
        report(folder)
    elif args.backfill:
        for f in args.backfill:
            sid = os.path.splitext(os.path.basename(f))[0]
            rec = update_ledger(sid, f, folder, event=None)
            print("%s  %s requests  %s output tokens" % (
                sid, fmt(rec["summary"].get("requests")), fmt(rec["summary"].get("output"))))
    else:
        try:
            hook_main(folder)
        except Exception:  # never block or break the session
            pass


if __name__ == "__main__":
    main()
