const app = document.getElementById('app')
let data, items, locale, selected = null, drag = null, amount = ''
const t = k => locale[k] || k
const post = (name, body = {}) => fetch(`https://${GetParentResourceName()}/${name}`, {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
}).then(r => r.json())
const act = (name, body) => post(name, body).then(r => { if (r.data) { data = r.data; render() } })

function el(tag, props = {}, ...kids) {
  const node = Object.assign(document.createElement(tag), props)
  node.append(...kids.filter(Boolean))
  return node
}
// Item picture, falling back to the label if the file is missing.
function icon(name) {
  const def = items[name]
  const label = def?.label || name
  const img = el('img', { src: `images/${def?.image || name + '.webp'}`, alt: label, draggable: false })
  img.onerror = () => img.replaceWith(el('span', { textContent: label }))
  return img
}
// Empty Lua tables arrive as arrays, so read slots defensively.
const at = (c, slot) => Array.isArray(c.items) ? c.items[slot - 1] : c.items[String(slot)]
const count = item => Math.min(item.count, Math.max(1, parseInt(amount, 10) || item.count))

// A matching stack with space, otherwise the first empty slot.
function freeSlot(c, name) {
  let empty = null
  for (let slot = 1; slot <= c.slots; slot++) {
    const item = at(c, slot)
    if (item?.name === name && item.count < items[name].stack) return slot
    if (!item) empty ??= slot
  }
  return empty
}

function grid(side, title) {
  const c = data[side]
  const weight = Object.values(c.items).reduce((n, i) => n + (i ? (items[i.name]?.weight || 0) * i.count : 0), 0)
  const cells = el('div', { className: 'grid' })
  for (let slot = 1; slot <= c.slots; slot++) {
    const item = at(c, slot)
    const active = selected === slot && side === 'player'
    const cell = el('div', { className: 'slot' + (active ? ' sel' : ''), draggable: !!item, title: item ? items[item.name]?.label || item.name : '' },
      side === 'player' && slot <= 5 && el('i', { textContent: slot }),
      item && icon(item.name),
      item && el('b', { textContent: item.count }))
    cell.ondragstart = () => drag = { side, slot, item }
    cell.ondragover = e => e.preventDefault()
    cell.ondrop = e => {
      e.preventDefault()
      if (drag) act('move', { from: drag.side, a: drag.slot, to: side, b: slot, count: count(drag.item) })
      drag = null
    }
    cell.onclick = () => { selected = side === 'player' && item ? slot : null; render() }
    cell.ondblclick = () => { if (side === 'player' && item) act('use', { slot }) }
    // Right click moves the stack straight to the other side.
    cell.oncontextmenu = e => {
      e.preventDefault()
      const target = side === 'player' ? 'other' : 'player'
      const free = item && data[target] && freeSlot(data[target], item.name)
      if (free) act('move', { from: side, a: slot, to: target, b: free, count: count(item) })
    }
    cells.append(cell)
  }
  return el('div', { className: 'box' },
    el('h2', { textContent: title }, el('small', { textContent: ` ${(weight / 1000).toFixed(1)} / ${c.maxWeight / 1000} kg` })), cells)
}

function render() {
  const item = selected && at(data.player, selected)
  if (!item) selected = null
  const input = el('input', { type: 'number', min: 1, placeholder: t('amount'), value: amount, oninput: e => amount = e.target.value })
  const button = (label, fn) => el('button', { textContent: label, onclick: () => { if (selected) fn() } })
  const dropZone = el('button', { textContent: t('drop'),
    onclick: () => { if (selected) act('drop', { slot: selected, count: count(item) }) },
    ondragover: e => e.preventDefault(),
    ondrop: e => { e.preventDefault(); if (drag?.side === 'player') act('drop', { slot: drag.slot, count: count(drag.item) }); drag = null } })
  app.replaceChildren(
    el('div', { className: 'grids' }, grid('player', t('inventory')), data.other && grid('other', t(data.otherType))),
    el('div', { className: 'bar' }, input,
      button(t('use'), () => act('use', { slot: selected })),
      button(t('give'), () => act('give', { slot: selected, count: count(item) })),
      dropZone))
}

function close() { app.hidden = true; selected = null; amount = ''; post('close') }
// keydown, so releasing the TAB that opened the inventory cannot close it again.
document.addEventListener('keydown', e => {
  if (app.hidden || (e.key !== 'Escape' && e.key !== 'Tab')) return
  e.preventDefault()
  close()
})
window.addEventListener('message', ({ data: m }) => {
  if (m.action === 'open') { data = m.data; items = m.items; locale = m.locale; app.hidden = false; render() }
  if (m.action === 'update') { data = m.data; render() }
})
