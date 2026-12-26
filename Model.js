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
    if (!section || section.bucket !== bucket) {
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
    // Prepending another message must not collapse an open run.
    section.key = items.length === 1 ? section.row.key
      : byApp ? "app:" + section.bucket : "run:" + items[items.length - 1].key
    lines.push(section)
    if (items.length > 1 && opened.includes(section.key)) {
      for (const row of items)
        lines.push({key: row.key, day: section.day, row, items: [row], unread: Number(row.unread), child: true})
    }
  }
  return lines
}
