import { createElement } from "./dom"

function blobAsDataUrl(blob) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.addEventListener("load", () => resolve(reader.result), { once: true })
    reader.addEventListener("error", () => reject(reader.error), { once: true })
    reader.readAsDataURL(blob)
  })
}

async function inlineImage(image, clonedImage) {
  const url = image.currentSrc || image.src
  if (!clonedImage || !url || url.startsWith("data:")) return

  try {
    const response = await fetch(url)
    if (!response.ok) throw new Error(`HTTP ${response.status}`)
    const blob = await response.blob()
    clonedImage.src = await blobAsDataUrl(blob)
    clonedImage.removeAttribute("srcset")
  } catch (_error) {
    clonedImage.removeAttribute("src")
    clonedImage.removeAttribute("srcset")
  }
}

function replaceCanvas(canvas, clonedCanvas) {
  if (!clonedCanvas) return
  const image = document.createElement("img")
  image.src = canvas.toDataURL("image/png")
  image.width = canvas.width
  image.height = canvas.height
  image.setAttribute("style", clonedCanvas.getAttribute("style") || "")
  clonedCanvas.replaceWith(image)
}

async function inlinePdfImages(source, clone) {
  const sourceImages = Array.from(source.querySelectorAll("img"))
  const clonedImages = clone.querySelectorAll("img")
  const pendingImages = sourceImages.map((image, index) => inlineImage(image, clonedImages[index]))
  await Promise.all(pendingImages)

  const sourceCanvases = source.querySelectorAll("canvas")
  const clonedCanvases = clone.querySelectorAll("canvas")
  sourceCanvases.forEach((canvas, index) => replaceCanvas(canvas, clonedCanvases[index]))
}

function pdfStyles() {
  const rules = []
  for (const sheet of document.styleSheets) {
    if (!sheet.href?.includes("/assets/js/docx_editor.css")) continue
    try {
      for (const rule of sheet.cssRules) rules.push(rule.cssText)
    } catch (_error) {
      // Stylesheets that the browser cannot read contribute no rules.
    }
  }
  return rules.join("\n")
}

function nextFrame() {
  return new Promise(resolve => requestAnimationFrame(resolve))
}

async function nextPaint() {
  await nextFrame()
  await nextFrame()
}

async function clonePage(surface, editorSurface, pageIndex) {
  editorSurface.revealPage(pageIndex, { block: "start" })
  await nextPaint()

  const sourcePage = surface.querySelector(`.docx-page[data-page-index="${pageIndex}"]`)
  if (!sourcePage) throw new Error(`Não foi possível preparar a página ${pageIndex + 1}`)

  const clonedPage = sourcePage.cloneNode(true)
  await inlinePdfImages(sourcePage, clonedPage)
  Object.assign(clonedPage.style, { position: "relative", left: "0px", top: "0px" })
  return clonedPage
}

function removeEditingElements(clone) {
  for (const element of clone.querySelectorAll("[contenteditable]")) {
    element.removeAttribute("contenteditable")
  }
  const overlays = clone.querySelectorAll(
    ".docx-selection-overlay-container, .docx-editor-one-surface__caret"
  )
  for (const overlay of overlays) overlay.remove()
}

export async function buildPdfHtml(surface, editorSurface, title) {
  await document.fonts?.ready

  const clone = document.createElement("div")
  clone.className = "docx-paginated-surface vde-pdf-surface"
  const scroller = surface.closest(".docx-editor__scroll-container")
  const initialScrollTop = scroller?.scrollTop || 0
  const initialScrollLeft = scroller?.scrollLeft || 0
  const pageCount = editorSurface.publishedLayout().pages.length

  try {
    for (let pageIndex = 0; pageIndex < pageCount; pageIndex += 1) {
      const clonedPage = await clonePage(surface, editorSurface, pageIndex)
      clone.append(clonedPage)
    }
  } finally {
    if (scroller) {
      scroller.scrollTop = initialScrollTop
      scroller.scrollLeft = initialScrollLeft
    }
  }

  removeEditingElements(clone)

  return serializePdfDocument(surface, clone, title)
}

function serializePdfDocument(surface, clone, title) {
  const firstPage = surface.querySelector(".docx-page")
  if (!firstPage) throw new Error("Documento ainda não está pronto para exportação")
  const pageRect = firstPage.getBoundingClientRect()
  const pageWidth = Math.max(1, Math.round(pageRect.width))
  const pageHeight = Math.max(1, Math.round(pageRect.height))

  const pdfDocument = document.implementation.createHTMLDocument(title || "Documento")
  pdfDocument.head.prepend(
    createElement("meta", { charset: "utf-8" }),
    createElement("meta", { name: "contract-manager-pdf", content: "1" }),
  )
  const styles = `${pdfStyles()}
    @page { size: ${pageWidth}px ${pageHeight}px; margin: 0; }
    html, body { margin: 0 !important; padding: 0 !important; background: white !important; }
    .vde-pdf-surface { width: ${pageWidth}px !important; height: auto !important; margin: 0 !important; padding: 0 !important; }
    .vde-pdf-surface .docx-page { margin: 0 !important; box-shadow: none !important; break-after: page; }
    .vde-pdf-surface .docx-page:last-child { break-after: auto; }
  `
  const styleElement = createElement("style", {}, [styles])
  pdfDocument.head.append(styleElement)
  pdfDocument.body.className = "docx-editor"
  pdfDocument.body.append(clone)
  return `<!doctype html>${pdfDocument.documentElement.outerHTML}`
}
