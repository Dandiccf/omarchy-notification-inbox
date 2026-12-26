"""One private state writer per Omarchy shell. JSON lines over local pipes."""
import fcntl
import json
import math
import os
from pathlib import Path
import re
import selectors
import subprocess
import sys
import tempfile
import time

KEY = re.compile(r"[A-Za-z0-9_-]{1,120}")
LUMI_REF = re.compile(r"[0-9a-f]{32}")
DAY = 86400


def lumi_ref(row):
    ref = row.get("lumiRef")
    if ref is None:
        try:
            args = json.loads(row.get("execArgv") or "")
        except (TypeError, ValueError, RecursionError):
            return None
        if not (isinstance(args, list) and len(args) == 3
                and args[:2] == ["lumi", "--open-message-ref"]):
            return None
        ref = args[2]
    return ref if isinstance(ref, str) and LUMI_REF.fullmatch(ref) else None


def timestamp(value):
    return type(value) in (float, int) and 0 < value < 1e11 and math.isfinite(value)


def clean(row, history):
    if not isinstance(row, dict) or row.get("transient"):
        return None
    key = row.get("key")
    if not isinstance(key, str) or not KEY.fullmatch(key) or not timestamp(row.get("ts")):
        return None
    if history and not timestamp(row.get("closed_ts")):
        return None
    item = {"key": key, "ts": row["ts"], "urgency": 2 if row.get("urgency") == 2 else 1}
    if history:
        item["closed_ts"] = row["closed_ts"]
    for field, limit in (("app", 256), ("source", 256), ("summary", 1024), ("body", 4096)):
        value = row.get(field, "")
        item[field] = value[:limit] if isinstance(value, str) else ""
    if item["summary"] == "Verification notification" and item["body"] == "[redacted]":
        item["app"] = item["source"] = ""
    elif ref := lumi_ref(row):
        item["lumiRef"] = ref
    return item


def screenshot(entry):
    # Read only the saved image path. Notification actions are never executed.
    if entry.get("app") != "omasnap" or not isinstance(entry.get("execArgv"), str):
        return None
    try:
        args = json.loads(entry["execArgv"])
        if not (isinstance(args, list) and len(args) == 2 and args[0] == "xdg-open"
                and isinstance(args[1], str)):
            return None
        path = Path(args[1])
        pictures = Path.home() / "Pictures"
        if (path.parent in (pictures, pictures / "Screenshots")
                and path.match("screenshot-*.png") and path.resolve(strict=True) == path
                and path.is_file()):
            return path.as_uri()
    except (OSError, ValueError, RuntimeError):
        pass
    return None


def load(path, limit):
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError("oversized file")
    return json.loads(data)


