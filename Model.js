// The service sends newest first. Keep each stack at its newest member's
// position even when the preview points to an older unread message.
function groups(rows, filter, search, opened) {
  const sections = []
  const bySource = new Map()
  const query = search.trim().toLocaleLowerCase()
  for (const row of rows) {
    if (filter === "active" && !row.active) continue
    // Opening details marks a message read. Keep it on screen until closed.
    if (filter === "unread" && !row.unread && !opened.includes(row.key)) continue
    if (query && ![row.app, row.source, row.summary, row.body].some(s => s.toLocaleLowerCase().includes(query))) continue

    const app = row.app.trim()
    const source = row.source.trim()
    const canGroup = !query && (app || source) && row.urgency !== 2
    const key = canGroup
      ? "group:" + JSON.stringify([row.active, app, source, new Date(row.ts * 1000).toDateString()])
      : row.key
    let section = bySource.get(key)
    if (!section) {
      section = {key, row, items: [], unread: 0}
      sections.push(section)
      bySource.set(key, section)
    }
    section.items.push(row)
    if (row.unread) {
      if (!section.unread) section.row = row
      section.unread++
    }
  }

  const lines = []
  for (const section of sections) {
    if (section.items.length === 1) section.key = section.row.key
    lines.push(section)
    if (section.items.length > 1 && opened.includes(section.key)) {
      for (const row of section.items)
        lines.push({key: row.key, row, items: [row], unread: Number(row.unread), child: true})
    }
  }
  return lines
}
