import { toolbarCommandState } from "@docx-editor.dev/core/editor"
import { labelForSlot } from "./labels"

function updateControlStates(editor, root, snapshot) {
  for (const control of root.querySelectorAll("[data-slot], [data-menu-slot], [data-value-slot]")) {
    const slot = control.dataset.slot || control.dataset.menuSlot || control.dataset.valueSlot
    if (["file.open", "file.save", "file.exportPdf", "file.print"].includes(slot)) {
      control.disabled = false
      continue
    }
    const state = toolbarCommandState(editor, slot)
    const tableAfterImage = slot === "table.insert" && Boolean(snapshot.image)
    control.disabled = !state.enabled && !tableAfterImage
    control.title = state.disabledReason || labelForSlot(slot)
    if (control.hasAttribute("aria-pressed")) control.setAttribute("aria-pressed", state.active ? "true" : "false")
  }
}

function updateValue(root, slot, value) {
  const control = root.querySelector(`[data-value-slot="${slot}"]`)
  if (!control || !value || control === document.activeElement) return

  if (control.localName === "select") {
    const supported = Array.from(control.options).some(option => option.value === value)
    if (!supported) return
  }
  control.value = value
}

function updateColor(root, slot, value) {
  if (!value || !/^#[0-9a-f]{6}$/i.test(value)) return
  const input = root.querySelector(`[data-value-slot="${slot}"]`)
  if (input) input.value = value
}

export function refreshToolbar(editor, root) {
  const snapshot = editor.snapshot()
  updateControlStates(editor, root, snapshot)

  const formatting = snapshot.formatting
  const values = {
    "zoom.level": snapshot.zoomMode?.type === "fit" ? "auto" : String(snapshot.zoom),
    "styles.style": formatting?.styleId, "font.family": formatting?.fontFamily,
    "font.size": formatting?.fontSizePt ? String(formatting.fontSizePt) : null,
    "list.lineSpacing": formatting?.lineSpacing?.value ? String(formatting.lineSpacing.value) : null,
    "review.editingMode": toolbarCommandState(editor, "review.editingMode").value,
  }
  const colors = {
    "text.color": formatting?.color ? `#${formatting.color}` : null,
    "text.highlight": formatting?.highlight ? `#${formatting.highlight}` : null,
  }
  for (const [slot, value] of Object.entries(values)) {
    updateValue(root, slot, value)
  }
  for (const [slot, value] of Object.entries(colors)) {
    updateColor(root, slot, value)
  }
}
