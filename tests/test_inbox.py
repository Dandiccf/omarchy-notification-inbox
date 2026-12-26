import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

from inbox import Store, DAY, clean, copy_screenshot


class InboxTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.private = self.root / "private"
        self.store = Store(self.root, self.private)
        self.addCleanup(lambda: self.store.lock.close())
        self.now = time.time()
        self.old = {"key": "old", "ts": self.now - 200, "body": "<img src='https://invalid'>"}
        self.new = {"key": "new", "ts": self.now - 100}
        self.files([], [])

    def files(self, live, history):
        for name, rows in (("live", live), ("history", history)):
            temp = self.root / "temp"
            temp.write_text(json.dumps(rows))
            temp.replace(self.root / (name + ".json"))
        self.store.refresh()

    def test_lumi_live_and_archive(self):
        self.store.update(dict(action="enable"))
        refs = ["a" * 32, "b" * 32]
        mails = [dict(self.new, key=str(i), app="Lumi", summary="Same",
                      execArgv=json.dumps(["lumi", "--open-message-ref", ref]))
                 for i, ref in enumerate(refs)]
        self.files(mails, [])
        self.assertEqual(sorted(r["lumiRef"] for r in self.store.update({})["rows"]), refs)
        self.files([], [dict(r, closed_ts=time.time()) for r in mails])
        self.store.update(dict(action="read", keys=["0"]))
        self.assertNotIn("execArgv", self.store.path.read_text())
        self.files([], [])
        self.store.lock.close()
        with patch("inbox.time.time", return_value=self.now + 2 * DAY):
            self.store = Store(self.root, self.private)
            rows = self.store.update({})["rows"]
            self.assertEqual({r["key"]: (r["lumiRef"], r["unread"]) for r in rows},
                             {"0": (refs[0], False), "1": (refs[1], True)})

    def test_lumi_invalid_or_redacted(self):
        ref = "0123456789abcdef" * 2
        args = ["lumi", "--open-message-ref", ref]
        for bad in (ref.upper(), ref + "\n", ref[:-1], 42, [ref], None):
            self.assertNotIn("lumiRef", clean(dict(self.new, lumiRef=bad), False))
            self.assertNotIn("lumiRef", clean(dict(self.new, execArgv=json.dumps(args[:2] + [bad])), False))
        for bad in (["other", *args[1:]], ["lumi", "--other", ref], args[:2], args + ["x"], {}, None):
            self.assertNotIn("lumiRef", clean(dict(self.new, execArgv=json.dumps(bad)), False))
        for raw in ("{", args, 123, "[" * 2000):
            self.assertNotIn("lumiRef", clean(dict(self.new, execArgv=raw), False))
        redacted = dict(self.new, summary="Verification notification", body="[redacted]",
                        lumiRef=ref, execArgv=json.dumps(args))
        self.assertNotIn("lumiRef", clean(redacted, False))

    def test_clipboard_receives_png_from_first_byte(self):
        image = self.root / "example.png"
        png = (Path(__file__).parents[1] / "docs/example.png").read_bytes()
        image.write_bytes(png)
        row = dict(screenshot=image.as_uri())

        def check_copy(command, stdin, **kwargs):
            self.assertEqual(command, ["wl-copy", "--type", "image/png"])
            self.assertEqual(stdin.read(), png)

        with patch("inbox.subprocess.run", side_effect=check_copy) as run:
            self.assertTrue(copy_screenshot(row))
            image.write_bytes(b"not an image")
            self.assertFalse(copy_screenshot(row))
            image.unlink()
            self.assertFalse(copy_screenshot(row))
            run.assert_called_once()

    def test_screenshot_is_local_and_never_archived(self):
        folder = self.root / "Pictures" / "Screenshots"
        folder.mkdir(parents=True)
        image = folder / "screenshot-test #1.png"
        image.touch()
        link = folder / "screenshot-link.png"
        link.symlink_to(image)
        self.store.update(dict(action="enable"))
        def message(path, command="xdg-open"):
            return dict(self.new, app="omasnap", closed_ts=time.time(),
                        execArgv=json.dumps([command, str(path)]))
        with patch.object(Path, "home", return_value=self.root):
            self.files([], [message(image)])
            self.assertEqual(self.store.update({})["rows"][0]["screenshot"], image.as_uri())
            self.assertNotIn("screenshot", self.store.state["archive"][0])
            for row in (message(link), message(image, "other"), message(self.root / "screenshot-test.png"),
                        dict(message(image), app="other"), dict(message(image), execArgv="bad")):
                self.files([], [row])
                self.assertNotIn("screenshot", self.store.update({})["rows"][0])

    def test_panel_height_survives_restart(self):
        self.assertFalse(self.store.update({})["fullHeight"])
        self.store.update(dict(action="settings", fullHeight=True))
        self.store.lock.close()
        self.store = Store(self.root, self.private)
        self.assertTrue(self.store.update({})["fullHeight"])
        self.assertFalse(self.store.update(dict(action="settings", fullHeight=False))["fullHeight"])

    def test_transition(self):
        self.files([self.old, self.new], [])
        self.store.update(dict(action="read", keys=["new"]))
        self.store.update(dict(action="hide", keys=["a:old"]))
        self.files([], [])
        self.store.update({})
        self.files([self.old], [dict(row, closed_ts=self.now) for row in (self.old, self.new)])
        rows = self.store.update({})["rows"]
        self.assertEqual([(r["key"], r["unread"]) for r in rows], [("new", False)])
        self.assertFalse(any(row["active"] for row in rows))
        self.assertEqual(self.store.update(dict(action="unread", keys=["new"]))["rows"][0]["unread"], True)
        self.assertEqual(len(self.store.update(dict(action="hide", keys=["new"]))["rows"]), 0)
        self.assertEqual(len(self.store.update(dict(action="undo"))["rows"]), 2)
        self.assertNotIn("img", self.store.path.read_text())

    def test_hide_batch_expiry_and_migration(self):
        self.files([self.old, self.new], [])
        self.store.state["hidden"] = ["a:old"]
        self.assertEqual([r["key"] for r in self.store.update({})["rows"]], ["new"])
        self.store.state["hidden"] = []
        self.store.update(dict(action="hide", keys=["old"]))
        self.assertEqual(self.store.update(dict(action="hide", keys=["new"]))["undo"], 2)
        self.assertEqual(len(self.store.update(dict(action="undo"))["rows"]), 2)
        self.store.update(dict(action="hide", keys=["old"]))
        with patch("inbox.time.time", return_value=self.now+12):
            self.assertEqual(len(self.store.update(dict(action="undo"))["rows"]), 1)

    def test_retention_reduction_requires_confirmation(self):
        self.assertEqual(self.store.update(dict(action="settings", days=1))["days"], 7)
        self.assertEqual(self.store.update(dict(action="settings", days=1, confirmed=True))["days"], 1)

    def test_archive(self):
        self.store.update(dict(action="enable"))
        rows = [dict(self.old, key=str(i), ts=self.now-i, closed_ts=self.now+1,
                     rawBody="secret", image="secret", execArgv="secret") for i in range(600)]
        for start in range(0, 600, 100):
            self.files([], rows[start:start+100])
            self.store.update({})
        self.assertEqual(self.store.update({})["copies"], 500)
        self.assertNotIn("secret", self.store.path.read_text())
        self.assertEqual(self.store.path.stat().st_mode & 0o777, 0o600)
        self.store.lock.close()
        self.store = Store(self.root, self.private)
        self.assertEqual(self.store.update(dict(action="settings", limit=50))["copies"], 500)
        self.assertEqual(self.store.update(dict(action="settings", limit=50, confirmed=True))["copies"], 50)
        with patch("time.time", return_value=self.now + 8 * DAY):
            self.assertEqual(self.store.update({})["copies"], 0)

    def test_clear_and_corruption(self):
        self.store.update(dict(action="enable"))
        row = dict(self.old, closed_ts=time.time(), image="discard")
        self.files([], [row, None, dict(row, key="x", transient=True)])
        self.assertEqual(self.store.update({})["copies"], 1)
        self.store.update(dict(action="clear"))
        self.assertEqual(self.store.update({})["copies"], 0)
        (self.root / "history.json").write_text("[")
        self.store.refresh()
        result = self.store.update({})
        self.assertTrue(result["error"])
        self.assertEqual(len(result["rows"]), 1)
        self.assertFalse(self.store.update(dict(action="disable"))["enabled"])
