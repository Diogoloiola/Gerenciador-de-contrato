import { DEFAULT_IMAGE_RESOURCE_LIMITS, sniffImageMime, validateRasterHeader, executeImageCommand } from "@docx-editor.dev/core/editor"

const IMAGE_MIMES = new Set(["image/png", "image/jpeg", "image/gif"])
function pixelsToPoints(pixels, dpi) {
  const points = pixels * 72 / dpi
  const rounded = Math.round(points * 100) / 100
  return Math.max(1, rounded)
}

function normalizeImage(bytes) {
  const limits = DEFAULT_IMAGE_RESOURCE_LIMITS
  if (!bytes.byteLength || bytes.byteLength > limits.maxEncodedBytes) return null
  const mime = sniffImageMime(bytes)
  if (!IMAGE_MIMES.has(mime)) return null
  const header = validateRasterHeader(bytes, mime)
  if (!header) return null
  const pixelCount = header.pixelWidth * header.pixelHeight
  if (pixelCount > limits.maxPixels) return null
  if (header.pixelWidth > limits.maxDimension) return null
  if (header.pixelHeight > limits.maxDimension) return null
  const dpiX = header.dpiX || 96
  const dpiY = header.dpiY || 96
  return {
    bytes, mime,
    widthPoints: pixelsToPoints(header.pixelWidth, dpiX),
    heightPoints: pixelsToPoints(header.pixelHeight, dpiY),
  }
}

export function createFileActions({ editor, fileInput, imageInput, setStatus, refreshChrome, markClean, onError }) {
  const handleFileChange = async () => {
    const [file] = fileInput.files
    if (!file || !editor) return
    try {
      const buffer = await file.arrayBuffer()
      editor.load(new Uint8Array(buffer))
      markClean()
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
      const buffer = await file.arrayBuffer()
      const image = normalizeImage(new Uint8Array(buffer))
      if (!image) {
        setStatus("Use uma imagem PNG, JPEG ou GIF válida dentro dos limites suportados.")
        return
      }
      const command = {
        type: "insertImage",
        data: image.bytes,
        mime: image.mime,
        widthPoints: image.widthPoints,
        heightPoints: image.heightPoints,
      }
      const result = await executeImageCommand(editor, command)
      setStatus(result.ok ? "" : result.reason || "Não foi possível inserir a imagem")
      if (result.ok) editor.focus()
    } catch (error) {
      onError?.(error)
    } finally {
      imageInput.value = ""
    }
  }
  return { handleFileChange, handleImageChange }
}
