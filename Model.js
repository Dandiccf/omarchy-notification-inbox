// Match only open windows. A process ID is meaningful only on a live
// notification. Never run commands or follow links from the history file.
function windowFor(row, windows) {
  function recent(matches) {
    return matches.reduce((best, w) => !best || (w.focusHistoryID ?? Infinity) < (best.focusHistoryID ?? Infinity) ? w : best, null)
  }
  if (row.active && row.senderPid > 0) {
    const sender = recent(windows.filter(w => w.pid === row.senderPid))
    if (sender) return sender
  }
  const name = (row.source || row.app).trim().toLowerCase()
  if (!name) return null
  const cls = w => (w.class || "").toLowerCase()
  const exact = recent(windows.filter(w => cls(w) === name))
  if (exact || name.length < 4) return exact
  const matches = windows.filter(w => {
    const id = cls(w)
    return id.startsWith(name + "-") || id.endsWith("." + name)
      || id.startsWith("chrome-" + name + "__")
  })
  // Different applications may share a prefix. Never guess between them.
  return new Set(matches.map(cls)).size === 1 ? recent(matches) : null
}

// A stack's age is the age of its latest arrival.
function relativeAge(timestamp, now) {
  const minutes = Math.floor((now - timestamp) / 60)
  if (minutes < 0 || minutes >= 360) return null
  if (!minutes) return {key: "justNow"}
  if (minutes < 60) return {key: "minutesAgo", value: minutes}
  return {key: "hoursAgo", value: Math.floor(minutes / 60)}
}

// Omarchy supplies active rows before history. Merge both by arrival time
// for the timeline, keeping the source order for equal timestamps.
function groups(rows, filter, search, opened, mode = "time") {
  const sections = []
  const bySource = new Map()
  const query = search.trim().toLocaleLowerCase()
  const byApp = mode === "apps" && !query
  const ordered = byApp ? rows : rows.slice().sort((a, b) => b.ts - a.ts)
  for (const row of ordered) {
    if (filter === "active" && !row.active) continue
    // Opening details marks a message read. Keep it on screen until closed.
    if (filter === "unread" && !row.unread && !opened.includes(row.key)) continue
    if (query && ![row.app, row.source, row.summary, row.body].some(s => s.toLocaleLowerCase().includes(query))) continue

    const app = row.app.trim()
    const source = row.source.trim()
    const day = new Date(row.ts * 1000).toDateString()
    const canGroup = !query && (app || source) && row.urgency !== 2
    const bucket = canGroup ? JSON.stringify([byApp && row.active, app, source, day]) : row.key
    let section = byApp ? bySource.get(bucket) : sections[sections.length - 1]
    // Bound the whole run, even when notifications arrive every few minutes.
    if (!section || section.bucket !== bucket || (!byApp && section.items[0].ts - row.ts > 1800)) {
      section = {bucket, day, row, items: [], unread: 0}
      sections.push(section)
      if (byApp) bySource.set(bucket, section)
    }
    section.items.push(row)
    if (row.unread) {
      if (byApp && !section.unread) section.row = row
      section.unread++
    }
  }

  const lines = []
  for (const section of sections) {
    const items = section.items
    if (items.length < (byApp ? 2 : 3)) {
      for (const row of items)
        lines.push({key: row.key, day: section.day, row, items: [row], unread: Number(row.unread)})
      continue
    }
    section.key = byApp ? "app:" + section.bucket : "run:" + items[items.length - 1].key
    section.open = opened.includes(section.key) || items.some(item => opened.includes(item.key))
    lines.push(section)
    if (section.open) {
      for (const row of items)
        lines.push({key: row.key, day: section.day, row, items: [row], unread: Number(row.unread), child: true})
    }
  }
  return lines
}
