import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  dismiss(event) {
    this.element.querySelectorAll("details[open]").forEach((menu) => {
      if (!menu.contains(event.target) || event.target.closest("a, button")) menu.open = false
    })
  }

  close() {
    this.element.querySelectorAll("details[open]").forEach((menu) => {
      if (menu.contains(document.activeElement)) menu.querySelector("summary").focus()
      menu.open = false
    })
  }
}
