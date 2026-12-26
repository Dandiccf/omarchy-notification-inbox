const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const { groups } = vm.runInNewContext(fs.readFileSync("Model.js", "utf8") + "\n;({groups})")

const mail = { app: "Mail", source: "", ts: 1700000000, active: false, summary: "Review", body: "<img src='x'>", unread: true }
const rows = [
  { ...mail, key: "a", active: true },
  { ...mail, key: "b" },
  { ...mail, key: "c", unread: false, body: "Monday" },
  { ...mail, key: "d", urgency: 2 },
]

test("section and urgency boundaries, child identity and filters", () => {
  const view = groups(rows, "all", "", [])
  assert.equal(view.length, 3)
  assert.equal(view[1].items.length, 2)
  assert.equal(groups(rows, "all", "", [view[1].key])[3].key, "c")
  assert.equal(groups(rows, "active", "", []).length, 1)
  assert.equal(groups(rows, "unread", "Monday", []).length, 0)
  assert.equal(groups(rows, "all", "MONDAY", [])[0].key, "c")
  assert.equal(groups(rows, "all", "<img", []).length, 3)
})

test("message content is rendered only by plain text labels", () => {
  const source = fs.readFileSync("InboxView.qml", "utf8")
  assert.match(source, /component Label: Text \{\s*textFormat: Text.PlainText/)
  assert.doesNotMatch(source, /tooltipText:.*(?:row|modelData)/)
  assert.doesNotMatch(fs.readFileSync("Inbox.qml", "utf8"), /tooltipText:.*(?:row|summary|body)/)
})

test("interleaved senders share a stable stack with the newest unread preview", () => {
  const messages = [
    { ...mail, key: "recent", unread: false },
    { ...mail, key: "other", app: "Other" },
    { ...mail, key: "important" },
    { ...mail, key: "older" },
    { ...mail, key: "yesterday", ts: mail.ts - 86400 },
    { ...mail, key: "site", source: "example.org" },
  ]
  const view = groups(messages, "all", "", [])
  assert.equal(view.length, 4)
  assert.equal(view[0].row.key, "important")
  assert.equal(view[0].unread, 2)
  assert.equal(view[0].items.length, 3)
  const updated = groups([{ ...mail, key: "incoming" }, ...messages], "all", "", [view[0].key])
  assert.equal(updated[0].key, view[0].key)
  assert.equal(updated[0].unread, 3)
  assert.equal(updated[1].key, "incoming")
  assert.equal(updated[2].unread, 0)
  assert.equal(groups(messages, "unread", "", [])[1].items.length, 2)
  assert.equal(groups(messages, "all", "review", []).length, messages.length)
})

test("read receipts keep open details visible until collapsed in Unread", () => {
  const read = [{ ...mail, key: "opened", unread: false }]
  assert.equal(groups(read, "unread", "", ["opened"]).length, 1)
  assert.equal(groups(read, "unread", "", []).length, 0)
  assert.equal(groups(read, "all", "", []).length, 1)
})
