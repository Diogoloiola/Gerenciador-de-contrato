import {Editor} from "@tiptap/core"
import {StarterKit} from "@tiptap/starter-kit"
import {TableKit} from "@tiptap/extension-table"
import {TextAlign} from "@tiptap/extension-text-align"

const command = (editor, name) => {
  const chain = editor.chain().focus()

  switch (name) {
    case "bold": return chain.toggleBold().run()
    case "italic": return chain.toggleItalic().run()
    case "underline": return chain.toggleUnderline().run()
    case "strike": return chain.toggleStrike().run()
    case "heading-1": return chain.toggleHeading({level: 1}).run()
    case "heading-2": return chain.toggleHeading({level: 2}).run()
    case "bullet-list": return chain.toggleBulletList().run()
    case "ordered-list": return chain.toggleOrderedList().run()
    case "blockquote": return chain.toggleBlockquote().run()
    case "align-left": return chain.setTextAlign("left").run()
    case "align-center": return chain.setTextAlign("center").run()
    case "align-right": return chain.setTextAlign("right").run()
    case "align-justify": return chain.setTextAlign("justify").run()
    case "insert-table": return chain.insertTable({rows: 3, cols: 3, withHeaderRow: true}).run()
    case "add-row": return chain.addRowAfter().run()
    case "add-column": return chain.addColumnAfter().run()
    case "delete-table": return chain.deleteTable().run()
    case "undo": return chain.undo().run()
    case "redo": return chain.redo().run()
    case "link": {
      const previous = editor.getAttributes("link").href || "https://"
      const href = window.prompt("Endereço do link", previous)
      if (href === null) return false
      if (href.trim() === "") return chain.unsetLink().run()
      return chain.extendMarkRange("link").setLink({href: href.trim(), target: "_blank"}).run()
    }
  }
}

const active = (editor, name) => {
  switch (name) {
    case "bold": return editor.isActive("bold")
    case "italic": return editor.isActive("italic")
    case "underline": return editor.isActive("underline")
    case "strike": return editor.isActive("strike")
    case "heading-1": return editor.isActive("heading", {level: 1})
    case "heading-2": return editor.isActive("heading", {level: 2})
    case "bullet-list": return editor.isActive("bulletList")
    case "ordered-list": return editor.isActive("orderedList")
    case "blockquote": return editor.isActive("blockquote")
    case "link": return editor.isActive("link")
    default: return false
  }
}

const ContractEditor = {
  mounted() {
    this.input = this.el.querySelector("[data-editor-input]")
    this.surface = this.el.querySelector("[data-editor-surface]")

    let content
    try {
      content = JSON.parse(this.input.value)
    } catch (_error) {
      content = {type: "doc", content: [{type: "paragraph"}]}
    }

    this.editor = new Editor({
      element: this.surface,
      content,
      extensions: [
        StarterKit.configure({link: {openOnClick: false}}),
        TableKit.configure({table: {resizable: true}}),
        TextAlign.configure({types: ["heading", "paragraph"]}),
      ],
      editorProps: {
        attributes: {
          class: "contract-editor-content min-h-[28rem] focus:outline-none",
          "aria-label": "Conteúdo do contrato",
        },
      },
      onUpdate: ({editor}) => this.sync(editor),
      onSelectionUpdate: () => this.refreshToolbar(),
    })

    this.handlers = []
    this.el.querySelectorAll("[data-editor-command]").forEach(button => {
      const handler = event => {
        event.preventDefault()
        command(this.editor, button.dataset.editorCommand)
        this.sync(this.editor)
        this.refreshToolbar()
      }
      button.addEventListener("click", handler)
      this.handlers.push([button, handler])
    })
    this.refreshToolbar()
  },

  sync(editor) {
    this.input.value = JSON.stringify(editor.getJSON())
    this.input.dispatchEvent(new Event("input", {bubbles: true}))
  },

  refreshToolbar() {
    this.el.querySelectorAll("[data-editor-command]").forEach(button => {
      const enabled = active(this.editor, button.dataset.editorCommand)
      button.classList.toggle("bg-slate-900", enabled)
      button.classList.toggle("text-white", enabled)
    })
  },

  destroyed() {
    this.handlers?.forEach(([button, handler]) => button.removeEventListener("click", handler))
    this.editor?.destroy()
  },
}

export default ContractEditor
