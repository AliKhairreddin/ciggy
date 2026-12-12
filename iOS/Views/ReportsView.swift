#if os(iOS)
import Charts
import CiggyShared
import SwiftUI

struct ReportsView: View {
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.dynamicTypeSize) private var dynamicTypeSize
	@EnvironmentObject private var repository: EventRepository
	@StateObject private var viewModel = ReportsViewModel()
	@State private var range: ReportRange = .week
	@State private var selectedDate: Date?
	@State private var showsDays = false
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }

	private enum ReportRange: String, CaseIterable, Identifiable {
		case week = "7 days"
		case month = "30 days"
		var id: Self { self }
	}

	var body: some View {
		CiggyAdaptiveScreen {
			header
			rangePicker
			summary
			activityChart
			breakdown
		} overview: { _ in
			header
			activityChart
		} controls: { _ in
			rangePicker
			summary
			breakdown
		}
		.toolbar(.hidden, for: .navigationBar)
		.onAppear { viewModel.bind(repository: repository) }
		.onChange(of: range) { _, _ in selectedDate = nil }
	}

	private var header: some View {
		CiggyScreenHeader("The paper trail", title: "The receipts are in.", subtitle: "Cigarettes logged, including Watch estimates.")
	}

	private var rangePicker: some View {
		Picker("Report range", selection: $range) {
			ForEach(ReportRange.allCases) { option in
				Text(option.rawValue).tag(option)
			}
		}
		.pickerStyle(.segmented)
		.accessibilityIdentifier("report-range-picker")
	}

	private var summary: some View {
		let total = visibleCounts.reduce(0) { $0 + $1.count }
		let average = Double(total) / Double(max(1, visibleCounts.count))
		return HStack(spacing: 12) {
			VStack(alignment: .leading, spacing: 5) {
				if let first = visibleCounts.first, let last = visibleCounts.last {
					Text(first.date..<last.date, format: .interval.month(.abbreviated).day())
						.font(.caption.weight(.bold))
				}
				Text("\(total) logged")
					.font(.system(.largeTitle, design: .rounded, weight: .black))
					.monospacedDigit()
					.accessibilityIdentifier("report-total")
				Text("\(average, format: .number.precision(.fractionLength(1...2))) per day on average")
					.font(.subheadline.weight(.medium))
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			if !dynamicTypeSize.isAccessibilitySize {
				CiggyMascot(animated: false).frame(width: 78, height: 78)
			}
		}
		.padding(18)
		.foregroundStyle(palette.primaryText)
		.background(CiggyTheme.lavender.opacity(colorScheme == .dark ? 0.22 : 0.55), in: RoundedRectangle(cornerRadius: 26))
		.overlay(RoundedRectangle(cornerRadius: 26).stroke(palette.border, lineWidth: 1))
	}

	private var activityChart: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 12) {
				Label { Text("Daily counts") } icon: { CiggyIconView(.reports, size: 20) }
					.font(.headline).foregroundStyle(palette.primaryText)
					.accessibilityAddTraits(.isHeader)
				if visibleCounts.allSatisfy({ $0.count == 0 }) {
					Text("No logs in this range. No receipts to print.")
						.font(.subheadline).foregroundStyle(palette.secondaryText)
				} else {
					Text(selectedDay.map { "\($0.date.formatted(.dateTime.weekday().month().day())) · \($0.count) logged" }
					     ?? "Tap a day to see its count.")
						.font(.subheadline.weight(.medium)).foregroundStyle(palette.secondaryText)
						.accessibilityIdentifier("report-day-detail")
					chart
				}
			}
		}
	}

	private var chart: some View {
		Chart {
			ForEach(visibleCounts) { item in
				if range == .week {
					BarMark(x: .value("Day", item.date, unit: .day), y: .value("Count", item.count))
						.foregroundStyle(CiggyTheme.emberGradient)
						.cornerRadius(6)
						.opacity(selectedDay == nil || selectedDay == item ? 1 : 0.4)
				} else {
					AreaMark(x: .value("Day", item.date, unit: .day), y: .value("Count", item.count))
						.foregroundStyle(LinearGradient(colors: [palette.mint.opacity(0.38), palette.mint.opacity(0.02)],
						                                startPoint: .top, endPoint: .bottom))
						.accessibilityHidden(true)
					LineMark(x: .value("Day", item.date, unit: .day), y: .value("Count", item.count))
						.foregroundStyle(palette.mint)
						.lineStyle(.init(lineWidth: 3, lineCap: .round, lineJoin: .round))
				}
			}
			if let day = selectedDay {
				RuleMark(x: .value("Selected day", day.date, unit: .day))
					.lineStyle(.init(lineWidth: 1, dash: [4]))
					.foregroundStyle(palette.secondaryText)
					.accessibilityHidden(true)
				PointMark(x: .value("Day", day.date, unit: .day), y: .value("Count", day.count))
					.foregroundStyle(palette.primaryText)
					.accessibilityHidden(true)
			}
		}
		.frame(height: 190)
		.chartXSelection(value: $selectedDate)
		.chartGesture { proxy in
			SpatialTapGesture().onEnded { tap in
				proxy.selectXValue(at: tap.location.x)
			}
		}
		.chartXAxis {
			if range == .week {
				AxisMarks(values: visibleCounts.map(\.date)) { _ in
					AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
						.foregroundStyle(palette.secondaryText)
				}
			} else {
				AxisMarks(values: .automatic(desiredCount: 5)) { _ in
					AxisValueLabel(format: .dateTime.month(.abbreviated).day())
						.foregroundStyle(palette.secondaryText)
				}
			}
		}
		.chartYScale(domain: 0...max(1, visibleCounts.map(\.count).max() ?? 0))
		.chartYAxis {
			AxisMarks(position: .leading) { _ in
				AxisGridLine().foregroundStyle(palette.border)
				AxisValueLabel().foregroundStyle(palette.secondaryText)
			}
		}
	}

	private var breakdown: some View {
		CiggyPanel {
			DisclosureGroup(isExpanded: $showsDays) {
				ForEach(visibleCounts.reversed()) { day in
					Divider()
					HStack {
						Text(day.date, format: .dateTime.weekday().month().day())
						Spacer()
						Text("\(day.count) logged").monospacedDigit().fontWeight(.bold)
					}
					.font(.subheadline)
					.padding(.vertical, 5)
					.accessibilityElement(children: .combine)
					.accessibilityIdentifier("report-day-row-\(day.id)")
				}
			} label: {
				Text("Daily breakdown").font(.headline)
					.frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
			}
			.tint(palette.mint)
			.foregroundStyle(palette.primaryText)
		}
	}

	private var selectedDay: DayCount? {
		guard let selectedDate else { return nil }
		return visibleCounts.first { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
	}

	private var visibleCounts: [DayCount] {
		range == .week ? viewModel.last7DayCounts : viewModel.last30DayCounts
	}
}

struct ReportsView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack {
			ReportsView().environmentObject(EventRepository())
		}
	}
}
#endif
