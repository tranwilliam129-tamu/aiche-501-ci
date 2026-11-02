import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select", "newMajorField", "newMajor"]
  static values = { add: String }

  connect() {
    this.toggle()
  }

  toggle() {
    const addingMajor = this.selectTarget.value === this.addValue
    this.newMajorFieldTarget.hidden = !addingMajor
    this.newMajorTarget.required = addingMajor
  }
}
