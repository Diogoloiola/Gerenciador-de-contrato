import {
  CHROME_GROUPS,
  CHROME_MENUS,
  CHART_INSERT_CHOICES,
  DEFAULT_IMAGE_RESOURCE_LIMITS,
  FONT_SIZE_PRESETS_PT,
  chartTypeIconPaths,
  chartTypeLabelKey,
  chromeSlotId,
  computeImageResizeResult,
  createDocxEditor,
  cssPixelsToLayoutPoints,
  defaultChromeGroups,
  executeImageCommand,
  overlayFrameCssBox,
  overlayFrameToSheetCssPixels,
  resizePreservesAspect,
  runToolbarCommand,
  selectedDrawingOverlayTargetOf,
  sniffImageMime,
  toolbarCommandState,
  validateRasterHeader,
} from "@docx-editor.dev/core/editor"
import ptBR from "@docx-editor.dev/i18n/pt-BR"

const FONT_FAMILIES = [
  "Aptos", "Aptos Display", "Arial", "Arial Black", "Book Antiqua", "Calibri",
  "Cambria", "Candara", "Century Gothic", "Comic Sans MS", "Consolas", "Courier New",
  "Garamond", "Georgia", "Helvetica", "Impact", "Lucida Sans Unicode", "Palatino Linotype",
  "Segoe UI", "Tahoma", "Times New Roman", "Trebuchet MS", "Verdana",
]
const PARAGRAPH_STYLES = [
  ["Normal", "Normal"], ["Title", "Título"], ["Subtitle", "Subtítulo"],
  ["Heading1", "Título 1"], ["Heading2", "Título 2"], ["Heading3", "Título 3"],
]
const LINE_SPACING = [1, 1.15, 1.5, 2, 2.5, 3]
const ZOOM_LEVELS = [0.5, 0.75, 1, 1.25, 1.5, 2]
const TABLE_GRID_SIZE = 6
const IMAGE_HANDLES = ["nw", "n", "ne", "e", "se", "s", "sw", "w"]
const IMAGE_MIMES = new Set(["image/png", "image/jpeg", "image/gif"])
const FALLBACK_LABELS = {
  "file.exportMarkdown": "Exportar Markdown", "file.exportPdf": "Exportar PDF",
  "insert.textBox": "Caixa de texto", "insert.chart": "Gráfico",
  "insert.pageBreak": "Quebra de página", "insert.toc": "Sumário",
  "insert.bookmark": "Marcador", "insert.goToBookmark": "Ir para marcador",
  "review.simpleMarkup": "Marcação simples", "review.allMarkup": "Todas as marcações",
  "review.noMarkup": "Sem marcação", "review.original": "Original",
  "review.previousChange": "Alteração anterior", "review.nextChange": "Próxima alteração",
  "review.acceptAllChanges": "Aceitar todas", "review.rejectAllChanges": "Rejeitar todas",
}

const slotDefinitions = new Map()
for (const group of CHROME_GROUPS) {
  for (const control of group.controls) slotDefinitions.set(chromeSlotId(group, control), control)
}

function translate(key, fallback = key) {
  if (!key) return fallback
  const value = key.split(".").reduce((current, part) => current?.[part], ptBR)
  return typeof value === "string" ? value : fallback
}

function labelForSlot(slot) {
  const control = slotDefinitions.get(slot)
  return translate(control?.labelKey, FALLBACK_LABELS[slot] || slot)
}

function icon(paths) {
  if (!paths?.length) return ""
  return `<svg viewBox="0 -960 960 960" aria-hidden="true">${paths.map(path => `<path d="${path}"></path>`).join("")}</svg>`
}

function optionsHtml(options) {
  return options.map(([value, label]) => `<option value="${value}">${label}</option>`).join("")
}

