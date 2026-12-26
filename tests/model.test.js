const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const { groups, relativeAge, windowFor } = vm.runInNewContext(fs.readFileSync("Model.js", "utf8") + "\n;({groups, relativeAge, windowFor})")

test("timeline age switches at one minute, one hour and six hours", () => {
  for (const [seconds, key, value] of [
    [-1, undefined], [0, "justNow"], [59, "justNow"], [60, "minutesAgo", 1],
    [3599, "minutesAgo", 59], [3600, "hoursAgo", 1], [21599, "hoursAgo", 5],
    [21600, undefined],
  ]) {
    const age = relativeAge(1000, 1000 + seconds)
    assert.equal(age?.key, key)
    assert.equal(age?.value, value)
  }
})

const mail = { app: "Mail", source: "", ts: 1700000000, active: false, summary: "Review", body: "<img src='x'>", unread: true }
const rows = [
  { ...mail, key: "a", active: true },
  { ...mail, key: "b" },
  { ...mail, key: "c", unread: false, body: "Monday" },
  { ...mail, key: "d", urgency: 2 },
]

test("app mode section and urgency boundaries, child identity and filters", () => {
  const view = groups(rows, "all", "", [], "apps")
  assert.equal(view.length, 3)
  assert.equal(view[1].items.length, 2)
  assert.equal(groups(rows, "all", "", [view[1].key], "apps")[3].key, "c")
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
  const view = groups(messages, "all", "", [], "apps")
  assert.equal(view.length, 4)
  assert.equal(view[0].row.key, "important")
  assert.equal(view[0].unread, 2)
  assert.equal(view[0].items.length, 3)
  const updated = groups([{ ...mail, key: "incoming" }, ...messages], "all", "", [view[0].key], "apps")
  assert.equal(updated[0].key, view[0].key)
  assert.equal(updated[0].unread, 3)
  assert.equal(updated[1].key, "incoming")
  assert.equal(updated[2].unread, 0)
  assert.equal(groups(messages, "unread", "", [], "apps")[1].items.length, 2)
  assert.equal(groups(messages, "all", "review", []).length, messages.length)
})

test("read receipts keep open details visible until collapsed in Unread", () => {
  const read = [{ ...mail, key: "opened", unread: false }]
  assert.equal(groups(read, "unread", "", ["opened"]).length, 1)
  assert.equal(groups(read, "unread", "", []).length, 0)
  assert.equal(groups(read, "all", "", []).length, 1)
})

test("time merges active and history, stacking only consecutive visible messages", () => {
  const events = [
    { ...mail, key: "active", app: "Files", ts: mail.ts - 80, active: true },
    { ...mail, key: "first", unread: false },
    { ...mail, key: "second", ts: mail.ts - 10 },
    { ...mail, key: "extra", ts: mail.ts - 12 },
    { ...mail, key: "calendar", app: "Calendar", ts: mail.ts - 20 },
    { ...mail, key: "third", ts: mail.ts - 30 },
    { ...mail, key: "fourth", ts: mail.ts - 40 },
  ]
  const stacks = groups(events, "all", "", [])
  assert.deepEqual(Array.from(stacks, line => line.row.key), ["first", "calendar", "third", "fourth", "active"])
  assert.equal(stacks[0].unread, 2)
  assert.notEqual(stacks[0].key, stacks[2].key)
  const updated = groups([...events, { ...mail, key: "new", ts: mail.ts + 1 }], "all", "", [stacks[0].key])
  assert.equal(updated[0].key, stacks[0].key)
  assert.equal(updated[1].key, "new")
  assert.equal(updated[5].items.length, 1)
  assert.equal(groups(events, "all", "review", [], "apps")[0].key, "first")
  assert.equal(groups(events, "all", "", [], "apps")[1].items.length, 5)
})

test("activation matches active senders and named windows without guessing between applications", () => {
  const editor = {class:"orca-ide", pid:42, focusHistoryID:1}
  const mail = {class:"org.example.Mail", pid:43}
  const row = {app:"Orca", senderPid:43}
  assert.equal(windowFor({...row, active:true}, [editor, mail]), mail)
  assert.equal(windowFor(row, [editor, mail]), editor)
  assert.equal(windowFor(row, [editor, {class:"orca-other"}]), null)
  assert.equal(windowFor({app:"Mail"}, [editor, mail]), mail)
  assert.equal(windowFor({app:"Orca", source:"Unknown"}, [editor]), null)
  assert.equal(windowFor(row, [{...editor, focusHistoryID:4}, editor]), editor)
})

test("a third arrival retains open details and runs span at most half an hour", () => {
  const events = [0, 30, 1800, 1801].map((age, i) => ({...mail, key:String(i), ts: new Date(2026,1,1,12).getTime()/1000-age}))
  assert.equal(groups(events.slice(1,3), "all", "", []).length, 2)
  const view = groups(events, "all", "", ["1"])
  assert.equal(view[0].items.length, 3)
  assert.equal(view[2].key, "1")
  assert.equal(view[4].key, "3")
})
