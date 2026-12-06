const SVG_NAMESPACE = "http://www.w3.org/2000/svg"

export function createElement(tag, attributes = {}, children = []) {
  return populateElement(document.createElement(tag), attributes, children)
}

function populateElement(element, attributes, children) {
  for (const [name, value] of Object.entries(attributes)) {
    if (value === null || value === undefined || value === false) continue
    element.setAttribute(name, value === true ? "" : String(value))
  }
  element.append(...children.filter(child => child !== null && child !== undefined))
  return element
}

export function createIcon(paths) {
  if (!paths?.length) return null
  const children = paths.map(path =>
    populateElement(document.createElementNS(SVG_NAMESPACE, "path"), { d: path }, [])
  )
  return populateElement(document.createElementNS(SVG_NAMESPACE, "svg"), {
    viewBox: "0 -960 960 960", "aria-hidden": "true",
  }, children)
}