function normalizeImage(bytes) {
  const limits = DEFAULT_IMAGE_RESOURCE_LIMITS
  if (!bytes.byteLength || bytes.byteLength > limits.maxEncodedBytes) return null
  const mime = sniffImageMime(bytes)
  if (!IMAGE_MIMES.has(mime)) return null
  const header = validateRasterHeader(bytes, mime)
  if (!header) return null
  if (header.pixelWidth * header.pixelHeight > limits.maxPixels || header.pixelWidth > limits.maxDimension || header.pixelHeight > limits.maxDimension) return null
  const dpiX = header.dpiX || 96
  const dpiY = header.dpiY || 96
  return {
    bytes, mime,
    widthPoints: Math.max(1, Math.round((header.pixelWidth * 72 / dpiX) * 100) / 100),
    heightPoints: Math.max(1, Math.round((header.pixelHeight * 72 / dpiY) * 100) / 100),
  }
}

function renderValueControl(slot, control) {
  if (slot === "zoom.level") return `<span class="vde-stepper">
    <button type="button" data-zoom-step="-1" aria-label="Diminuir zoom">−</button>
    <select data-value-slot="zoom.level" aria-label="Zoom"><option value="auto">Automático</option>${optionsHtml(ZOOM_LEVELS.map(value => [value, `${Math.round(value * 100)}%`]))}</select>
    <button type="button" data-zoom-step="1" aria-label="Aumentar zoom">+</button></span>`

  if (slot === "styles.style") return `<select class="vde-wide-select" data-value-slot="${slot}" aria-label="${labelForSlot(slot)}">${optionsHtml(PARAGRAPH_STYLES)}</select>`
  if (slot === "font.family") return `<input class="vde-font-select" type="text" list="vde-font-families" data-value-slot="${slot}" aria-label="${labelForSlot(slot)}" autocomplete="off">`
  if (slot === "font.size") return `<span class="vde-stepper">
    <button type="button" data-font-step="decrease" aria-label="Diminuir fonte">−</button>
    <input class="vde-font-size" type="number" min="1" max="400" step="0.5" list="vde-font-sizes" data-value-slot="font.size" aria-label="${labelForSlot(slot)}">
    <button type="button" data-font-step="increase" aria-label="Aumentar fonte">+</button></span>`
  if (slot === "text.color" || slot === "text.highlight") {
    const value = slot === "text.color" ? "#000000" : "#ffff00"
    return `<label class="vde-color" title="${labelForSlot(slot)}">${icon(control.paths)}<input type="color" value="${value}" data-value-slot="${slot}" aria-label="${labelForSlot(slot)}"></label>`
  }
  if (slot === "list.lineSpacing") return `<select class="vde-compact-select" data-value-slot="${slot}" aria-label="${labelForSlot(slot)}">${optionsHtml(LINE_SPACING.map(value => [value, value]))}</select>`
  if (slot === "review.editingMode") return `<select class="vde-mode-select" data-value-slot="${slot}" aria-label="${labelForSlot(slot)}"><option value="editing">Editando</option><option value="suggesting">Sugerindo</option><option value="viewing">Visualizando</option></select>`
  return null
}

function renderToolbar() {
  return defaultChromeGroups().map(group => {
    const controls = group.controls.map(control => {
      const slot = chromeSlotId(group, control)
      return renderValueControl(slot, control) || `<button type="button" class="vde-tool" data-slot="${slot}" aria-label="${labelForSlot(slot)}" aria-pressed="false" title="${labelForSlot(slot)}">${icon(control.paths)}</button>`
    }).join("")
    return `<div class="vde-tool-group" data-group="${group.id}">${controls}</div>`
  }).join("")
}

function renderMenuEntry(entry) {
  if (entry.kind === "separator") return `<hr role="separator">`
  if (entry.kind === "submenu") return `<div class="vde-submenu"><button type="button" class="vde-menu-item" aria-haspopup="menu">${translate(entry.labelKey)}<span>›</span></button><div class="vde-submenu-panel" role="menu">${entry.items.map(renderMenuEntry).join("")}</div></div>`
  const label = translate(entry.labelKey, labelForSlot(entry.slot))
  const shortcut = entry.shortcutKey ? translate(entry.shortcutKey, "") : ""
  return `<button type="button" class="vde-menu-item" role="menuitem" data-menu-slot="${entry.slot}"><span>${label}</span>${shortcut ? `<kbd>${shortcut}</kbd>` : ""}</button>`
}

