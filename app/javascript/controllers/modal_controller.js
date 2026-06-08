import { Controller } from "@hotwired/stimulus"

// Controls a modal/overlay: open, close via backdrop click, Escape key, and close button.
// Port of the mockup's modal open/close logic.
//
// Targets:
//   overlay  — the full-screen backdrop element (add/remove "show" class)
//   modal    — the modal box itself (optional; used for backdrop-click discrimination)
//
// Actions wired in HTML:
//   data-action="click->modal#handleOpen"        — on trigger buttons/links
//   data-action="click->modal#handleClose"       — on close (×) and Cancel buttons
//   data-action="click->modal#handleBackdropClick" — on the overlay element itself
//
// Turbo-first: forms inside the modal submit via Turbo — no fetch/XHR added here.
//
// Usage:
//   <div data-controller="modal">
//     <div data-modal-target="overlay" data-action="click->modal#handleBackdropClick">
//       <div data-modal-target="modal">
//         <button data-action="click->modal#handleClose">×</button>
//         <%= turbo_frame_tag "modal_content" do %>
//           <%= form_with ... do |f| %> ... <% end %>
//         <% end %>
//       </div>
//     </div>
//     <button data-action="click->modal#handleOpen">Open</button>
//   </div>

export default class extends Controller {
  static targets = ["overlay", "modal"]

  connect() {
    this.#boundHandleKeydown = this.handleKeydown.bind(this)
    document.addEventListener("keydown", this.#boundHandleKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.#boundHandleKeydown)
  }

  handleOpen(event) {
    event.preventDefault()
    this.overlayTarget.classList.add("show")
  }

  handleClose(event) {
    event.preventDefault()
    this.#close()
  }

  handleKeydown(event) {
    if (event.key === "Escape") {
      this.#close()
    }
  }

  handleBackdropClick(event) {
    // Only close if the click landed directly on the overlay, not on the modal itself
    if (event.target === this.overlayTarget) {
      this.#close()
    }
  }

  // Private

  #close() {
    this.overlayTarget.classList.remove("show")
  }

  #boundHandleKeydown = null
}
