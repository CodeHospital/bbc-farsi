import { Controller } from "@hotwired/stimulus"

// Submits its form as soon as a filter changes (selects, switches), so the
// filter bar needs no Apply button. Text fields still submit on Enter.
//   <form data-controller="auto-submit" data-action="change->auto-submit#submit">
export default class extends Controller {
  submit(event) {
    if (event?.target?.type === "text" || event?.target?.type === "search") return
    // A feed from another publisher would match nothing: start that pick over.
    if (event?.target?.name === "publisher_id") {
      const feedSelect = this.element.querySelector("select[name=feed_id]")
      if (feedSelect) feedSelect.value = ""
    }
    this.element.requestSubmit()
  }
}