class Store:
    def __init__(self, source, directory):
        self.source = source
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        directory.chmod(0o700)
        self.lock = (directory / "lock").open("a")
        fcntl.flock(self.lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        self.path = directory / "state.json"
        self.native = {"live": {}, "history": {}}
        self.valid = set()
        self.missing = {}
        self.previous = None
        self.undo = []
        self.until = 0
        self.state = {"version": 1, "fullHeight": False, "since": 0, "archive": [], "read": [], "hidden": [], "days": 7, "limit": 500}
        if self.path.exists():
            data = load(self.path, 32_000_000)
            if data.get("version") != 1:
                raise ValueError("unsupported schema")
            for name in ("archive", "read", "hidden"):
                if isinstance(data.get(name), list):
                    self.state[name] = data[name][:1200]
            if timestamp(data.get("since")):
                self.state["since"] = data["since"]
            self.settings(data)

    def settings(self, values):
        if isinstance(values.get("fullHeight"), bool):
            self.state["fullHeight"] = values["fullHeight"]
        for name, options in (("days", (1, 3, 7, 14, 30)), ("limit", (50, 100, 250, 500))):
            if values.get(name) in options:
                self.state[name] = values[name]

    def refresh(self):
        for name in self.native:
            history = name == "history"
            try:
                raw = load(self.source / (name + ".json"), 8_000_000)
                if not isinstance(raw, list):
                    raise ValueError()
                rows = {}
                for entry in raw[:100]:
                    item = clean(entry, history)
                    if item and item["ts"] <= time.time() + 300:
                        if not history and type(entry.get("senderPid")) is int and entry["senderPid"] > 0:
                            item["senderPid"] = entry["senderPid"]
                        preview = screenshot(entry)
                        if preview:
                            item["screenshot"] = preview
                        rows.setdefault(item["key"], item)
                self.native[name] = rows
                self.valid.add(name)
            except (OSError, ValueError, RecursionError):
                self.valid.discard(name)

    def save(self):
        payload = json.dumps(self.state, separators=(",", ":"))
        if payload == self.previous:
            return
        with tempfile.NamedTemporaryFile(dir=self.path.parent, delete=False, mode="w") as stream:
            try:
                stream.write(payload)
                stream.flush()
                os.fsync(stream.fileno())
                os.replace(stream.name, self.path)
                self.previous = payload
            finally:
                Path(stream.name).unlink(missing_ok=True)

    def update(self, request):
        now = time.time()
        action = request.get("action")
        state = self.state
        if action in ("enable", "disable", "clear"):
            state["archive"] = []
            state["since"] = 0 if action == "disable" else now
        if action == "settings":
            # A smaller retention window can immediately destroy local copies.
            if request.get("confirmed") is True or not any(
                type(request.get(k)) is int and request[k] < state[k] for k in ("days", "limit")
            ):
                self.settings(request)
        history = self.native["history"]
        archive = {}
        if state["since"]:
            cutoff = now - state["days"] * DAY
            for raw in state["archive"] + list(history.values()):
                row = clean(raw, True)
                if row and cutoff <= row["ts"] <= now + 300 and state["since"] < row["closed_ts"] <= now + 300:
                    archive[row["key"]] = row
        ordered = sorted(archive.values(), key=lambda row: (row["ts"], row["key"]), reverse=True)
        state["archive"] = ordered[:state["limit"]]
        closed = {row["key"]: row for row in state["archive"]}
        closed.update(history)
        active = {k: v for k, v in self.native["live"].items() if k not in closed}
        rows = {**active, **closed}
        read = {key for key in state["read"] if isinstance(key, str)}
        hidden = {key.removeprefix("a:").removeprefix("h:") for key in state["hidden"] if isinstance(key, str)}
        # Keep metadata across a gap between the two independent native writes.
        if len(self.valid) == 2:
            for key in list(read | hidden):
                if key in rows:
                    continue
                self.missing.setdefault(key, now)
                if now - self.missing[key] > 60:
                    read.discard(key)
                    hidden.discard(key)
                    del self.missing[key]
            self.missing = {k: t for k, t in self.missing.items() if k not in rows}
        if action == "read":
            read.update(request["keys"])
        if action == "unread":
            read.difference_update(request["keys"])
        if action == "hide":
            pending = set(self.undo) if now < self.until else set()
            pending.update(k.removeprefix("a:").removeprefix("h:") for k in request["keys"])
            self.undo = list(pending)
            self.until = now + 10
            hidden.update(self.undo)
        if action == "undo" and now < self.until:
            hidden.difference_update(self.undo)
            self.until = 0
        state["read"] = sorted(read)[:1200]
        state["hidden"] = sorted(hidden)[:1200]
        self.save()
        visible = []
        for key, row in rows.items():
            if key not in hidden:
                visible.append(dict(row, active=key in active, unread=key not in read))
        visible.sort(key=lambda row: (row["active"], row["ts"], row["key"]), reverse=True)
        return dict(rows=visible, fullHeight=state["fullHeight"], error=len(self.valid) != 2, undo=len(self.undo) if now < self.until else 0,
                    enabled=bool(state["since"]), days=state["days"], limit=state["limit"],
                    copies=len(state["archive"]))


def copy_screenshot(row):
    if not row.get("screenshot"):
        return False
    try:
        path = Path.from_uri(row["screenshot"])
        if path.resolve(strict=True) != path or not path.is_file():
            return False
        with path.open("rb", buffering=0) as image:
            if image.read(8) != b"\x89PNG\r\n\x1a\n":
                return False
            image.seek(0)
            subprocess.run(["wl-copy", "--type", "image/png"], stdin=image, check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=4)
        return True
    except (ValueError, OSError, RuntimeError, subprocess.SubprocessError):
        return False


def quiet(value=None):
    command = ["omarchy-shell", "notifications"]
    command += ["setDnd", value] if value in ("on", "off") else ["isDnd"]
    try:
        answer = subprocess.check_output(command, timeout=3, stderr=subprocess.DEVNULL).strip()
        return answer.decode() if answer in (b"on", b"off") else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def main():
    os.umask(0o077)
    base = Path.home() / ".local/state"
    private = Path(os.environ.get("XDG_STATE_HOME") or base)
    store = Store(base / "omarchy/notifications", private / "omarchy-notification-inbox")
    selector = selectors.DefaultSelector()
    selector.register(sys.stdin, selectors.EVENT_READ)
    pending = b""
    last = None
    next_sync = next_dnd = 0
    dnd = ""
    while True:
        now = time.monotonic()
        wait = max(0, next_sync - now)
        if last and last.get("undo"):
            wait = min(wait, max(0, store.until - time.time()))
        if b"\n" not in pending and selector.select(wait):
            chunk = os.read(0, 131072)
            if not chunk:
                return
            pending += chunk
            if b"\n" not in pending:
                continue
        request = {}
        if b"\n" in pending:
            line, pending = pending.split(b"\n", 1)
            request = json.loads(line)
        now = time.monotonic()
        if now >= next_sync or request.get("action") in ("refresh", "open"):
            store.refresh()
            next_sync = now + 5
        if now >= next_dnd or request.get("action") in ("open", "quiet", "dnd"):
            dnd = quiet(request.get("value"))
            next_dnd = now + 30
        result = store.update(request)
        result["dnd"] = dnd
        if request.get("action") == "copyScreenshot":
            key = request.get("key")
            row = next((r for r in result["rows"] if r["key"] == key), {})
            print(json.dumps({"copyResult": {"key": key, "ok": copy_screenshot(row)}}), flush=True)
        if result != last:
            print(json.dumps(result, separators=(",", ":")), flush=True)
            last = result


if __name__ == "__main__":
    main()
