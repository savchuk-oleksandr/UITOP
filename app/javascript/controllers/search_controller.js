import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "input", "loading", "empty"]
  static values = { frameId: String }

  connect() {
    this.debounceTimer = null
    this.pendingSubmissions = 0
    this.frame = document.getElementById(this.frameIdValue)
    this.boundFrameLoad = this.onFrameLoad.bind(this)
    this.boundSubmitStart = this.onSubmitStart.bind(this)
    this.boundSubmitEnd = this.onSubmitEnd.bind(this)
    this.observer = null

    if (this.frame) {
      this.frame.addEventListener("turbo:frame-load", this.boundFrameLoad)
      this.observer = new MutationObserver(() => this.syncEmptyState())
      this.observer.observe(this.frame, { childList: true, subtree: true })
    }
    if (this.hasFormTarget) {
      this.formTarget.addEventListener("turbo:submit-start", this.boundSubmitStart)
      this.formTarget.addEventListener("turbo:submit-end", this.boundSubmitEnd)
    }

    this.syncEmptyState()
  }

  disconnect() {
    clearTimeout(this.debounceTimer)

    if (this.frame && this.boundFrameLoad) {
      this.frame.removeEventListener("turbo:frame-load", this.boundFrameLoad)
    }
    if (this.hasFormTarget) {
      this.formTarget.removeEventListener("turbo:submit-start", this.boundSubmitStart)
      this.formTarget.removeEventListener("turbo:submit-end", this.boundSubmitEnd)
    }
    if (this.observer) {
      this.observer.disconnect()
      this.observer = null
    }
  }

  onInput() {
    if (!this.hasFormTarget) return

    clearTimeout(this.debounceTimer)

    this.debounceTimer = setTimeout(() => {
      this.formTarget.requestSubmit()
    }, 300)
  }

  showLoading() {
    if (!this.hasLoadingTarget) return
    this.loadingTarget.hidden = false
  }

  hideLoading() {
    if (!this.hasLoadingTarget) return
    this.loadingTarget.hidden = true
  }

  onSubmitStart() {
    this.pendingSubmissions += 1
    this.showLoading()
  }

  onSubmitEnd() {
    this.pendingSubmissions = Math.max(0, this.pendingSubmissions - 1)
    if (this.pendingSubmissions === 0) {
      this.hideLoading()
    }
  }

  onFrameLoad() {
    this.syncEmptyState()
    this.ensureLatestResults()
  }

  syncEmptyState() {
    if (!this.frame || !this.hasEmptyTarget) return
    const items = this.frame.querySelectorAll("turbo-frame[data-comment-item]")
    this.emptyTarget.hidden = items.length !== 0
  }

  ensureLatestResults() {
    if (!this.frame || !this.hasInputTarget || !this.hasFormTarget) return

    const queryMarker = this.frame.querySelector("[data-search-current-query]")
    if (!queryMarker) return

    const renderedQuery = (queryMarker.dataset.searchCurrentQuery || "").trim()
    const currentQuery = (this.inputTarget.value || "").trim()
    if (renderedQuery === currentQuery) return

    this.showLoading()
    this.formTarget.requestSubmit()
  }
}
