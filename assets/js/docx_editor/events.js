export function bindEditorEvents(layout, handlers) {
  const { root, toolbar, menubar, fileInput, imageInput, tableGrid, chartPicker, imageOverlay } = layout
  const {
    handleToolbarClick, handleValueChange, handleValueKeydown,
    handleMenuClick, handleDocumentClick, handleTablePointer,
    handleChartClick, handleTableClick, handleTableKeydown,
    handleShortcut, handleFileChange, handleImageChange,
    handleImageResizeStart, handleImageResizeMove, handleImageResizeEnd,
    syncImageOverlay,
  } = handlers
  const cleanups = []
  const preventButtonBlur = event => {
    if (event.target.closest("button")) event.preventDefault()
  }
  const listen = (target, event, handler, options) => {
    target.addEventListener(event, handler, options)
    cleanups.push(() => target.removeEventListener(event, handler, options))
  }
  listen(toolbar, "mousedown", preventButtonBlur)
  listen(toolbar, "click", handleToolbarClick)
  listen(toolbar, "change", handleValueChange)
  listen(toolbar, "keydown", handleValueKeydown)
  listen(menubar, "mousedown", preventButtonBlur)
  listen(menubar, "click", handleMenuClick)
  listen(fileInput, "change", handleFileChange)
  listen(imageInput, "change", handleImageChange)
  listen(tableGrid, "mousedown", preventButtonBlur)
  listen(tableGrid, "mouseover", handleTablePointer)
  listen(tableGrid, "focusin", handleTablePointer)
  listen(tableGrid, "click", handleTableClick)
  listen(tableGrid, "keydown", handleTableKeydown)
  listen(chartPicker, "mousedown", preventButtonBlur)
  listen(chartPicker, "click", handleChartClick)
  listen(imageOverlay, "pointerdown", handleImageResizeStart)
  listen(window, "pointermove", handleImageResizeMove)
  listen(window, "pointerup", handleImageResizeEnd)
  listen(root, "scroll", syncImageOverlay, true)
  listen(window, "resize", syncImageOverlay)
  listen(document, "pointerdown", handleDocumentClick)
  listen(document, "keydown", handleShortcut)

  return () => {
    for (const cleanup of cleanups.splice(0)) cleanup()
  }
}
