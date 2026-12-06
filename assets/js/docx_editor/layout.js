import { FONT_SIZE_PRESETS_PT } from "@docx-editor.dev/core/editor"
import { createElement } from "./dom"
import { FONT_FAMILIES } from "./constants"
import { createToolbar } from "./toolbar"
import { createMenubar } from "./menus"
import { createTablePicker, createChartPicker } from "./pickers"

function createDataList(id, values) {
  const options = values.map(value => createElement("option", { value }))
  return createElement("datalist", { id }, options)
}

export function createEditorLayout(title) {
  const toolbar = createToolbar()
  const menubar = createMenubar()
  const tablePicker = createTablePicker()
  const chartPicker = createChartPicker()
  const surface = createElement("div", { class: "docx-paginated-surface vde-surface", "data-docx-surface": true })
  const imageOverlay = createElement("div", { class: "vde-image-overlay", "data-image-overlay": true, hidden: true })
  const status = createElement("div", { class: "vde-status", role: "status", "aria-live": "polite" })
  const fileInput = createElement("input", {
    class: "vde-file-input", "data-docx-input": true, type: "file",
    accept: ".docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  })
  const imageInput = createElement("input", {
    class: "vde-file-input", "data-image-input": true, type: "file", accept: "image/png,image/jpeg,image/gif",
  })
  const titleElement = createElement("div", { class: "vde-title" }, [title || "Sem título"])
  const header = createElement("header", { class: "vde-chrome" }, [titleElement, menubar, toolbar])
  const fontFamilies = createDataList("vde-font-families", FONT_FAMILIES)
  const fontSizes = createDataList("vde-font-sizes", FONT_SIZE_PRESETS_PT)
  const ruler = createElement("div", { class: "vde-ruler", "aria-hidden": "true" })
  const scroller = createElement("div", {
    class: "docx-editor__scroll-container vde-scroll-container",
  }, [surface])
  const workspace = createElement("main", { class: "vde-workspace" }, [
    ruler, scroller, imageOverlay, status,
  ])
  const root = createElement("div", { class: "vde-root docx-editor" }, [
    header, fontFamilies, fontSizes, tablePicker, chartPicker, workspace, fileInput, imageInput,
  ])

  return {
    root, toolbar, menubar, surface, status, fileInput, imageInput, tablePicker, chartPicker, imageOverlay,
    tableGrid: tablePicker.querySelector(".vde-table-grid"),
    tableCaption: tablePicker.querySelector(".vde-table-caption"),
  }
}
