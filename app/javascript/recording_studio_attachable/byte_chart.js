import ChartController from "controllers/flat_pack/chart_controller"

const UNITS = ["Bytes", "KB", "MB", "GB", "TB"]

function formatBytes(value) {
  const bytes = typeof value === "string" ? Number(value) : value
  if (typeof bytes !== "number" || !Number.isFinite(bytes)) return value

  const sign = bytes < 0 ? "-" : ""
  let size = Math.abs(bytes)
  let unit = 0
  while (size >= 1024 && unit < UNITS.length - 1) {
    size /= 1024
    unit += 1
  }

  const text = unit === 0 ? String(Math.round(size)) : trim(size)
  return `${sign}${text} ${UNITS[unit]}`
}

function trim(size) {
  const text = size >= 10 ? size.toFixed(0) : size.toFixed(1)
  return text.endsWith(".0") ? text.slice(0, -2) : text
}

function wantsBytes(options) {
  return options?.byte_ticks === true
}

function withCategoryLabels(options) {
  if (options?.category_labels !== true) return options

  const next = { ...options }
  delete next.category_labels
  return {
    ...next,
    dataLabels: {
      ...(next.dataLabels || {}),
      formatter: (_value, opts) => opts.w.globals.labels[opts.dataPointIndex]
    }
  }
}

function withByteTooltip(options) {
  const next = { ...options }
  const tip = next.byte_ticks === true || next.byte_tooltip === true
  delete next.byte_ticks
  delete next.byte_tooltip
  if (!tip) return next

  return {
    ...next,
    tooltip: {
      ...(next.tooltip || {}),
      y: {
        ...((next.tooltip && next.tooltip.y) || {}),
        formatter: (value) => formatBytes(value)
      }
    }
  }
}

if (typeof ChartController.prototype.withCompactTicks === "function") {
  const renderChart = ChartController.prototype.renderChart

  ChartController.prototype.renderChart = function (ApexCharts) {
    if (wantsBytes(this.optionsValue)) {
      this.compactTicksValue = true
      this.toCompactTick = (value) => formatBytes(value)
    }

    const Wrapped = function (element, options) {
      return new ApexCharts(element, withByteTooltip(withCategoryLabels(options)))
    }
    return renderChart.call(this, Wrapped)
  }
}
