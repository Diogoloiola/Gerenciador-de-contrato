import { runToolbarCommand } from "@docx-editor.dev/core/editor"
import { ZOOM_LEVELS, TABLE_GRID_SIZE } from "./constants"

export function createEditorActions({ editor, layout, pickers, setStatus, refreshChrome, isDestroyed, onSave, onExportPdf }) {
  const { root, fileInput, imageInput, chartPicker, tableGrid } = layout
  const { closeMenus, closeTablePicker, closeChartPicker, placePicker, highlightTableSize, openTablePicker } = pickers
  const applyValue = (slot, rawValue) => {
    if (!editor || isDestroyed()) return
    let value = rawValue
    if (slot === "font.family" && !rawValue.trim()) return
    if (slot === "font.size") {
      const points = Number(rawValue)
      if (!Number.isFinite(points) || points < 1 || points > 400) {
        setStatus("Informe um tamanho de fonte entre 1 e 400 pontos.")
        return
      }
      value = Math.round(points * 2)
    }
    if (slot === "list.lineSpacing") value = Number(rawValue)
    if (slot === "text.color" || slot === "text.highlight") value = rawValue.replace("#", "")
    const result = runToolbarCommand(editor, slot, value)
    setStatus(result.ok ? "" : result.reason || "Comando indisponível")
    editor.focus()
  }

  const executeSlot = (slot, anchor) => {
    if (!editor || isDestroyed()) return
    if (slot === "file.open") return fileInput.click()
    if (slot === "file.save") return onSave?.()
    if (slot === "file.exportPdf") {
      setStatus("Gerando PDF...")
      return Promise.resolve(onExportPdf?.())
        .then(() => setStatus(""))
        .catch(error => setStatus(error?.message || "Não foi possível exportar o PDF"))
    }
    if (slot === "file.print") return window.print()
    if (slot === "image.insert") return imageInput.click()
    if (slot === "insert.chart") {
      if (anchor) placePicker(chartPicker, anchor)
      closeMenus()
      return
    }
    if (slot === "table.insert") {
      if (anchor) openTablePicker(anchor)
      closeMenus()
      return
    }
    const result = runToolbarCommand(editor, slot)
    setStatus(result.ok ? "" : result.reason || "Comando indisponível")
    editor.focus()
    refreshChrome()
  }
  const stepZoom = direction => {
    const current = editor.getZoom()
    const levels = direction > 0 ? ZOOM_LEVELS : [...ZOOM_LEVELS].reverse()
    for (const level of levels) {
      const matches = direction > 0 ? level > current : level < current
      if (!matches) continue
      editor.setZoom(level)
      break
    }
    refreshChrome()
  }

  const stepFontSize = direction => {
    const type = direction === "increase" ? "increaseFontSize" : "decreaseFontSize"
    const command = { type }
    if (editor.can(command).ok) editor.exec(command)
    refreshChrome()
  }

  const handleToolbarClick = event => {
    const zoomStep = event.target.closest("[data-zoom-step]")
    if (zoomStep && editor) {
      stepZoom(Number(zoomStep.dataset.zoomStep))
      return
    }
    const fontStep = event.target.closest("[data-font-step]")
    if (fontStep && editor) {
      stepFontSize(fontStep.dataset.fontStep)
      return
    }
    const button = event.target.closest("[data-slot]")
    if (button && !button.disabled) executeSlot(button.dataset.slot, button)
  }
  const handleValueChange = event => {
    const control = event.target.closest("[data-value-slot]")
    if (!control || !editor) return
    const slot = control.dataset.valueSlot
    if (slot === "zoom.level") {
      if (control.value === "auto") editor.setZoomMode("auto")
      else editor.setZoom(Number(control.value))
    } else applyValue(slot, control.value)
    refreshChrome()
  }
  const handleValueKeydown = event => {
    const control = event.target.closest("input[data-value-slot]")
    if (!control || event.key !== "Enter") return
    event.preventDefault()
    applyValue(control.dataset.valueSlot, control.value)
    editor.focus()
    refreshChrome()
  }
  const handleMenuClick = event => {
    const trigger = event.target.closest(".vde-menu-trigger")
    if (trigger) {
      const menu = trigger.closest(".vde-menu-root")
      const open = !menu.classList.contains("is-open")
      closeMenus(open ? menu : null)
      menu.classList.toggle("is-open", open)
      trigger.setAttribute("aria-expanded", String(open))
      return
    }
    const item = event.target.closest("[data-menu-slot]")
    if (item && !item.disabled) executeSlot(item.dataset.menuSlot, item)
    if (item?.dataset.menuSlot !== "table.insert") closeMenus()
  }
  const handleDocumentClick = event => {
    const target = event.target
    if (!root.contains(target)) {
      closeMenus()
      closeTablePicker()
      closeChartPicker()
      return
    }

    const insideMenu = target.closest(".vde-menu-root")
    const insideTablePicker = target.closest(
      "[data-table-picker], [data-slot='table.insert'], [data-menu-slot='table.insert']"
    )
    const insideChartPicker = target.closest(
      "[data-chart-picker], [data-slot='insert.chart'], [data-menu-slot='insert.chart']"
    )
    if (!insideMenu) closeMenus()
    if (!insideTablePicker) closeTablePicker()
    if (!insideChartPicker) closeChartPicker()
  }
  const handleTablePointer = event => {
    const cell = event.target.closest("[data-table-size]")
    if (!cell) return
    const [rows, cols] = cell.dataset.tableSize.split("x").map(Number)
    highlightTableSize(rows, cols)
  }
  const insertTable = (rows, cols) => {
    const command = { type: "insertTable", rows, cols }
    let result = editor.can(command)
    if (!result.ok && editor.getSelectedImage?.() && editor.surface) {
      editor.surface.setSelection(editor.surface.state().selection)
      result = editor.can(command)
    }
    if (result.ok) {
      editor.exec(command)
      setStatus("")
      closeTablePicker()
      editor.focus()
    } else setStatus(result.reason || "Não foi possível inserir a tabela")
    refreshChrome()
  }
  const handleChartClick = event => {
    const choice = event.target.closest("[data-chart-type]")
    if (!choice) return
    const result = runToolbarCommand(editor, "insert.chart", choice.dataset.chartType)
    setStatus(result.ok ? "" : result.reason || "Não foi possível inserir o gráfico")
    closeChartPicker()
    if (result.ok) editor.focus()
    refreshChrome()
  }
  const handleTableClick = event => {
    const cell = event.target.closest("[data-table-size]")
    if (!cell) return
    const [rows, cols] = cell.dataset.tableSize.split("x").map(Number)
    insertTable(rows, cols)
  }
  const handleTableKeydown = event => {
    const cell = event.target.closest("[data-table-size]")
    if (!cell) return
    let [rows, cols] = cell.dataset.tableSize.split("x").map(Number)
    switch (event.key) {
      case "ArrowRight":
        cols = Math.min(TABLE_GRID_SIZE, cols + 1)
        break
      case "ArrowLeft":
        cols = Math.max(1, cols - 1)
        break
      case "ArrowDown":
        rows = Math.min(TABLE_GRID_SIZE, rows + 1)
        break
      case "ArrowUp":
        rows = Math.max(1, rows - 1)
        break
      case "Home":
        cols = 1
        break
      case "End":
        cols = TABLE_GRID_SIZE
        break
      case "Enter":
      case " ":
        event.preventDefault()
        insertTable(rows, cols)
        return
      case "Escape":
        closeTablePicker()
        return
      default:
        return
    }
    event.preventDefault()
    event.stopPropagation()
    highlightTableSize(rows, cols)
    tableGrid.querySelector(`[data-table-size="${rows}x${cols}"]`)?.focus()
  }
  const handleShortcut = event => {
    if (!root.contains(document.activeElement) || !(event.ctrlKey || event.metaKey)) return
    const key = event.key.toLowerCase()
    switch (key) {
      case "s":
        event.preventDefault()
        onSave?.()
        break
      case "o":
        event.preventDefault()
        fileInput.click()
        break
      case "p":
        event.preventDefault()
        window.print()
        break
    }
  }

  return { handleToolbarClick, handleValueChange, handleValueKeydown, handleMenuClick, handleDocumentClick, handleTablePointer, handleChartClick, handleTableClick, handleTableKeydown, handleShortcut }
}