function renderMenus() {
  return CHROME_MENUS.map(menu => `<div class="vde-menu-root"><button type="button" class="vde-menu-trigger" aria-haspopup="menu" aria-expanded="false">${translate(menu.labelKey, menu.id)}</button><div class="vde-menu-panel" role="menu">${menu.entries.map(renderMenuEntry).join("")}</div></div>`).join("")
}

function renderDataLists() {
  return `<datalist id="vde-font-families">${FONT_FAMILIES.map(value => `<option value="${value}"></option>`).join("")}</datalist>
    <datalist id="vde-font-sizes">${FONT_SIZE_PRESETS_PT.map(value => `<option value="${value}"></option>`).join("")}</datalist>`
}

function renderChartPicker() {
  const choices = CHART_INSERT_CHOICES.map(type => {
    const label = translate(chartTypeLabelKey(type), type)
    return `<button type="button" data-chart-type="${type}">${icon(chartTypeIconPaths(type))}<span>${label}</span></button>`
  }).join("")
  return `<div class="vde-chart-picker" data-chart-picker role="menu" aria-label="${labelForSlot("insert.chart")}" hidden>${choices}</div>`
}

function renderTableGrid() {
  const rows = []
  for (let row = 1; row <= TABLE_GRID_SIZE; row += 1) {
    const cells = []
    for (let col = 1; col <= TABLE_GRID_SIZE; col += 1) {
      const tabIndex = row === 1 && col === 1 ? 0 : -1
      cells.push(`<button type="button" role="gridcell" data-table-size="${row}x${col}" aria-label="${col} × ${row}" tabindex="${tabIndex}"></button>`)
    }
    rows.push(`<div class="vde-table-grid-row" role="row">${cells.join("")}</div>`)
  }
  return `<div class="vde-table-picker" data-table-picker hidden>
    <div class="vde-table-grid" role="grid" aria-label="${labelForSlot("table.insert")}">${rows.join("")}</div>
    <div class="vde-table-caption" aria-live="polite">1 × 1</div>
  </div>`
}

function htmlEscape(value) {
  const element = document.createElement("div")
  element.textContent = value || "Documento"
  return element.innerHTML
}

function blobAsDataUrl(blob) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.addEventListener("load", () => resolve(reader.result), { once: true })
    reader.addEventListener("error", () => reject(reader.error), { once: true })
    reader.readAsDataURL(blob)
  })
}

async function inlinePdfImages(source, clone) {
  const sourceImages = Array.from(source.querySelectorAll("img"))
  const clonedImages = Array.from(clone.querySelectorAll("img"))

  await Promise.all(sourceImages.map(async (image, index) => {
    const clonedImage = clonedImages[index]
    const url = image.currentSrc || image.src
    if (!clonedImage || !url || url.startsWith("data:")) return

    try {
      const response = await fetch(url)
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      clonedImage.src = await blobAsDataUrl(await response.blob())
      clonedImage.removeAttribute("srcset")
    } catch (_error) {
      clonedImage.removeAttribute("src")
      clonedImage.removeAttribute("srcset")
    }
  }))

  const sourceCanvases = Array.from(source.querySelectorAll("canvas"))
  const clonedCanvases = Array.from(clone.querySelectorAll("canvas"))
  sourceCanvases.forEach((canvas, index) => {
    const clonedCanvas = clonedCanvases[index]
    if (!clonedCanvas) return
    const image = document.createElement("img")
    image.src = canvas.toDataURL("image/png")
    image.width = canvas.width
    image.height = canvas.height
    image.setAttribute("style", clonedCanvas.getAttribute("style") || "")
    clonedCanvas.replaceWith(image)
  })
}

