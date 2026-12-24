import { Controller } from '@hotwired/stimulus'

/**
 * = Calendar::MonthComponent StimulusJS controller =
 *
 * Filters the list of meetings below the month grid by the selected day.
 *
 * All the localized text is rendered by the server: here we just move it around.
 * Without this controller, the page shows the list for the whole month.
 *
 * == Targets ==
 * @param {String} 'data-calendar-month-target': 'day' day cells belonging to the month, each one having:
 *                 - 'data-date': ISO date of the day;
 *                 - 'data-heading': list heading to be displayed when the day is selected;
 *                 - a '.cal-day-num' button with the day number, whose 'aria-pressed' reflects the selection
 * @param {String} 'data-calendar-month-target': 'card' meeting cards of the list, with their meeting days
 *                 as a space-separated list of ISO dates ('data-days')
 * @param {String} 'data-calendar-month-target': 'heading' heading of the list
 * @param {String} 'data-calendar-month-target': 'showAll' button that clears the selection
 * @param {String} 'data-calendar-month-target': 'empty' message displayed when there are no meetings in the list
 *
 * == Values ==
 * @param {String} 'data-calendar-month-heading-value' heading for the whole month
 * @param {String} 'data-calendar-month-selected-value' ISO date of the selected day, blank for the whole month
 *                 (set by the controller itself, never by the server)
 *
 * == Actions:
 * - 'selectDay' on the day cells: selects the day or clears the selection if it's already selected
 *   (the clicks on the day number, including the ones made with the keyboard, just bubble up to the cell)
 * - 'openMeeting' on the chips: selects the day of the chip & expands the card of its meeting
 *   (not on touch screens, where the chips ignore the pointer and the tap goes to the day cell: see calendars.scss)
 * - 'showAll': clears the selection
 *
 * @author Steve A.
 */
export default class extends Controller {
  static targets = ['day', 'card', 'heading', 'showAll', 'empty']
  static values = { heading: String, selected: String }

  /**
   * Sets up the initial selection: the current day if it has any meetings, or the whole month otherwise.
   * When the page is restored from the Turbo cache the last selection is still there, so we keep it.
   */
  connect () {
    this.select(this.hasSelectedValue ? this.selectedValue : this.defaultDate())
  }
  // ---------------------------------------------------------------------------

  selectDay (event) {
    // Chips are inside the cells but have their own action:
    if (event.target.closest('.cal-chip')) {
      return
    }

    const date = event.currentTarget.dataset.date
    if (date === this.selectedValue) {
      this.showAll()
    } else {
      this.select(date)
      // On phones the list may be below the fold when the month is crowded:
      this.scrollTo(this.cardTargets.find((card) => !card.classList.contains('d-none')) || this.emptyTarget)
    }
  }

  openMeeting (event) {
    const { date, meetingId } = event.currentTarget.dataset
    const card = this.cardTargets.find((node) => node.dataset.meetingId === meetingId)

    this.select(date)
    if (card) {
      this.expand(card)
    }
  }

  showAll () {
    this.select('')
  }
  // ---------------------------------------------------------------------------

  /**
   * Updates the page for the specified ISO date (blank for the whole month).
   */
  select (date) {
    this.selectedValue = date

    let heading = this.headingValue
    this.dayTargets.forEach((day) => {
      const isSelected = day.dataset.date === date
      day.classList.toggle('cal-day--selected', isSelected)
      day.querySelector('.cal-day-num').setAttribute('aria-pressed', isSelected)
      if (isSelected) {
        heading = day.dataset.heading
      }
    })

    let visibleCards = 0
    this.cardTargets.forEach((card) => {
      const isVisible = date === '' || card.dataset.days.split(' ').includes(date)
      card.classList.toggle('d-none', !isVisible)
      visibleCards += isVisible ? 1 : 0
    })

    this.headingTarget.textContent = heading
    this.showAllTarget.classList.toggle('d-none', date === '')
    this.emptyTarget.classList.toggle('d-none', visibleCards > 0)
  }

  /**
   * Expands the details of the specified card, scrolling it into view only when fully expanded
   * (its actual height is not known before that).
   */
  expand (card) {
    const body = window.jQuery(card).find('.collapse, .collapsing')

    if (body.hasClass('show')) {
      this.scrollTo(card)
    } else {
      body.one('shown.bs.collapse', () => this.scrollTo(card)).collapse('show')
    }
  }

  /**
   * Scrolls the page just enough to make the whole node visible (does nothing if it already is).
   */
  scrollTo (node) {
    node.scrollIntoView({ block: 'nearest', behavior: 'smooth' })
  }

  /**
   * Returns the date of the current day if it's displayed and has at least a meeting; blank otherwise.
   */
  defaultDate () {
    const today = this.dayTargets.find((day) => day.classList.contains('cal-day--today'))
    return today && today.querySelector('.cal-chip') ? today.dataset.date : ''
  }
}
