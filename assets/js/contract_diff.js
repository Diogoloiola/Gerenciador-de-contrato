import {createTwoFilesPatch} from "diff"
import {html as renderDiff} from "diff2html"

const decodeBase64 = value => {
  const bytes = Uint8Array.from(atob(value), character => character.charCodeAt(0))
  return new TextDecoder().decode(bytes)
}

// Terminate every document line, including a final empty paragraph.
const normalizeFinalNewline = value => value === "" ? value : `${value}\n`

const ContractDiff = {
  mounted() {
    this.draw()
  },

  updated() {
    this.draw()
  },

  destroyed() {
    this.renderId = null
  },

  draw() {
    const oldText = normalizeFinalNewline(decodeBase64(this.el.dataset.oldText))
    const newText = normalizeFinalNewline(decodeBase64(this.el.dataset.newText))
    const renderId = Symbol("contract-diff")
    this.renderId = renderId

    createTwoFilesPatch("Versão de origem", "Versão de destino", oldText, newText, "", "", {
      context: 3,
      callback: patch => {
        if (this.renderId !== renderId) return

        this.el.innerHTML = renderDiff(patch, {
          colorScheme: "light",
          diffStyle: "word",
          drawFileList: false,
          matching: "lines",
          outputFormat: this.el.dataset.mode === "split" ? "side-by-side" : "line-by-line",
          wrapLines: true,
        })
      },
    })
  },
}

export default ContractDiff
