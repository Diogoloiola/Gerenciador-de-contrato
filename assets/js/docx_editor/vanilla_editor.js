import { createDocxEditor } from "@docx-editor.dev/core/editor"
import { createEditorLayout } from "./layout"
import { createPickerController } from "./pickers"
import { createEditorActions } from "./actions"
import { createFileActions } from "./file_actions"
import { createImageResizeController } from "./image_resize"
import { refreshToolbar } from "./toolbar_state"
import { bindEditorEvents } from "./events"
import { buildPdfHtml } from "./pdf_export"

export function createVanillaDocxEditor({ mountEl, document: documentBytes, title = "", author, onReady, onChange, onSave, onExportPdf, onError }) {
  const layout = createEditorLayout(title)
  const { root, surface, status, imageOverlay } = layout
  mountEl.replaceChildren(root)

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

  const refreshChrome = () => {
    if (!editor || destroyed) return
    refreshToolbar(editor, root)
    queueMicrotask(() => {
      if (!destroyed) imageResize.syncImageOverlay()
    })
  }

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

  const handleFontError = error => {
    if (!destroyed) onError?.(error)
  }
  const markClean = () => {
    dirty = false
  }

  editor = createDocxEditor({
    container: surface,
    document: documentBytes,
    author,
    locale: "pt-BR",
    onFontError: handleFontError,
  })
  const pickers = createPickerController(layout)
  const imageResize = createImageResizeController({ editor, surface, imageOverlay, setStatus })
  const actions = createEditorActions({
    editor, layout, pickers, setStatus, refreshChrome,
    isDestroyed: () => destroyed, onSave, onExportPdf,
  })
  const fileActions = createFileActions({
    editor, fileInput: layout.fileInput, imageInput: layout.imageInput,
    setStatus, refreshChrome, markClean, onError,
  })
  cleanups.push(bindEditorEvents(layout, { ...actions, ...fileActions, ...imageResize }))

  const handleSelectionChange = () => {
    refreshChrome()
  }
  cleanups.push(editor.on("change", handleChange), editor.on("selectionChange", handleSelectionChange))
  const watchOpening = () => {
    const snapshot = editor.snapshot()
    if (snapshot.openFailure) {
      failReady(snapshot.openFailure)
      return
    }
    if (!snapshot.isOpening) {
      finishReady()
      return
    }
    offOpeningError = editor.on("error", failReady)
    const offOpeningChange = editor.on("change", () => {
      offOpeningChange()
      finishReady()
    })
    cleanups.push(offOpeningChange)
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
    markSaved: () => {
      markClean()
      refreshChrome()
    },
    destroy: () => {
      if (destroyed) return
      destroyed = true
      if (offOpeningError) offOpeningError()
      for (const off of cleanups.splice(0)) off()
      editor?.destroy()
      editor = null
    },
  }
}

window.createDocxEditorApp = createVanillaDocxEditor
window.dispatchEvent(new Event("docx-editor:ready"))