function pdfStyles() {
  return Array.from(document.styleSheets)
    .filter(sheet => sheet.href?.includes("/assets/js/docx_editor.css"))
    .flatMap(sheet => {
      try {
        return Array.from(sheet.cssRules, rule => rule.cssText)
      } catch (_error) {
        return []
      }
    })
    .join("\n")
}

function nextPaint() {
  return new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
}

async function buildPdfHtml(surface, editorSurface, title) {
  await document.fonts?.ready

  const clone = document.createElement("div")
  clone.className = "docx-paginated-surface vde-pdf-surface"
  const scroller = surface.closest(".docx-editor__scroll-container")
  const initialScrollTop = scroller?.scrollTop || 0
  const initialScrollLeft = scroller?.scrollLeft || 0
  const pageCount = editorSurface.publishedLayout().pages.length

  try {
    for (let pageIndex = 0; pageIndex < pageCount; pageIndex += 1) {
      editorSurface.revealPage(pageIndex, { block: "start" })
      await nextPaint()
      const sourcePage = surface.querySelector(`.docx-page[data-page-index="${pageIndex}"]`)
      if (!sourcePage) throw new Error(`Não foi possível preparar a página ${pageIndex + 1}`)
      const clonedPage = sourcePage.cloneNode(true)
      await inlinePdfImages(sourcePage, clonedPage)
      Object.assign(clonedPage.style, { position: "relative", left: "0px", top: "0px" })
      clone.append(clonedPage)
    }
  } finally {
    if (scroller) {
      scroller.scrollTop = initialScrollTop
      scroller.scrollLeft = initialScrollLeft
    }
  }

  clone.querySelectorAll("[contenteditable]").forEach(element => element.removeAttribute("contenteditable"))
  clone.querySelectorAll(".docx-selection-overlay-container, .docx-editor-one-surface__caret").forEach(element => element.remove())

  const firstPage = surface.querySelector(".docx-page")
  if (!firstPage) throw new Error("Documento ainda não está pronto para exportação")
  const pageRect = firstPage.getBoundingClientRect()
  const pageWidth = Math.max(1, Math.round(pageRect.width))
  const pageHeight = Math.max(1, Math.round(pageRect.height))

  return `<!doctype html><html><head><meta charset="utf-8"><meta name="contract-manager-pdf" content="1"><title>${htmlEscape(title)}</title><style>${pdfStyles()}
    @page { size: ${pageWidth}px ${pageHeight}px; margin: 0; }
    html, body { margin: 0 !important; padding: 0 !important; background: white !important; }
    .vde-pdf-surface { width: ${pageWidth}px !important; height: auto !important; margin: 0 !important; padding: 0 !important; }
    .vde-pdf-surface .docx-page { margin: 0 !important; box-shadow: none !important; break-after: page; }
    .vde-pdf-surface .docx-page:last-child { break-after: auto; }
  </style></head><body class="docx-editor">${clone.outerHTML}</body></html>`
}

