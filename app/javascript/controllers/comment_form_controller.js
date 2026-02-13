import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["author", "content", "counter", "submit", "query"]
  static values = { max: Number, minAuthor: Number }

  connect() {
    this.searchInput = this.findSearchInput()
    this.boundSearchInput = this.syncQuery.bind(this)

    if (this.searchInput) {
      this.searchInput.addEventListener("input", this.boundSearchInput)
    }

    this.syncQuery()
    this.updateCounter()
    this.validate()
  }

  findSearchInput() {
    const board = this.element.closest("[data-comment-board]") || document
    return board.querySelector("[data-search-target='input']")
  }

  disconnect() {
    if (this.searchInput && this.boundSearchInput) {
      this.searchInput.removeEventListener("input", this.boundSearchInput)
    }
  }

  onContentInput() {
    this.updateCounter()
  }

  syncQuery() {
    if (!this.hasQueryTarget || !this.searchInput) return
    this.queryTarget.value = this.searchInput.value || ""
  }

  updateCounter() {
    if (!this.hasCounterTarget) return

    const len = (this.contentTarget.value || "").length
    this.counterTarget.textContent = `${len}/${this.maxValue}`
  }

  validate() {
    const authorLen = (this.authorTarget.value || "").trim().length
    const content = this.contentTarget.value || ""
    const contentLen = content.length
    const hasContent = content.trim().length > 0

    const okAuthor = authorLen >= this.minAuthorValue
    const okContent = hasContent && contentLen <= this.maxValue

    this.submitTarget.disabled = !(okAuthor && okContent)
  }
}
