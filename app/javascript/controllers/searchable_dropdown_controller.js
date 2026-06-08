import { Controller } from "@hotwired/stimulus"

// Enhances a <select> element into a type-to-search dropdown.
// Port of the mockup's enhanceSearchable() function.
//
// Targets:
//   select  — the underlying <select> element (hidden)
//   button  — the visible trigger button showing current selection
//   panel   — the dropdown panel (shown/hidden)
//   search  — the text input inside the panel for filtering
//   list    — the container div for rendered option items
//
// Usage:
//   <div data-controller="searchable-dropdown">
//     <select data-searchable-dropdown-target="select">...</select>
//     <button type="button" data-searchable-dropdown-target="button" data-action="click->searchable-dropdown#handleToggle"></button>
//     <div data-searchable-dropdown-target="panel">
//       <input data-searchable-dropdown-target="search" data-action="input->searchable-dropdown#handleSearch">
//       <div data-searchable-dropdown-target="list"></div>
//     </div>
//   </div>

export default class extends Controller {
  static targets = ["select", "button", "panel", "search", "list"]

  connect() {
    this.#refreshButton()
    this.#buildList("")
    this.#boundHandleOutsideClick = this.handleOutsideClick.bind(this)
    document.addEventListener("click", this.#boundHandleOutsideClick)
    // Delegate option clicks on the stable list container (not per-node), so the
    // listener has a single bound reference that disconnect() can cleanly remove.
    if (this.hasListTarget) {
      this.#boundHandleSelect = this.handleSelect.bind(this)
      this.listTarget.addEventListener("click", this.#boundHandleSelect)
    }
  }

  disconnect() {
    document.removeEventListener("click", this.#boundHandleOutsideClick)
    if (this.hasListTarget && this.#boundHandleSelect) {
      this.listTarget.removeEventListener("click", this.#boundHandleSelect)
    }
  }

  handleToggle() {
    if (this.panelTarget.classList.contains("open")) {
      this.#close()
    } else {
      this.#open()
    }
  }

  handleSearch() {
    this.#buildList(this.searchTarget.value)
  }

  handleSelect(event) {
    // Delegated: find the clicked option item within the list.
    const option = event.target.closest("[data-value]")
    if (!option || !this.listTarget.contains(option)) return
    this.selectTarget.value = option.dataset.value
    this.#refreshButton()
    this.#close()
    this.selectTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  handleOutsideClick(event) {
    if (!this.element.contains(event.target)) {
      this.#close()
    }
  }

  // Private

  #open() {
    this.#buildList("")
    this.searchTarget.value = ""
    this.panelTarget.classList.add("open")
    this.searchTarget.focus()
  }

  #close() {
    this.panelTarget.classList.remove("open")
  }

  #refreshButton() {
    if (!this.hasSelectTarget) return
    const select = this.selectTarget
    const selected = select.options[select.selectedIndex]
    this.buttonTarget.textContent = selected ? selected.text : ""
  }

  #buildList(filter) {
    if (!this.hasListTarget || !this.hasSelectTarget) return
    const list = this.listTarget
    list.innerHTML = ""
    const query = (filter || "").toLowerCase()
    const select = this.selectTarget
    let shown = 0

    Array.from(select.options).forEach((opt) => {
      if (opt.value === "__add") return
      if (!opt.text.toLowerCase().includes(query)) return

      const item = document.createElement("div")
      item.className = "ss-opt" + (opt.selected ? " active" : "")
      item.textContent = opt.text
      item.dataset.value = opt.value
      list.appendChild(item)
      shown++
    })

    if (shown === 0) {
      const empty = document.createElement("div")
      empty.className = "ss-empty"
      empty.textContent = "No matches"
      list.appendChild(empty)
    }

    const addOpt = Array.from(select.options).find((o) => o.value === "__add")
    if (addOpt) {
      const addItem = document.createElement("div")
      addItem.className = "ss-opt ss-add"
      addItem.textContent = addOpt.text
      addItem.dataset.value = "__add"
      list.appendChild(addItem)
    }
  }

  #boundHandleOutsideClick = null
  #boundHandleSelect = null
}
