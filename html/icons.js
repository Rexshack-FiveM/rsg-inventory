// Line icons drawn as SVG (24x24). Used for buttons, the status bar and items that have no picture.
const PATHS = {
  search: 'M11 4a7 7 0 1 0 0 14a7 7 0 0 0 0-14zM20 20l-4-4',
  sort: 'M4 6h16M4 12h11M4 18h6',
  close: 'M6 6l12 12M18 6L6 18',
  settings: 'M4 7h10M18 7h2M4 17h2M10 17h10M16 4a3 3 0 1 0 0 6a3 3 0 0 0 0-6zM8 14a3 3 0 1 0 0 6a3 3 0 0 0 0-6z',
  use: 'M7 5l12 7-12 7z',
  give: 'M4 12h14M13 6l6 6-6 6',
  drop: 'M12 4v12M6 11l6 6 6-6M5 21h14',
  cart: 'M3 4h3l2 11h10l2-8H7M9 20h.01M17 20h.01',
  craft: 'M14 6a4 4 0 0 1 5-1l-3 3 1 2 2 1 3-3a4 4 0 0 1-6 5l-8 8-3-3 8-8a4 4 0 0 1 1-4z',
  health: 'M12 20s-8-5-8-11a4.5 4.5 0 0 1 8-3 4.5 4.5 0 0 1 8 3c0 6-8 11-8 11z',
  armour: 'M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z',
  hunger: 'M7 3v8a2 2 0 0 0 2 2v8M11 3v8a2 2 0 0 1-2 2M9 3v6M17 3c-2 2-3 5-3 9h3v9',
  thirst: 'M12 3s6 7 6 11a6 6 0 0 1-12 0c0-4 6-11 6-11z',
  cash: 'M3 7h18v10H3zM12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6zM6 10v4M18 10v4',
  bank: 'M3 9l9-6 9 6H3zM5 11v7M10 11v7M14 11v7M19 11v7M3 21h18',
  weight: 'M9 7a3 3 0 1 1 6 0M6 7h12l3 13H3z',
  // item categories
  weapon: 'M3 8h17v4h-7l-1 3H9l-2 5H3l3-8H3z',
  ammo: 'M7 21V10c0-4 1-6 2-7 1 1 2 3 2 7v11zM15 21V10c0-4 1-6 2-7 1 1 2 3 2 7v11zM7 17h4M15 17h4',
  attachment: 'M8 12a4 4 0 0 1 4-4h5a4 4 0 0 1 0 8h-2M16 12a4 4 0 0 1-4 4H7a4 4 0 0 1 0-8h2',
  food: 'M7 3v8a2 2 0 0 0 2 2v8M11 3v8a2 2 0 0 1-2 2M9 3v6M17 3c-2 2-3 5-3 9h3v9',
  drink: 'M7 3h10l-2 18H9zM8 9h8',
  medical: 'M9 4h6v5h5v6h-5v5H9v-5H4V9h5z',
  container: 'M5 9h14v12H5zM9 9V6a3 3 0 0 1 6 0v3M9 13h6',
  tool: 'M14 6a4 4 0 0 1 5-1l-3 3 1 2 2 1 3-3a4 4 0 0 1-6 5l-8 8-3-3 8-8a4 4 0 0 1 1-4z',
  material: 'M12 3l9 5-9 5-9-5zM3 13l9 5 9-5',
  clothing: 'M8 3l-6 4 3 4 2-1v11h10V10l2 1 3-4-6-4c-1 3-7 3-8 0z',
  valuable: 'M6 3h12l3 6-9 12L3 9zM3 9h18',
  misc: 'M12 3l8 4.500v9L12 21l-8-4.500v-9zM4 7.500l8 4.500 8-4.500M12 12v9',
}
function svgIcon(name, size = 18) {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  const attrs = { viewBox: '0 0 24 24', width: size, height: size, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true' }
  for (const [k, v] of Object.entries(attrs)) svg.setAttribute(k, v)
  const path = document.createElementNS(ns, 'path')
  path.setAttribute('d', PATHS[name] || PATHS.misc)
  svg.append(path)
  return svg
}
