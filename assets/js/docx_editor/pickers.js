import { CHART_INSERT_CHOICES, chartTypeIconPaths, chartTypeLabelKey } from "@docx-editor.dev/core/editor"
import { createElement, createIcon } from "./dom"
import { createButton } from "./buttons"
import { translate, labelForSlot } from "./labels"
import { TABLE_GRID_SIZE } from "./constants"

function createChartButton(type) {
  const icon = createIcon(chartTypeIconPaths(type))
  const label = translate(chartTypeLabelKey(type), type)
  const text = createElement("span", {}, [label])
  return createButton({ "data-chart-type": type }, [icon, text])
}

export function createChartPicker() {
  const buttons = CHART_INSERT_CHOICES.map(createChartButton)
  return createElement("div", {
    class: "vde-chart-picker",
    "data-chart-picker": true,
    role: "menu",
    "aria-label": labelForSlot("insert.chart"),
    hidden: true,
  }, buttons)
}

function createTableRow(row) {
  const cells = []
  for (let col = 1; col <= TABLE_GRID_SIZE; col += 1) {
    const firstCell = row === 1 && col === 1
    const cell = createButton({
      role: "gridcell",
      "data-table-size": `${row}x${col}`,
      "aria-label": `${col} × ${row}`,
      tabindex: firstCell ? 0 : -1,
    })
    cells.push(cell)
  }
  return createElement("div", { class: "vde-table-grid-row", role: "row" }, cells)
}

export function createTablePicker() {
  const rows = []
  for (let row = 1; row <= TABLE_GRID_SIZE; row += 1) {
    rows.push(createTableRow(row))
  }
  const grid = createElement("div", {
    class: "vde-table-grid", role: "grid", "aria-label": labelForSlot("table.insert"),
  }, rows)
  const caption = createElement("div", {
    class: "vde-table-caption", "aria-live": "polite",
  }, ["1 × 1"])

  return createElement("div", {
    class: "vde-table-picker", "data-table-picker": true, hidden: true,
  }, [grid, caption])
}

export function createPickerController({ root, tablePicker, tableGrid, tableCaption, chartPicker }) {
  const closeMenus = except => {
    for (const menu of root.querySelectorAll(".vde-menu-root")) {
      if (menu === except) continue
      menu.classList.remove("is-open")
      menu.querySelector(".vde-menu-trigger")?.setAttribute("aria-expanded", "false")
    }
  }
  const closeTablePicker = () => { tablePicker.hidden = true }
  const closeChartPicker = () => { chartPicker.hidden = true }
  const placePicker = (picker, anchor) => {
    const rootRect = root.getBoundingClientRect()
    const anchorRect = anchor.getBoundingClientRect()
    picker.hidden = false
    const top = anchorRect.bottom - rootRect.top + 4
    const anchorLeft = anchorRect.left - rootRect.left
    const maxLeft = rootRect.width - picker.offsetWidth - 8
    const left = Math.max(8, Math.min(anchorLeft, maxLeft))
    picker.style.top = `${top}px`
    picker.style.left = `${left}px`
  }
  const highlightTableSize = (rows, cols) => {
    for (const cell of tableGrid.querySelectorAll("[data-table-size]")) {
      const [cellRows, cellCols] = cell.dataset.tableSize.split("x").map(Number)
      const filled = cellRows <= rows && cellCols <= cols
      const selected = cellRows === rows && cellCols === cols
      cell.toggleAttribute("data-filled", filled)
      cell.tabIndex = selected ? 0 : -1
    }
    tableCaption.textContent = `${cols} × ${rows}`
  }
  const openTablePicker = anchor => {
    placePicker(tablePicker, anchor)
    highlightTableSize(1, 1)
    tableGrid.querySelector('[data-table-size="1x1"]')?.focus()
  }
  return { closeMenus, closeTablePicker, closeChartPicker, placePicker, highlightTableSize, openTablePicker }
}