export function createVanillaDocxEditor({ mountEl, document: documentBytes, title = "", author, onReady, onChange, onSave, onExportPdf, onError }) {
  const root = document.createElement("div")
  root.className = "vde-root docx-editor"
  root.innerHTML = `
    <header class="vde-chrome"><div class="vde-title"></div><nav class="vde-menubar" aria-label="Menu do editor">${renderMenus()}</nav><div class="vde-toolbar" role="toolbar" aria-label="${translate("toolbar.ariaLabel", "Barra de formatação")}">${renderToolbar()}</div></header>
    ${renderDataLists()}${renderTableGrid()}${renderChartPicker()}
    <main class="vde-workspace"><div class="vde-ruler" aria-hidden="true"></div><div class="docx-editor__scroll-container vde-scroll-container"><div class="docx-paginated-surface vde-surface" data-docx-surface></div></div><div class="vde-image-overlay" data-image-overlay hidden></div><div class="vde-status" role="status" aria-live="polite"></div></main>
    <input class="vde-file-input" data-docx-input type="file" accept=".docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document">
    <input class="vde-file-input" data-image-input type="file" accept="image/png,image/jpeg,image/gif">`
  root.querySelector(".vde-title").textContent = title || "Sem título"
  mountEl.replaceChildren(root)

  const toolbar = root.querySelector(".vde-toolbar")
  const menubar = root.querySelector(".vde-menubar")
  const surface = root.querySelector("[data-docx-surface]")
  const status = root.querySelector(".vde-status")
  const fileInput = root.querySelector("[data-docx-input]")
  const imageInput = root.querySelector("[data-image-input]")
  const tablePicker = root.querySelector("[data-table-picker]")
  const tableGrid = tablePicker.querySelector(".vde-table-grid")
  const tableCaption = tablePicker.querySelector(".vde-table-caption")
  const chartPicker = root.querySelector("[data-chart-picker]")
  const imageOverlay = root.querySelector("[data-image-overlay]")
  let editor = null
  let dirty = false
  let ready = false
  let destroyed = false
  let offOpeningError = null
  const cleanups = []

  const setStatus = message => {
    status.textContent = message || ""
    status.hidden = !message
  }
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
    picker.style.top = `${anchorRect.bottom - rootRect.top + 4}px`
    picker.style.left = `${Math.max(8, Math.min(anchorRect.left - rootRect.left, rootRect.width - picker.offsetWidth - 8))}px`
  }
  const highlightTableSize = (rows, cols) => {
    for (const cell of tableGrid.querySelectorAll("[data-table-size]")) {
      const [cellRows, cellCols] = cell.dataset.tableSize.split("x").map(Number)
      cell.toggleAttribute("data-filled", cellRows <= rows && cellCols <= cols)
      cell.tabIndex = cellRows === rows && cellCols === cols ? 0 : -1
    }
    tableCaption.textContent = `${cols} × ${rows}`
  }
  const openTablePicker = anchor => {
    placePicker(tablePicker, anchor)
    highlightTableSize(1, 1)
    tableGrid.querySelector('[data-table-size="1x1"]')?.focus()
  }
  const applyValue = (slot, rawValue) => {
    if (!editor || destroyed) return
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

  const refreshChrome = () => {
    if (!editor || destroyed) return
    const snapshot = editor.snapshot()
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
      const control = root.querySelector(`[data-value-slot="${slot}"]`)
      if (!control || !value || control === document.activeElement) continue
      if (control.localName !== "select" || Array.from(control.options).some(option => option.value === value)) control.value = value
    }
    for (const [slot, value] of Object.entries(colors)) {
      const input = root.querySelector(`[data-value-slot="${slot}"]`)
      if (input && value && /^#[0-9a-f]{6}$/i.test(value)) input.value = value
    }
    queueMicrotask(syncImageOverlay)
  }

  const executeSlot = (slot, anchor) => {
    if (!editor || destroyed) return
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
  const handleToolbarClick = event => {
    const zoomStep = event.target.closest("[data-zoom-step]")
    if (zoomStep && editor) {
      const current = editor.getZoom()
      const direction = Number(zoomStep.dataset.zoomStep)
      const candidates = direction > 0 ? ZOOM_LEVELS : [...ZOOM_LEVELS].reverse()
      const next = candidates.find(value => direction > 0 ? value > current : value < current)
      if (next) editor.setZoom(next)
      return refreshChrome()
    }
    const fontStep = event.target.closest("[data-font-step]")
    if (fontStep && editor) {
      const command = { type: fontStep.dataset.fontStep === "increase" ? "increaseFontSize" : "decreaseFontSize" }
      if (editor.can(command).ok) editor.exec(command)
      return refreshChrome()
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
    if (!root.contains(event.target) || !event.target.closest(".vde-menu-root")) closeMenus()
    if (!root.contains(event.target) || !event.target.closest("[data-table-picker], [data-slot='table.insert'], [data-menu-slot='table.insert']")) closeTablePicker()
    if (!root.contains(event.target) || !event.target.closest("[data-chart-picker], [data-slot='insert.chart'], [data-menu-slot='insert.chart']")) closeChartPicker()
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
  let imageDrag = null
  const handlePoint = handle => {
    const positions = {
      nw: [0, 0], n: [0.5, 0], ne: [1, 0], e: [1, 0.5],
      se: [1, 1], s: [0.5, 1], sw: [0, 1], w: [0, 0.5],
    }
    return positions[handle]
  }
  const handleCursor = handle => {
    if (["nw", "se"].includes(handle)) return "nwse-resize"
    if (["ne", "sw"].includes(handle)) return "nesw-resize"
    if (["n", "s"].includes(handle)) return "ns-resize"
    return "ew-resize"
  }
  const renderImageOverlay = target => {
    if (!target || !editor?.surface) {
      imageOverlay.hidden = true
      imageOverlay.replaceChildren()
      return
    }
    const coordinates = editor.surface.overlayCoordinates()
    const sheetRect = overlayFrameToSheetCssPixels(editor.surface.publishedLayout(), {
      pageIndex: target.pageIndex, x: target.x, y: target.y,
      width: target.width, height: target.height,
    }, coordinates)
    const workspaceRect = imageOverlay.getBoundingClientRect()
    const surfaceRect = surface.getBoundingClientRect()
    const rect = {
      left: sheetRect.left + surfaceRect.left - workspaceRect.left,
      top: sheetRect.top + surfaceRect.top - workspaceRect.top,
      width: sheetRect.width,
      height: sheetRect.height,
    }
    const frame = overlayFrameCssBox(rect, target.turn, coordinates.paintScale)
    const handles = target.canResize ? IMAGE_HANDLES.map(handle => {
      const [x, y] = handlePoint(handle)
      return `<button type="button" data-image-handle="${handle}" aria-label="Redimensionar imagem" style="left:${rect.left + rect.width * x - 5}px;top:${rect.top + rect.height * y - 5}px;cursor:${handleCursor(handle)}"></button>`
    }).join("") : ""
    imageOverlay.innerHTML = `<div class="vde-image-frame" style="left:${frame.left}px;top:${frame.top}px;width:${frame.width}px;height:${frame.height}px;${frame.transform ? `transform:${frame.transform}` : ""}"></div>${handles}`
    imageOverlay.hidden = false
  }
  const syncImageOverlay = () => {
    if (!imageDrag) renderImageOverlay(selectedDrawingOverlayTargetOf(editor?.surface || null))
  }
  const handleImageResizeStart = event => {
    const handle = event.target.closest("[data-image-handle]")
    const target = selectedDrawingOverlayTargetOf(editor?.surface || null)
    if (!handle || !target || event.button !== 0) return
    event.preventDefault()
    event.stopPropagation()
    imageDrag = {
      handle: handle.dataset.imageHandle,
      target,
      startX: event.clientX,
      startY: event.clientY,
      shiftKey: event.shiftKey,
      paintScale: editor.surface.overlayCoordinates().paintScale,
    }
  }
  const resizedImage = event => {
    if (!imageDrag) return null
    const deltaXPt = cssPixelsToLayoutPoints(event.clientX - imageDrag.startX, imageDrag.paintScale)
    const deltaYPt = cssPixelsToLayoutPoints(event.clientY - imageDrag.startY, imageDrag.paintScale)
    const target = imageDrag.target
    return computeImageResizeResult({
      handle: imageDrag.handle,
      startWidthEmu: target.widthEmu,
      startHeightEmu: target.heightEmu,
      startBounds: { x: target.x, y: target.y, width: target.width, height: target.height },
      startPosition: target.position,
      anchorFrameOrigin: target.anchorFrameOrigin,
      deltaXPt,
      deltaYPt,
      transform: target.transform,
      preserveAspect: resizePreservesAspect(imageDrag.handle, target.aspectLocked, event.shiftKey, target.textbox),
      kind: target.kind,
    })
  }
  const handleImageResizeMove = event => {
    const resized = resizedImage(event)
    if (!resized) return
    renderImageOverlay({
      ...imageDrag.target,
      ...resized.previewBounds,
      widthEmu: resized.widthEmu,
      heightEmu: resized.heightEmu,
    })
  }
  const handleImageResizeEnd = event => {
    const resized = resizedImage(event)
    if (!resized) return
    const command = {
      type: "setImageProperties",
      widthEmu: resized.widthEmu,
      heightEmu: resized.heightEmu,
      ...(resized.position?.horizontalEmu !== undefined ? { horizontalEmu: resized.position.horizontalEmu } : {}),
      ...(resized.position?.verticalEmu !== undefined ? { verticalEmu: resized.position.verticalEmu } : {}),
    }
    imageDrag = null
    const result = editor.exec(command)
    setStatus(result.ok ? "" : result.reason || "Não foi possível redimensionar a imagem")
    syncImageOverlay()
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
    if (event.key === "ArrowRight") cols = Math.min(TABLE_GRID_SIZE, cols + 1)
    else if (event.key === "ArrowLeft") cols = Math.max(1, cols - 1)
    else if (event.key === "ArrowDown") rows = Math.min(TABLE_GRID_SIZE, rows + 1)
    else if (event.key === "ArrowUp") rows = Math.max(1, rows - 1)
    else if (event.key === "Home") cols = 1
    else if (event.key === "End") cols = TABLE_GRID_SIZE
    else if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      insertTable(rows, cols)
      return
    } else if (event.key === "Escape") {
      closeTablePicker()
      return
    } else return
    event.preventDefault()
    event.stopPropagation()
    highlightTableSize(rows, cols)
    tableGrid.querySelector(`[data-table-size="${rows}x${cols}"]`)?.focus()
  }
  const handleFileChange = async () => {
    const [file] = fileInput.files
    if (!file || !editor) return
    try {
      editor.load(new Uint8Array(await file.arrayBuffer()))
      dirty = false
      refreshChrome()
    } catch (error) {
      onError?.(error)
    } finally {
      fileInput.value = ""
    }
  }

  const handleImageChange = async () => {
    const [file] = imageInput.files
    if (!file || !editor) return
    try {
      const image = normalizeImage(new Uint8Array(await file.arrayBuffer()))
      if (!image) {
        setStatus("Use uma imagem PNG, JPEG ou GIF válida dentro dos limites suportados.")
        return
      }
      const result = await executeImageCommand(editor, { type: "insertImage", data: image.bytes, mime: image.mime, widthPoints: image.widthPoints, heightPoints: image.heightPoints })
      setStatus(result.ok ? "" : result.reason || "Não foi possível inserir a imagem")
      if (result.ok) editor.focus()
    } catch (error) {
      onError?.(error)
    } finally {
      imageInput.value = ""
    }
  }
  const handleShortcut = event => {
    if (!root.contains(document.activeElement) || !(event.ctrlKey || event.metaKey)) return
    const key = event.key.toLowerCase()
    if (key === "s") { event.preventDefault(); onSave?.() }
    else if (key === "o") { event.preventDefault(); fileInput.click() }
    else if (key === "p") { event.preventDefault(); window.print() }
  }

  const preventButtonBlur = event => { if (event.target.closest("button")) event.preventDefault() }
  toolbar.addEventListener("mousedown", preventButtonBlur)
  toolbar.addEventListener("click", handleToolbarClick)
  toolbar.addEventListener("change", handleValueChange)
  toolbar.addEventListener("keydown", handleValueKeydown)
  menubar.addEventListener("mousedown", preventButtonBlur)
  menubar.addEventListener("click", handleMenuClick)
  fileInput.addEventListener("change", handleFileChange)
  imageInput.addEventListener("change", handleImageChange)
  tableGrid.addEventListener("mousedown", preventButtonBlur)
  tableGrid.addEventListener("mouseover", handleTablePointer)
  tableGrid.addEventListener("focusin", handleTablePointer)
  tableGrid.addEventListener("click", handleTableClick)
  tableGrid.addEventListener("keydown", handleTableKeydown)
  chartPicker.addEventListener("mousedown", preventButtonBlur)
  chartPicker.addEventListener("click", handleChartClick)
  imageOverlay.addEventListener("pointerdown", handleImageResizeStart)
  window.addEventListener("pointermove", handleImageResizeMove)
  window.addEventListener("pointerup", handleImageResizeEnd)
  root.addEventListener("scroll", syncImageOverlay, true)
  window.addEventListener("resize", syncImageOverlay)
  document.addEventListener("pointerdown", handleDocumentClick)
  document.addEventListener("keydown", handleShortcut)

  const finishReady = () => {
    if (ready || destroyed) return
    ready = true
    if (offOpeningError) offOpeningError()
    offOpeningError = null
    refreshChrome()
    onReady?.()
  }
  const failReady = error => {
    if (ready || destroyed) return
    ready = true
    if (offOpeningError) offOpeningError()
    offOpeningError = null
    onError?.(error)
  }
  const handleChange = () => {
    refreshChrome()
    if (!ready || destroyed || dirty) return
    dirty = true
    onChange?.()
  }

  editor = createDocxEditor({ container: surface, document: documentBytes, author, locale: "pt-BR", onFontError: error => { if (!destroyed) onError?.(error) } })
  const handleSelectionChange = () => {
    refreshChrome()
  }
  cleanups.push(editor.on("change", handleChange), editor.on("selectionChange", handleSelectionChange))
  const watchOpening = () => {
    const snapshot = editor.snapshot()
    if (snapshot.openFailure) failReady(snapshot.openFailure)
    else if (!snapshot.isOpening) finishReady()
    else {
      offOpeningError = editor.on("error", failReady)
      const offOpeningChange = editor.on("change", () => { offOpeningChange(); finishReady() })
      cleanups.push(offOpeningChange)
    }
  }
  watchOpening()

  return {
    exportDocx: async () => {
      if (!editor || destroyed) return null
      const bytes = await editor.save()
      dirty = false
      return bytes
    },
    exportPdfHtml: async () => buildPdfHtml(surface, editor.surface, title),
    loadDocument: bytes => {
      if (!editor || destroyed) return
      dirty = false
      ready = false
      editor.load(bytes)
      refreshChrome()
      watchOpening()
    },
    markSaved: () => { dirty = false; refreshChrome() },
    destroy: () => {
      if (destroyed) return
      destroyed = true
      toolbar.removeEventListener("mousedown", preventButtonBlur)
      toolbar.removeEventListener("click", handleToolbarClick)
      toolbar.removeEventListener("change", handleValueChange)
      toolbar.removeEventListener("keydown", handleValueKeydown)
      menubar.removeEventListener("mousedown", preventButtonBlur)
      menubar.removeEventListener("click", handleMenuClick)
      fileInput.removeEventListener("change", handleFileChange)
      imageInput.removeEventListener("change", handleImageChange)
      tableGrid.removeEventListener("mousedown", preventButtonBlur)
      tableGrid.removeEventListener("mouseover", handleTablePointer)
      tableGrid.removeEventListener("focusin", handleTablePointer)
      tableGrid.removeEventListener("click", handleTableClick)
      tableGrid.removeEventListener("keydown", handleTableKeydown)
      chartPicker.removeEventListener("mousedown", preventButtonBlur)
      chartPicker.removeEventListener("click", handleChartClick)
      imageOverlay.removeEventListener("pointerdown", handleImageResizeStart)
      window.removeEventListener("pointermove", handleImageResizeMove)
      window.removeEventListener("pointerup", handleImageResizeEnd)
      root.removeEventListener("scroll", syncImageOverlay, true)
      window.removeEventListener("resize", syncImageOverlay)
      document.removeEventListener("pointerdown", handleDocumentClick)
      document.removeEventListener("keydown", handleShortcut)
      if (offOpeningError) offOpeningError()
      for (const off of cleanups.splice(0)) off()
      editor?.destroy()
      editor = null
    },
  }
}

window.createDocxEditorApp = createVanillaDocxEditor
window.dispatchEvent(new Event("docx-editor:ready"))
