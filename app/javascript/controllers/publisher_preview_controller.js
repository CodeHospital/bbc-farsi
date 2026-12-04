import { Controller } from "@hotwired/stimulus"

// Shows the hashtags of the publisher picked in a <select>. Each option
// carries its own in data-hashtags (worked out on the server).
//
//   <div data-controller="publisher-preview">
//     <select data-publisher-preview-target="select" data-action="publisher-preview#update">…</select>
//     <span data-publisher-preview-target="output"></span>
export default class extends Controller {
  static targets = ["select", "output"]

  connect() { this.update() }

  update() {
    const option = this.selectTarget.selectedOptions[0]
    this.outputTarget.textContent = option?.dataset.hashtags || this.outputTarget.dataset.blankText || ""
  }
}
