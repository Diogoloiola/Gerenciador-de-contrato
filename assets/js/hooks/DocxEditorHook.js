const DOCX_MIME = "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
const MAX_DOCX_BYTES = 15_000_000
let editorFactoryPromise

const loadEditorFactory = () => {
  editorFactoryPromise ||= import("../docx_editor/vanilla_editor")
  return editorFactoryPromise
}

const DocxEditorHook = {
  mounted() {
    this.editor = null
    this.dirty = false
    this.exporting = false
    this.pdfExporting = false
    this.loadToken = 0
    this.eventRefs = []

    this.beforeUnload = event => {
      if (!this.dirty) return
      event.preventDefault()
      event.returnValue = ""
    }

    this.eventRefs.push(
      this.handleEvent("docx:request-save", () => this.exportDocument()),
      this.handleEvent("docx:reload", payload => this.loadEditorDocument(payload.url)),
      this.handleEvent("docx:saved", () => this.markSaved()),
      this.handleEvent("docx:destroy", () => this.unmountEditor()),
    )
    window.addEventListener("beforeunload", this.beforeUnload)

    const url = this.el.dataset.documentUrl
    this.loadEditorDocument(url)
  },

  waitForEditorFactory() {
    if (typeof window.createDocxEditorApp === "function") return Promise.resolve()

    return new Promise((resolve, reject) => {
      const timeout = window.setTimeout(() => {
        reject(new Error("Editor indisponível"))
      }, 10_000)

      loadEditorFactory()
        .then(() => {
          window.clearTimeout(timeout)

          if (typeof window.createDocxEditorApp === "function") {
            resolve()
          } else {
            reject(new Error("Editor indisponível"))
          }
        })
        .catch(error => {
          window.clearTimeout(timeout)
          reject(error)
        })
    })
  },

  async loadDocument(url) {
    const token = ++this.loadToken

    try {
      await this.waitForEditorFactory()
      if (token !== this.loadToken) return

      const response = await fetch(url, {
        credentials: "same-origin",
      })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const bytes = new Uint8Array(await response.arrayBuffer())
      if (token !== this.loadToken) return

      this.mountEditor(bytes)
    } catch (error) {
      if (token !== this.loadToken) return
      this.pushEvent("docx_load_error", { reason: error.message || String(error) })
    }
  },

  async loadEditorDocument(url) {
    if (url) {
      await this.loadDocument(url)
      return
    }

    const token = ++this.loadToken

    try {
      await this.waitForEditorFactory()
      if (token !== this.loadToken) return
      this.mountEditor("blank")
    } catch (error) {
      if (token !== this.loadToken) return
      this.pushEvent("docx_load_error", { reason: error.message || String(error) })
    }
  },

  mountEditor(document) {
    if (typeof window.createDocxEditorApp !== "function") return

    const mountEl = this.el.querySelector("[data-docx-editor-mount]")
    if (!mountEl) {
      this.pushEvent("docx_load_error", { reason: "Editor indisponível" })
      return
    }

    if (this.editor) {
      this.editor.loadDocument(document)
      this.markSaved()
      return
    }

    this.editor = window.createDocxEditorApp({
      mountEl,
      document,
      title: this.el.dataset.title || "",
      author: this.el.dataset.author || "",
      onReady: () => this.pushEvent("docx_ready", {}),
      onSave: () => this.pushEvent("docx_save_requested", {}),
      onExportPdf: () => this.exportPdf(),
      onChange: () => {
        this.dirty = true
        this.pushEvent("docx_dirty", {})
      },
      onError: error => {
        this.pushEvent("docx_load_error", {
          reason: error?.message || error?.reason || String(error),
        })
      },
    })
  },

  async exportDocument() {
    if (this.exporting || !this.editor) return

    this.exporting = true
    try {
      const buffer = await this.editor.exportDocx()
      if (!buffer) {
        this.pushEvent("docx_save_error", { reason: "Nenhum documento carregado" })
        return
      }

      const liveViewRoot = this.el.closest("[data-phx-session]")
      const input = liveViewRoot?.querySelector('input[type="file"][name="docx"]')
      if (!input?.form) {
        throw new Error("Campo de upload não está associado ao formulário")
      }

      const file = new File(
        [buffer],
        `contrato-${this.el.dataset.versionId || "atual"}-editado.docx`,
        { type: DOCX_MIME },
      )

      if (file.size > MAX_DOCX_BYTES) {
        throw new Error("O documento excede o limite de 15 MB")
      }

      this.upload("docx", [file])
    } catch (error) {
      this.pushEvent("docx_save_error", { reason: error.message || String(error) })
    } finally {
      this.exporting = false
    }
  },

  async exportPdf() {
    if (this.pdfExporting || !this.editor) return

    const url = this.el.dataset.pdfUrl
    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    if (!url || !csrfToken) throw new Error("Exportação PDF indisponível")

    this.pdfExporting = true
    try {
      const html = await this.editor.exportPdfHtml()
      const response = await fetch(url, {
        method: "POST",
        credentials: "same-origin",
        headers: {
          "content-type": "text/html; charset=utf-8",
          "x-csrf-token": csrfToken,
        },
        body: html,
      })

      if (!response.ok) {
        const reason = await response.text()
        throw new Error(reason || `HTTP ${response.status}`)
      }

      const blob = await response.blob()
      const downloadUrl = URL.createObjectURL(blob)
      const link = document.createElement("a")
      link.href = downloadUrl
      link.download = response.headers.get("content-disposition")?.match(/filename="?([^";]+)"?/)?.[1] || "documento.pdf"
      document.body.append(link)
      link.click()
      link.remove()
      window.setTimeout(() => URL.revokeObjectURL(downloadUrl), 1_000)
    } finally {
      this.pdfExporting = false
    }
  },

  markSaved() {
    this.dirty = false
    this.editor?.markSaved?.()
  },

  unmountEditor() {
    this.loadToken += 1
    this.editor?.destroy()
    this.editor = null
    this.dirty = false
    this.exporting = false
    this.pdfExporting = false
  },

  destroyed() {
    window.removeEventListener("beforeunload", this.beforeUnload)
    this.eventRefs.forEach(ref => this.removeHandleEvent(ref))
    this.eventRefs = []
    this.unmountEditor()
  },
}

export default DocxEditorHook
