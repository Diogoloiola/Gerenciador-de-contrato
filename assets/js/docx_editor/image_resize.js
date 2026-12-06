import { computeImageResizeResult, cssPixelsToLayoutPoints, overlayFrameCssBox, overlayFrameToSheetCssPixels, resizePreservesAspect, selectedDrawingOverlayTargetOf } from "@docx-editor.dev/core/editor"
import { createElement } from "./dom"
import { createButton } from "./buttons"

const IMAGE_HANDLES = ["nw", "n", "ne", "e", "se", "s", "sw", "w"]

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

function createResizeHandle(handle, rect) {
  const [x, y] = handlePoint(handle)
  const button = createButton({
    "data-image-handle": handle,
    "aria-label": "Redimensionar imagem",
  })
  const left = rect.left + rect.width * x - 5
  const top = rect.top + rect.height * y - 5
  Object.assign(button.style, {
    left: `${left}px`,
    top: `${top}px`,
    cursor: handleCursor(handle),
  })
  return button
}

export function createImageResizeController({ editor, surface, imageOverlay, setStatus }) {
  let imageDrag = null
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
    const frameElement = createElement("div", { class: "vde-image-frame" })
    Object.assign(frameElement.style, {
      left: `${frame.left}px`, top: `${frame.top}px`,
      width: `${frame.width}px`, height: `${frame.height}px`,
      transform: frame.transform || "",
    })
    const handles = []
    if (target.canResize) {
      for (const handle of IMAGE_HANDLES) handles.push(createResizeHandle(handle, rect))
    }
    imageOverlay.replaceChildren(frameElement, ...handles)
    imageOverlay.hidden = false
  }
  const syncImageOverlay = () => {
    if (imageDrag) return
    const target = selectedDrawingOverlayTargetOf(editor?.surface || null)
    renderImageOverlay(target)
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
    const preserveAspect = resizePreservesAspect(
      imageDrag.handle, target.aspectLocked, event.shiftKey, target.textbox
    )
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
      preserveAspect,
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

    }
    if (resized.position?.horizontalEmu !== undefined) {
      command.horizontalEmu = resized.position.horizontalEmu
    }
    if (resized.position?.verticalEmu !== undefined) {
      command.verticalEmu = resized.position.verticalEmu
    }
    imageDrag = null
    const result = editor.exec(command)
    setStatus(result.ok ? "" : result.reason || "Não foi possível redimensionar a imagem")
    syncImageOverlay()
  }
  return { syncImageOverlay, handleImageResizeStart, handleImageResizeMove, handleImageResizeEnd }
}
