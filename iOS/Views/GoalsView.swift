#if os(iOS)
import CiggyShared
import SwiftUI

struct GoalsView: View {
	@Environment(\.colorScheme) private var colorScheme
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }
	var showsNavigationBar = false
	@EnvironmentObject private var repository: EventRepository
	@EnvironmentObject private var settings: UserSettingsStore
	@StateObject private var viewModel = GoalsViewModel()
	@State private var didSave = false
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		CiggyAdaptiveScreen {
			header
			limitCard
			quitDateCard
			saveButton
		} overview: { mode in
			header
			story
			if mode.isFolded {
				CiggyPanel {
					VStack(alignment: .leading, spacing: 16) {
						Text("Your daily limit").font(.headline)
						Text("\(viewModel.dailyLimit) cigarettes or fewer")
							.font(.system(.title, design: .rounded, weight: .bold))
						meter
					}.foregroundStyle(palette.primaryText)
				}
			} else {
				limitCard
			}
		} controls: { mode in
			if mode.isFolded { limitCard }
			quitDateCard
			saveButton
		}
		.navigationTitle("Goals")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar(showsNavigationBar ? .visible : .hidden, for: .navigationBar)
		.onAppear { viewModel.bind(settings: settings) }
		.sensoryFeedback(.success, trigger: didSave) { _, saved in saved }
		.onChange(of: hasChanges) { _, changed in
			if changed { didSave = false }
		}
	}

	private var hasChanges: Bool {
		let saved = settings.settings
		return viewModel.dailyLimit != saved.dailyLimit
			|| viewModel.hasQuitDate != (saved.quitDate != nil)
			|| (viewModel.hasQuitDate && viewModel.quitDate != saved.quitDate)
	}

	private var meter: some View {
		TimelineView(.periodic(from: .now, by: 60)) { _ in
			let now = Date()
			let count = repository.events(on: now).filter { $0.timestamp <= now }.count
			VStack(alignment: .leading, spacing: 8) {
				CiggyPackMeter(count: count, limit: viewModel.dailyLimit)
				Text("\(count) logged today · \(viewModel.dailyLimit) daily limit")
					.font(.caption.weight(.semibold))
					.foregroundStyle(palette.secondaryText)
					.accessibilityHidden(true)
			}
		}
	}

	private var story: some View {
		CiggyStoryCard("Big plans. Small print.", subtitle: "A daily limit, minus the motivational poster.", color: CiggyTheme.peach)
	}

	private var header: some View {
		CiggyScreenHeader("The fine print", title: "Terms & conditions.", subtitle: "Set a daily limit. Ciggy will keep the receipts.")
	}

	private var limitCard: some View {
		CiggyPanel {
			VStack(spacing: 20) {
				HStack {
					VStack(alignment: .leading, spacing: 3) {
						Text("Daily limit")
							.font(.headline)
							.foregroundStyle(palette.primaryText)
						Text("Your line in the ash.")
							.font(.caption)
							.foregroundStyle(palette.secondaryText)
					}
					Spacer()
					CiggyIconView(.limit, size: 24)
						.foregroundStyle(palette.mint)
				}

				meter

				HStack(spacing: 12) {
					Button { viewModel.dailyLimit = max(1, viewModel.dailyLimit - 1) } label: {
						Image(systemName: "minus")
							.font(.headline)
							.frame(width: 48, height: 48)
							.ciggyGlass(in: Circle(), interactive: true)
					}
					.buttonStyle(.plain)
					.disabled(viewModel.dailyLimit <= 1)
					.opacity(viewModel.dailyLimit <= 1 ? 0.4 : 1)
					.accessibilityLabel("Decrease daily limit")

					VStack(spacing: 0) {
						Text("\(viewModel.dailyLimit)")
							.font(.system(size: 58, weight: .black, design: .rounded))
							.monospacedDigit()
							.lineLimit(1)
							.minimumScaleFactor(0.65)
							.contentTransition(.numericText())
							.accessibilityIdentifier("daily-limit-value")
							.foregroundStyle(palette.primaryText)
						Text(viewModel.dailyLimit == 1 ? "cigarette" : "cigarettes")
							.font(.caption.weight(.semibold))
							.foregroundStyle(palette.secondaryText)
					}
					.frame(minWidth: 80, maxWidth: .infinity)

					Button { viewModel.dailyLimit = min(100, viewModel.dailyLimit + 1) } label: {
						Image(systemName: "plus")
							.font(.headline)
							.foregroundStyle(palette.primaryText)
							.frame(width: 48, height: 48)
							.ciggyGlass(in: Circle(), interactive: true)
					}
					.buttonStyle(.plain)
					.disabled(viewModel.dailyLimit >= 100)
					.opacity(viewModel.dailyLimit >= 100 ? 0.4 : 1)
					.accessibilityLabel("Increase daily limit")
				}
			}
		}
	}

	private var quitDateCard: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 16) {
				Toggle(isOn: $viewModel.hasQuitDate) {
					HStack(spacing: 12) {
						Image(systemName: "flag.checkered")
							.foregroundStyle(CiggyTheme.sunlight)
						VStack(alignment: .leading, spacing: 2) {
							Text("Set a quit date")
								.font(.headline)
								.foregroundStyle(palette.primaryText)
							Text("Pick a retirement date for the lighter.")
								.font(.caption)
								.foregroundStyle(palette.secondaryText)
						}
					}
				}
				.tint(CiggyTheme.ember)

				if viewModel.hasQuitDate {
					Divider().overlay(palette.border)
					DatePicker(
						"Target date",
						selection: Binding(
							get: { viewModel.quitDate ?? Date() },
							set: { viewModel.quitDate = $0 }
						),
						displayedComponents: .date
					)
					.foregroundStyle(palette.primaryText)
					.tint(CiggyTheme.ember)
				}
			}
		}
	}

	private var saveButton: some View {
		Button {
			viewModel.save(settings: settings)
			withAnimation(reduceMotion ? nil : .spring(response: 0.3)) { didSave = true }
		} label: {
			Label(didSave ? "Goals saved" : "Save my goals", systemImage: didSave ? "checkmark" : "arrow.right")
				.font(.headline)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 16)
		}
		.buttonStyle(CiggySaveButtonStyle(hasChanges: hasChanges))
		.disabled(!hasChanges)
		.task(id: didSave) {
			guard didSave else { return }
			try? await Task.sleep(for: .seconds(2))
			if !Task.isCancelled { didSave = false }
		}
	}
}

struct GoalsView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack { GoalsView().environmentObject(UserSettingsStore()).environmentObject(EventRepository()) }
	}
}
#endif
