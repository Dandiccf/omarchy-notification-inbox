function groups(rows, filter, search, opened) {
  const result = []
  const query = search.trim().toLocaleLowerCase()
  let previous = null
  for (const row of rows) {
    if (filter === "active" && !row.active) continue
    if (filter === "unread" && !row.unread) continue
    if (query && ![row.app, row.source, row.summary, row.body].some(s => s.toLocaleLowerCase().includes(query))) continue
    const name = row.source || row.app
    const group = !query && name && row.urgency !== 2
      ? JSON.stringify([row.active, row.app, name, new Date(row.ts * 1000).toDateString()]) : ""
    if (group && previous && previous.group === group) previous.items.push(row)
    else {
      previous = { group, items: [row] }
      result.push(previous)
    }
  }
  const lines = []
  for (const section of result) {
    const row = section.items[0]
    const key = section.items.length > 1 ? "group:" + row.key : row.key
    lines.push({key, row, items: section.items})
    if (section.items.length > 1 && opened.includes(key))
      for (const child of section.items) lines.push({key: child.key, row: child, items: [child], child: true})
  }
  return lines
}
