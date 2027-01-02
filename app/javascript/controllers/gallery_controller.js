import {
    Controller
} from '@hotwired/stimulus'

/**
 * = Creative trainings gallery =
 *
 * Thumbnail grid + full-size image modal with prev/next navigation.
 * Item metadata is passed as a JSON array inside a <script type="application/json">
 * tag referenced by the 'items' target.
 *
 * Bootstrap 4 is available but its jQuery-based modal API is avoided here in
 * favour of direct class/style toggling (same approach as modal_controller's
 * fallback), so it also works without jQuery at all.
 *
 * == Targets ==
 * - items:      <script type="application/json"> element holding the items JSON
 * - modal:      the modal container element
 * - image:      the <img> showing the current full-size picture
 * - imageLink:  the link around the image, opening the original picture in a new tab
 * - position:   element receiving the "n / total" position among the items of the page
 * - caption:    element receiving the training date as title
 * - trainingBy: element receiving the 'training_by' value
 * - createdBy:  element receiving the 'created_by' value (as link when swimmer_url is present)
 * - descriptionSection: wrapper for the description buttons, shown only when the item has a description
 * - descriptionColumn:  the expandable column with the description; once expanded, it stays
 *                       so while browsing the other items
 * - description:        the <code> element holding the description text
 * - descriptionToggle:  the expand/collapse button for the description
 * - copyButton:         the copy-to-clipboard button for the description
 */
export default class extends Controller {
    static targets = [
        'items', 'modal', 'image', 'caption', 'trainingBy', 'createdBy',
        'descriptionSection', 'descriptionColumn', 'description', 'descriptionToggle', 'copyButton',
        'imageLink', 'position'
    ]

    connect() {
        this.items = JSON.parse(this.itemsTarget.textContent)
        this.currentIndex = 0
        this.descriptionExpanded = false
        this.opener = null
        this.boundKeydown = this.keydown.bind(this)
    }

    disconnect() {
        document.removeEventListener('keydown', this.boundKeydown)
        // An open modal must not leak its backdrop/scroll-lock across Turbo
        // page swaps (the element tree is replaced but <body> classes &
        // appended siblings would survive):
        document.body.classList.remove('modal-open')
        if (this.backdrop) {
            this.backdrop.remove()
            this.backdrop = null
        }
    }

    // Opens the modal at the clicked thumbnail index.
    // ('data-gallery-index-param' on the thumbnail carries the item position.)
    open(event) {
        event.preventDefault()
        this.opener = event.currentTarget
        this.currentIndex = parseInt(event.params.index, 10) || 0
        this.renderCurrent()
        this.showModal()
    }

    next(event) {
        if (event) {
            event.preventDefault()
        }
        if (this.items.length === 0) {
            return
        }
        this.currentIndex = (this.currentIndex + 1) % this.items.length
        this.renderCurrent()
    }

    previous(event) {
        if (event) {
            event.preventDefault()
        }
        if (this.items.length === 0) {
            return
        }
        this.currentIndex = (this.currentIndex - 1 + this.items.length) % this.items.length
        this.renderCurrent()
    }

    close(event) {
        if (event) {
            event.preventDefault()
        }
        this.hideModal()
    }

    // Closes the modal for a click outside of its content.
    closeOnBackdrop(event) {
        if (event.target === this.modalTarget) {
            this.hideModal()
        }
    }

    // The picture of the current item has been loaded (or it can't be).
    imageReady() {
        this.imageTarget.classList.remove('loading')
    }

    // Toggles the description column.
    toggleDescription(event) {
        event.preventDefault()
        this.descriptionExpanded = !this.descriptionExpanded
        this.renderDescriptionState()
    }

    // Copies the description text to the clipboard.
    // (Bound to the copy button beside the description block.)
    copyDescription(event) {
        event.preventDefault()
        const text = this.descriptionTarget.textContent
        this.writeClipboard(text).then(() => {
            this.flashCopied()
        }).catch(() => {
            this.flashCopyFailed()
        })
    }

    //-- internals --------------------------------------------------------

