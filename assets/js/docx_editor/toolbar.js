import { chromeSlotId, defaultChromeGroups } from "@docx-editor.dev/core/editor"
import { createElement, createIcon } from "./dom"
import { createButton, createStepper } from "./buttons"
import { labelForSlot, translate } from "./labels"
import { PARAGRAPH_STYLES, LINE_SPACING, ZOOM_LEVELS } from "./constants"

function createOptions(options) {
  return options.map(([value, label]) => createElement("option", { value }, [label]))
}

function createValueSelect({ slot, className, options, label = labelForSlot(slot) }) {
  return createElement("select", {
    class: className, "data-value-slot": slot, "aria-label": label,
  }, createOptions(options))
}

function createZoomControl() {
  const options = [["auto", "Automático"]]
  for (const zoom of ZOOM_LEVELS) {
    const percentage = Math.round(zoom * 100)
    options.push([zoom, `${percentage}%`])
  }

  const control = createValueSelect({ slot: "zoom.level", label: "Zoom", options })
  const decreaseButton = createButton({
    "data-zoom-step": -1,
    "aria-label": "Diminuir zoom",
  }, ["−"])
  const increaseButton = createButton({
    "data-zoom-step": 1,
    "aria-label": "Aumentar zoom",
  }, ["+"])

  return createStepper({ control, decreaseButton, increaseButton })
}

function createFontSizeControl() {
  const control = createElement("input", {
    "data-value-slot": "font.size",
    "aria-label": labelForSlot("font.size"),
    class: "vde-font-size",
    type: "number",
    min: 1,
    max: 400,
    step: 0.5,
    list: "vde-font-sizes",
  })
  const decreaseButton = createButton({
    "data-font-step": "decrease",
    "aria-label": "Diminuir fonte",
  }, ["−"])
  const increaseButton = createButton({
    "data-font-step": "increase",
    "aria-label": "Aumentar fonte",
  }, ["+"])

  return createStepper({ control, decreaseButton, increaseButton })
}

function createColorControl(slot, paths) {
  const label = labelForSlot(slot)
  const value = slot === "text.color" ? "#000000" : "#ffff00"
  const icon = createIcon(paths)
  const input = createElement("input", {
    "data-value-slot": slot,
    "aria-label": label,
    type: "color",
    value,
  })

  return createElement("label", { class: "vde-color", title: label }, [icon, input])
}

function createValueControl(slot, control) {
  const inputAttributes = { "data-value-slot": slot, "aria-label": labelForSlot(slot) }

  switch (slot) {
    case "zoom.level":
      return createZoomControl()
    case "styles.style":
      return createValueSelect({ slot, className: "vde-wide-select", options: PARAGRAPH_STYLES })
    case "font.family":
      return createElement("input", {
        ...inputAttributes, class: "vde-font-select", type: "text",
        list: "vde-font-families", autocomplete: "off",
      })
    case "font.size":
      return createFontSizeControl()
    case "text.color":
    case "text.highlight":
      return createColorControl(slot, control.paths)
    case "list.lineSpacing": {
      const options = LINE_SPACING.map(value => [value, value])
      return createValueSelect({ slot, className: "vde-compact-select", options })
    }
    case "review.editingMode": {
      const options = [
        ["editing", "Editando"],
        ["suggesting", "Sugerindo"],
        ["viewing", "Visualizando"],
      ]
      return createValueSelect({ slot, className: "vde-mode-select", options })
    }
    default:
      return null
  }
}

function createToolbarControl(group, control) {
  const slot = chromeSlotId(group, control)
  const valueControl = createValueControl(slot, control)
  if (valueControl) return valueControl

  return createButton({
    class: "vde-tool", "data-slot": slot, "aria-label": labelForSlot(slot),
    "aria-pressed": "false", title: labelForSlot(slot),
  }, [createIcon(control.paths)])
}

function createToolbarGroup(group) {
  const controls = group.controls.map(control => createToolbarControl(group, control))
  return createElement("div", {
    class: "vde-tool-group",
    "data-group": group.id,
  }, controls)
}

export function createToolbar() {
  const groups = defaultChromeGroups().map(createToolbarGroup)
  return createElement("div", {
    class: "vde-toolbar",
    role: "toolbar",
    "aria-label": translate("toolbar.ariaLabel", "Barra de formatação"),
  }, groups)
}
