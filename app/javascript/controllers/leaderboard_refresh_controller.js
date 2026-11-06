import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String }

  connect() {
    this.timer = window.setInterval(() => this.refresh(), 15000)
  }

  disconnect() {
    window.clearInterval(this.timer)
  }

  refresh() {
    if (document.hidden || this.frameTarget.hasAttribute("busy")) return

    if (this.frameTarget.src) {
      this.frameTarget.reload()
    } else {
      this.frameTarget.src = this.urlValue
    }
  }

  navigate(event) {
    // A revoked role or expired session redirects outside the leaderboard frame.
    event.preventDefault()
    event.detail.visit(event.detail.response)
  }
}
