import { Controller } from "@hotwired/stimulus"

// Progressive enhancement for the Add Finished Stock form. The first per-color
// size grid is server-rendered (so the form works without JS); this controller
// clones it to add further colors, re-indexing the purchase[colors][N][...]
// field names so an uneven multi-color purchase can be entered in one go.
//
// Targets:
//   blocks — container holding the per-color blocks
//   block  — a single per-color block (color select + size-quantity grid)
//
// Action:
//   data-action="stock-builder#addColor" on the "+ Add another color" button
export default class extends Controller {
  static targets = ["blocks", "block"]

  addColor(event) {
    event.preventDefault()
    const index = this.blockTargets.length
    const clone = this.blockTargets[0].cloneNode(true)

    clone.querySelectorAll("input, select").forEach((el) => {
      if (el.name) {
        el.name = el.name.replace(/purchase\[colors\]\[\d+\]/, `purchase[colors][${index}]`)
      }
      el.removeAttribute("id") // avoid duplicate ids across cloned blocks
      if (el.tagName === "SELECT") el.selectedIndex = 0
      if (el.type === "number") el.value = "0"
    })

    this.blocksTarget.appendChild(clone)
  }
}
