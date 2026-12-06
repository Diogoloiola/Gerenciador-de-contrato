import { CHROME_MENUS } from "@docx-editor.dev/core/editor"
import { createElement } from "./dom"
import { createButton } from "./buttons"
import { translate, labelForSlot } from "./labels"

function createSubmenu(entry) {
  const label = translate(entry.labelKey)
  const arrow = createElement("span", {}, ["›"])
  const trigger = createButton({
    class: "vde-menu-item",
    "aria-haspopup": "menu",
  }, [label, arrow])
  const items = entry.items.map(createMenuEntry)
  const panel = createElement("div", { class: "vde-submenu-panel", role: "menu" }, items)
  return createElement("div", { class: "vde-submenu" }, [trigger, panel])
}

function createMenuEntry(entry) {
  if (entry.kind === "separator") return createElement("hr", { role: "separator" })
  if (entry.kind === "submenu") return createSubmenu(entry)

  const label = translate(entry.labelKey, labelForSlot(entry.slot))
  const children = [createElement("span", {}, [label])]
  const shortcut = entry.shortcutKey ? translate(entry.shortcutKey, "") : ""
  if (shortcut) children.push(createElement("kbd", {}, [shortcut]))

  return createButton({
    class: "vde-menu-item",
    role: "menuitem",
    "data-menu-slot": entry.slot,
  }, children)
}

function createMenu(menu) {
  const label = translate(menu.labelKey, menu.id)
  const trigger = createButton({
    class: "vde-menu-trigger",
    "aria-haspopup": "menu",
    "aria-expanded": "false",
  }, [label])
  const entries = menu.entries.map(createMenuEntry)
  const panel = createElement("div", { class: "vde-menu-panel", role: "menu" }, entries)
  return createElement("div", { class: "vde-menu-root" }, [trigger, panel])
}

export function createMenubar() {
  const menus = CHROME_MENUS.map(createMenu)
  return createElement("nav", { class: "vde-menubar", "aria-label": "Menu do editor" }, menus)
}
