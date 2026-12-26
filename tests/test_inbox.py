import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

from inbox import Store, DAY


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
        self.assertEqual([(r["key"], r["unread"]) for r in rows], [("new", False), ("old", True)])
        self.assertFalse(any(row["active"] for row in rows))
        self.assertEqual(rows[1]["body"], self.old["body"])
        self.assertEqual(len(self.store.update(dict(action="hide", keys=["h:new"]))["rows"]), 1)
        self.assertEqual(len(self.store.update(dict(action="undo"))["rows"]), 2)
        self.assertNotIn("img", self.store.path.read_text())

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
        self.assertEqual(self.store.update(dict(action="settings", limit=50))["copies"], 50)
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
