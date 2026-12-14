import {
    Controller
} from '@hotwired/stimulus'
import {
    Chart
} from 'chart.js'
// (Importing the base chart controller also registers the Chart.js components)
import {
    CHART_COLORS,
    formatTiming
} from 'controllers/chart_controller'

// Single-hue design: the best-to-worst range is a light band between two thin edges,
// the average is a thicker neutral line drawn on top of it.
const RANGE_COLOR = CHART_COLORS.blue
const RANGE_FILL = 'rgba(0, 123, 255, 0.15)'
const AVERAGE_COLOR = CHART_COLORS.greydark
const GRID_COLOR = 'rgba(0, 0, 0, 0.08)'
// Legend position of each dataset (datasets are: best, worst, average)
const LEGEND_RANK = [0, 2, 1]

/**
 * = Swimmer season trend chart - StimulusJS controller =
 *
 * Draws best, average and worst timing of a single event for each season (oldest first),
 * with the area between best and worst filled. A season with a single swim collapses to a dot;
 * a season without results leaves a gap.
 *
 * The chart is created the first time its container becomes visible, since it's usually
 * rendered inside a collapsed row.
 *
 * == Targets ==
 * @param {String} 'data-season-trend-chart-target': 'canvas' => the target canvas
 *
 * == Values ==
 * @param {Array} 'data-season-trend-chart-points-value' (required)
 *                one Object for each season: { season, count, best, avg, worst };
 *                timings in hundredths of a second, null when the season has no results
 *
 * @param {Object} 'data-season-trend-chart-labels-value' (optional)
 *                 localized labels: { best, avg, worst, swims, title }
 *
 * == Status ==
 * Sets 'data-chart-status' ('pending', 'ready' or 'error') and 'data-chart-ready' on the
 * controller element, as the base chart controller does.
 */
export default class extends Controller {
    static targets = ['canvas']
    static values = {
        points: Array,
        labels: Object
    }

    initialize() {
        this.chartInstance = null
        this.observer = null
    }

    connect() {
        this.setChartStatus('pending')
        if (!this.hasCanvasTarget || !this.hasPointsValue) {
            return
        }
        if (typeof IntersectionObserver === 'undefined') {
            this.draw()
            return
        }

        this.observer = new IntersectionObserver((entries) => {
            if (entries.some(entry => entry.isIntersecting)) {
                this.draw()
            }
        })
        this.observer.observe(this.element)
    }

    disconnect() {
        this.stopObserving()
        if (this.chartInstance) {
            this.chartInstance.destroy()
        }
        this.chartInstance = null
    }

    stopObserving() {
        if (this.observer) {
            this.observer.disconnect()
        }
        this.observer = null
    }

    setChartStatus(status, errorMessage = null) {
        this.element.dataset.chartStatus = status
        this.element.dataset.chartReady = status === 'ready' ? 'true' : 'false'
        if (errorMessage) {
            this.element.dataset.chartError = errorMessage
        } else {
            delete this.element.dataset.chartError
        }
    }
    // ---------------------------------------------------------------------------

    /**
     * Creates the chart (once).
     */
    draw() {
        this.stopObserving()
        if (this.chartInstance) {
            return
        }

        try {
            this.chartInstance = new Chart(this.canvasTarget, this.prepareConfig())
            this.setChartStatus('ready')
        } catch (error) {
            this.chartInstance = null
            this.setChartStatus('error', error && error.message ? error.message : 'Chart initialization failed')
        }
    }

    prepareConfig() {
        const points = this.pointsValue
        const labels = this.hasLabelsValue ? this.labelsValue : {}

        return {
            type: 'line',
            data: {
                labels: points.map(point => point.season),
                datasets: this.prepareDatasets(points, labels)
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                spanGaps: false,
                interaction: {
                    intersect: false,
                    mode: 'index'
                },
                plugins: {
                    legend: {
                        position: 'top',
                        labels: {
                            boxWidth: 24,
                            // Best, average, worst (the average is drawn last to stay on top):
                            sort: (a, b) => LEGEND_RANK[a.datasetIndex] - LEGEND_RANK[b.datasetIndex]
                        }
                    },
                    title: {
                        display: Boolean(labels.title),
                        text: labels.title
                    },
                    tooltip: {
                        itemSort: (a, b) => LEGEND_RANK[a.datasetIndex] - LEGEND_RANK[b.datasetIndex],
                        callbacks: {
                            label: (item) => `${item.dataset.label}: ${formatTiming(item.parsed.y)}`,
                            footer: (items) => {
                                const point = items.length > 0 ? points[items[0].dataIndex] : null
                                return point && labels.swims ? `${labels.swims}: ${point.count}` : ''
                            }
                        }
                    }
                },
                scales: {
                    x: {
                        offset: true,
                        grid: {
                            display: false
                        }
                    },
                    y: {
                        // Faster timings at the top:
                        reverse: true,
                        grace: '10%',
                        grid: {
                            color: GRID_COLOR
                        },
                        ticks: {
                            maxTicksLimit: 6,
                            callback: (value) => formatTiming(value)
                        }
                    }
                }
            }
        }
    }

    /**
     * Returns the 3 datasets: best & worst as the edges of the filled range, plus the average on top.
     */
    prepareDatasets(points, labels) {
        const edge = {
            borderColor: RANGE_COLOR,
            backgroundColor: RANGE_FILL,
            borderWidth: 1.5,
            pointBackgroundColor: RANGE_COLOR,
            pointRadius: 3,
            pointHoverRadius: 5,
            tension: 0
        }

        return [{
                ...edge,
                label: labels.best || 'best',
                data: points.map(point => point.best),
                fill: false,
                order: 2
            },
            {
                ...edge,
                label: labels.worst || 'worst',
                data: points.map(point => point.worst),
                borderDash: [4, 3],
                // Fills the area up to the previous dataset (the best timings):
                fill: '-1',
                order: 3
            },
            {
                label: labels.avg || 'average',
                data: points.map(point => point.avg),
                borderColor: AVERAGE_COLOR,
                backgroundColor: AVERAGE_COLOR,
                borderWidth: 2,
                pointRadius: 4,
                pointHoverRadius: 6,
                tension: 0,
                fill: false,
                order: 1
            }
        ]
    }
}
