import { Controller } from "@hotwired/stimulus"

// Shows only the fields and help text that apply to the selected provider on
// the admin channel form.
//
// Usage:
//   <form data-controller="channel-form">
//     <select data-channel-form-target="provider" data-action="channel-form#update">
//     <div data-channel-form-target="section" data-providers="whatsapp tiktok">
//     <span data-channel-form-target="text" data-text-for-tiktok="Refresh token">Bot token</span>
//
// A section/field with data-providers is visible only for those providers.
// A text target shows data-text-for-<provider> when present, else its
// original content. Hidden inputs are still submitted, as before.
export default class extends Controller {
  static targets = ["provider", "section", "text", "placeholder"]

  connect() {
    this.textTargets.forEach((el) => { el.dataset.defaultText = el.textContent })
    this.placeholderTargets.forEach((el) => { el.dataset.defaultPlaceholder = el.placeholder })
    this.update()
  }

  update() {
    const provider = this.providerTarget.value
    this.sectionTargets.forEach((el) => {
      el.hidden = !el.dataset.providers.split(" ").includes(provider)
    })
    this.textTargets.forEach((el) => {
      el.textContent = el.dataset[this.camel(`textFor-${provider}`)] ?? el.dataset.defaultText
    })
    this.placeholderTargets.forEach((el) => {
      el.placeholder = el.dataset[this.camel(`placeholderFor-${provider}`)] ?? el.dataset.defaultPlaceholder
    })
  }

  camel(name) {
    return name.replace(/-(\w)/g, (_, c) => c.toUpperCase())
  }
}
