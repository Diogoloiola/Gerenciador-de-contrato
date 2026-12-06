import { createElement } from "./dom"

export function createButton(attributes = {}, children = []) {
  return createElement("button", { type: "button", ...attributes }, children)
}

export function createStepper({ control, decreaseButton, increaseButton }) {
  return createElement("span", { class: "vde-stepper" }, [
    decreaseButton,
    control,
    increaseButton,
  ])
}