    renderCurrent() {
        const item = this.items[this.currentIndex]
        if (!item) {
            return
        }

        // Dim the previous picture until the new one is ready, so that it's never
        // mistaken for the one of the date in the title:
        if (this.imageTarget.getAttribute('src') !== item.full_url) {
            this.imageTarget.classList.add('loading')
            this.imageTarget.src = item.full_url
        }
        this.imageTarget.alt = item.alt
        this.imageLinkTarget.href = item.full_url
        this.captionTarget.textContent = item.date_title
        this.positionTarget.textContent = `${this.currentIndex + 1} / ${this.items.length}`
        this.trainingByTarget.textContent = item.training_by || ''

        // 'created_by' renders as a link to the swimmer's page when valid:
        if (item.swimmer_url) {
            const link = document.createElement('a')
            link.href = item.swimmer_url
            link.textContent = item.created_by
            this.createdByTarget.replaceChildren(link)
        } else {
            this.createdByTarget.textContent = item.created_by || ''
        }

        this.descriptionTarget.textContent = item.description || ''
        this.descriptionSectionTarget.classList.toggle('d-none', !item.description)
        this.renderDescriptionState()
    }

    // Shows the description column only when expanded and the current item has a description.
    renderDescriptionState() {
        const visible = this.descriptionExpanded && this.descriptionTarget.textContent !== ''
        this.descriptionColumnTarget.classList.toggle('collapsed-description', !visible)
        this.descriptionToggleTarget.setAttribute('aria-expanded', String(visible))
        this.descriptionToggleTarget.classList.toggle('active', visible)
    }

    showModal() {
        this.modalTarget.classList.add('show')
        this.modalTarget.style.display = 'block'
        this.modalTarget.setAttribute('aria-hidden', 'false')
        document.body.classList.add('modal-open')
        document.addEventListener('keydown', this.boundKeydown)
        this.modalTarget.focus()

        if (!this.backdrop) {
            this.backdrop = document.createElement('div')
            this.backdrop.className = 'modal-backdrop fade show'
            document.body.appendChild(this.backdrop)
        }
    }

    hideModal() {
        this.releaseFocusIfInside()
        this.modalTarget.classList.remove('show')
        this.modalTarget.style.display = 'none'
        this.modalTarget.setAttribute('aria-hidden', 'true')
        document.body.classList.remove('modal-open')
        document.removeEventListener('keydown', this.boundKeydown)

        if (this.backdrop) {
            this.backdrop.remove()
            this.backdrop = null
        }
        // Back to the thumbnail, for keyboard users:
        if (this.opener) {
            this.opener.focus({ preventScroll: true })
            this.opener = null
        }
    }

    keydown(event) {
        if (event.key === 'Escape') {
            this.close(event)
        } else if (event.key === 'ArrowRight') {
            this.next(event)
        } else if (event.key === 'ArrowLeft') {
            this.previous(event)
        }
    }

    releaseFocusIfInside() {
        const activeElement = document.activeElement
        if (activeElement && this.modalTarget.contains(activeElement) && typeof activeElement.blur === 'function') {
            activeElement.blur()
        }
    }

    writeClipboard(text) {
        if (navigator.clipboard && window.isSecureContext !== false) {
            return navigator.clipboard.writeText(text)
        }

        // Fallback for non-secure contexts / older browsers:
        return new Promise((resolve, reject) => {
            const helper = document.createElement('textarea')
            helper.value = text
            helper.style.position = 'absolute'
            helper.style.left = '-9999px'
            document.body.appendChild(helper)
            helper.select()
            try {
                if (document.execCommand('copy')) {
                    resolve()
                } else {
                    reject(new Error('document.execCommand("copy") returned false'))
                }
            } catch (err) {
                reject(err)
            } finally {
                helper.remove()
            }
        })
    }

    flashCopied() {
        if (!this.hasCopyButtonTarget) {
            return
        }
        const button = this.copyButtonTarget
        const icon = button.querySelector('i')
        const originalText = button.textContent
        button.classList.add('text-success')
        if (icon) {
            icon.classList.replace('fa-clipboard', 'fa-check')
        } else {
            button.textContent = '✓'
        }
        window.setTimeout(() => {
            button.classList.remove('text-success')
            if (icon) {
                icon.classList.replace('fa-check', 'fa-clipboard')
            } else {
                button.textContent = originalText
            }
        }, 1200)
    }

    flashCopyFailed() {
        if (!this.hasCopyButtonTarget) {
            return
        }
        const button = this.copyButtonTarget
        const icon = button.querySelector('i')
        button.classList.add('text-danger')
        if (icon) {
            icon.classList.replace('fa-clipboard', 'fa-times')
        }
        window.setTimeout(() => {
            button.classList.remove('text-danger')
            if (icon) {
                icon.classList.replace('fa-times', 'fa-clipboard')
            }
        }, 1200)
    }
}
