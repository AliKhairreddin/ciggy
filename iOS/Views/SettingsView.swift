#if os(iOS)
import CiggyShared
import SwiftUI

struct SettingsView: View {
	@Environment(\.colorScheme) private var colorScheme
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }
	var showsNavigationBar = false
	@EnvironmentObject private var repository: EventRepository
	@EnvironmentObject private var settings: UserSettingsStore
	@EnvironmentObject private var reviewStore: DetectionReviewStore
	@StateObject private var viewModel = SettingsViewModel()
	@State private var isSaving = false
	@State private var didSave = false
	@State private var notificationsDenied = false
	@State private var roastPreviewIndex = Int.random(in: 0..<DailyRoastCopy.previews.count)
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		CiggyAdaptiveScreen {
			header
			appearanceCard
			settingsControls
			privacyCard
			versionFooter
		} overview: { _ in
			header
			story
			CiggyPanel {
				VStack(alignment: .leading, spacing: 12) {
					Label(sensitivityName, systemImage: "hand.raised.fingers.spread.fill")
						.font(.title2.weight(.bold))
					Text(sensitivityDescription).font(.subheadline)
					Label(viewModel.notificationsEnabled ? "Summaries enabled" : "Quiet summaries",
						  systemImage: viewModel.notificationsEnabled ? "bell" : "bell.slash")
						.font(.subheadline.weight(.semibold))
				}.foregroundStyle(palette.primaryText)
			}
			privacyCard
		} controls: { _ in
			appearanceCard
			settingsControls
			versionFooter
		}
		.navigationTitle("Settings")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar(showsNavigationBar ? .visible : .hidden, for: .navigationBar)
		.onAppear { viewModel.bind(settings: settings) }
		.sensoryFeedback(.success, trigger: didSave) { _, saved in saved }
		.onChange(of: hasChanges) { _, changed in
			if changed { didSave = false }
		}
	}

	private var appearanceCard: some View { CiggyPanel { CiggyAppearanceSettings() } }

	private var story: some View {
		CiggyStoryCard("Small app. Big clipboard.", subtitle: "You control the settings. Ciggy supplies the commentary.", color: CiggyTheme.softMint)
	}

	private var hasChanges: Bool {
		viewModel.notificationsEnabled != settings.settings.notificationsEnabled
			|| viewModel.sensitivity != settings.settings.sensitivity
	}

	@ViewBuilder
	private var settingsControls: some View {
		CiggyPanel {
			VStack(spacing: 4) {
				NavigationLink(destination: TrackingDetailsView()) {
					settingsRow("Tracking details", icon: CiggyIconView(.watch, size: 20))
				}
				.accessibilityIdentifier("tracking-details-link")
				Divider()
				NavigationLink(destination: CalibrationSettingsView()) {
					settingsRow("Private motion calibration", icon: Image(systemName: "waveform.path"))
				}
				.accessibilityIdentifier("calibration-settings-link")
			}
			.buttonStyle(.plain)
		}
		Group {
			detectionCard
			notificationCard
		}
		.disabled(isSaving)
		saveButton
		#if DEBUG
		detectionPreviewCard
		#endif
	}

	private func settingsRow(_ title: String, icon: some View) -> some View {
		HStack(spacing: 12) {
			icon.frame(width: 24).foregroundStyle(palette.mint)
			Text(title).font(.headline).foregroundStyle(palette.primaryText)
			Spacer(minLength: 0)
			Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(palette.secondaryText)
		}
		.frame(minHeight: 44)
		.contentShape(Rectangle())
	}

	private var header: some View {
		CiggyScreenHeader("The control room", title: "Management has notes.", subtitle: "Adjust the settings. The cigarette has opinions.")
	}

	private var detectionCard: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 16) {
				HStack(spacing: 12) {
					Image(systemName: "hand.raised.fingers.spread.fill")
						.foregroundStyle(CiggyTheme.deepInk)
						.frame(width: 42, height: 42)
						.background(CiggyTheme.brandGradient, in: Circle())
					VStack(alignment: .leading, spacing: 2) {
						Text("Motion detection")
							.font(.headline)
							.foregroundStyle(palette.primaryText)
						Text("Repeated hand-to-mouth movement")
							.font(.caption)
							.foregroundStyle(palette.secondaryText)
					}
					Spacer()
					Text(sensitivityName)
						.font(.caption.weight(.bold))
						.foregroundStyle(palette.mint)
				}

				Slider(value: $viewModel.sensitivity, in: 0...1, step: 0.01)
					.tint(CiggyTheme.ember)
					.accessibilityLabel("Motion detection sensitivity")
					.accessibilityValue("\(sensitivityName), \(viewModel.sensitivity, format: .percent)")

				HStack {
					Text("Fewer false detections")
					Spacer()
					Text("Earlier detections")
				}
				.font(.caption2)
				.foregroundStyle(palette.secondaryText)

				Text(sensitivityDescription)
					.font(.caption)
					.foregroundStyle(palette.secondaryText)
					.padding(.top, 2)
			}
		}
	}

	private var notificationCard: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 14) {
				Toggle(isOn: $viewModel.notificationsEnabled) {
					HStack(spacing: 12) {
						Image(systemName: "bell.badge.fill")
							.foregroundStyle(CiggyTheme.sunlight)
						VStack(alignment: .leading, spacing: 2) {
							Text("Daily roasts & summaries")
								.font(.headline)
								.foregroundStyle(palette.primaryText)
							Text("Sarcastic milestones. Honest counts.")
								.font(.caption)
								.foregroundStyle(palette.secondaryText)
						}
					}
				}
				.tint(CiggyTheme.ember)
				.accessibilityIdentifier("notifications-toggle")

				Text("Get a roast for daily milestones, limit updates and quiet days. Watch logs count once they sync to iPhone.")
					.font(.caption)
					.foregroundStyle(palette.secondaryText)
				Button("Preview a roast") {
					let previews = DailyRoastCopy.previews
					NotificationManager.scheduleDailyRoast(previews[roastPreviewIndex], preview: true)
					roastPreviewIndex = (roastPreviewIndex + 1) % previews.count
				}
				.font(.subheadline.weight(.bold))
				.disabled(settings.settings.notificationsEnabled == false || viewModel.notificationsEnabled == false)
				.accessibilityIdentifier("preview-daily-roast")
				if notificationsDenied && !settings.settings.notificationsEnabled {
					Text("Notifications are off. Allow them in iPhone Settings, then enable daily roasts here.")
						.font(.caption).foregroundStyle(palette.primaryText)
					Link("Open iPhone Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
						.font(.subheadline.bold()).foregroundStyle(palette.mint)
				} else if !settings.settings.notificationsEnabled {
					Text("Enable and save notifications to try a preview.")
						.font(.caption2)
						.foregroundStyle(palette.secondaryText)
				}
			}
		}
	}

	#if DEBUG
	private var detectionPreviewCard: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 12) {
				Label("Try the history experience", systemImage: "sparkles")
					.font(.headline)
					.foregroundStyle(palette.primaryText)
				Text("Adds a clearly labeled debug preview of 6 detections across the last 8 hours and syncs it to the paired Watch.")
					.font(.caption)
					.foregroundStyle(palette.secondaryText)
				Button("Preview 6 detected in 8 hours") {
					DetectionReviewWorkflow.createHistoricalPreview(
						repository: repository,
						store: reviewStore
					)
				}
				.font(.subheadline.weight(.bold))
				.foregroundStyle(CiggyTheme.deepInk)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.background(CiggyTheme.brandGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
				.buttonStyle(.plain)
			}
		}
	}
	#endif

	private var privacyCard: some View {
		NavigationLink(destination: PrivacyInfoView()) {
			HStack(spacing: 14) {
				Image(systemName: "lock.shield.fill")
					.foregroundStyle(CiggyTheme.lavender)
				VStack(alignment: .leading, spacing: 2) {
					Text("Your data")
						.font(.headline)
						.foregroundStyle(palette.primaryText)
					Text("See what is stored and shared")
						.font(.caption)
						.foregroundStyle(palette.secondaryText)
				}
				Spacer()
				Image(systemName: "chevron.right")
					.font(.caption.weight(.bold))
					.foregroundStyle(palette.secondaryText)
			}
			.padding()
			.background(palette.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: 22, style: .continuous)
					.stroke(palette.border, lineWidth: 1)
			)
		}
		.buttonStyle(.plain)
	}

	private var saveButton: some View {
		Button {
			guard isSaving == false else { return }
			isSaving = true
			Task {
				let requestedNotifications = viewModel.notificationsEnabled
				await viewModel.save(settings: settings)
				isSaving = false
				notificationsDenied = requestedNotifications && !viewModel.notificationsEnabled
				guard !notificationsDenied else { return }
				withAnimation(reduceMotion ? nil : .spring(response: 0.3)) { didSave = true }
			}
		} label: {
			Label(
				didSave ? "Settings saved" : (isSaving ? "Saving…" : "Save settings"),
				systemImage: didSave ? "checkmark" : "slider.horizontal.3"
			)
			.font(.headline)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 16)
		}
		.buttonStyle(CiggySaveButtonStyle(hasChanges: hasChanges))
		.disabled(!hasChanges || isSaving)
		.task(id: didSave) {
			guard didSave else { return }
			try? await Task.sleep(for: .seconds(2))
			if !Task.isCancelled { didSave = false }
		}
	}

	private var versionFooter: some View {
		HStack(spacing: 8) {
			CiggyBrandMark(size: 24)
			Text("ciggy · paperwork, with commentary")
		}
		.font(.caption2)
		.foregroundStyle(palette.secondaryText)
		.frame(maxWidth: .infinity)
	}

	private var sensitivityName: String {
		switch viewModel.sensitivity {
		case ..<0.34: return "Conservative"
		case 0.67...: return "Responsive"
		default: return "Balanced"
		}
	}

	private var sensitivityDescription: String {
		switch viewModel.sensitivity {
		case ..<0.34:
			return "Requires at least seven matching movements across about five minutes per estimated cigarette."
		case 0.67...:
			return "Requires at least four matching movements across about five minutes; more false detections are possible."
		default:
			return "Requires at least five matching movements across about five minutes. Continued smoking-like motion can add another estimated cigarette every five minutes. Short cigarettes may be missed and long ones split."
		}
	}
}

private struct PrivacyInfoView: View {
	@Environment(\.colorScheme) private var colorScheme
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }
	var body: some View {
		ZStack {
			CiggyBackdrop()
			ScrollView {
				VStack(spacing: 14) {
					privacyRow(
						icon: "iphone.gen3",
						title: "Stored on your devices",
						body: "Smoking events, optional notes, settings, and detection reviews stay locally on your iPhone and Apple Watch."
					)
					privacyRow(
						icon: "applewatch.radiowaves.left.and.right",
						title: "Watch sync",
						body: "Automatic events, count corrections, review feedback, and settings move between your paired devices with WatchConnectivity."
					)
					privacyRow(
						icon: "waveform.path.ecg",
						title: "Health context",
						body: "If you grant access, Ciggy can attach heart-rate context. Motion detection still works without it. Ciggy never writes HealthKit data."
					)
					privacyRow(
						icon: "waveform.path",
						title: "Optional motion sharing",
						body: "Private motion calibration is off by default. If you pair and opt in, wrist-motion recordings and timestamps go to the private dashboard. Heart rate and cigarette notes are not uploaded. Pause sharing or delete shared recordings in Private motion calibration."
					)
					privacyRow(
						icon: "trophy.fill",
						title: "Optional Ashtray League",
						body: "Browsing keeps you off the board. If you join, your generated alias, weekly cigarette totals, rank and update time are public. Leave in League to delete your league data."
					)
					Link("Read the privacy policy",
					     destination: URL(string: "https://github.com/AliKhairreddin/ciggy/blob/main/docs/privacy.md")!)
						.font(.subheadline)
						.foregroundStyle(palette.mint)
				}
				.padding(18)
			}
		}
		.navigationTitle("Your data")
		.toolbar(.visible, for: .navigationBar)
		.navigationBarTitleDisplayMode(.inline)
	}

	private func privacyRow(icon: String, title: String, body: String) -> some View {
		CiggyPanel {
			HStack(alignment: .top, spacing: 14) {
				Image(systemName: icon)
					.font(.title3)
					.foregroundStyle(palette.mint)
					.frame(width: 28)
				VStack(alignment: .leading, spacing: 5) {
					Text(title)
						.font(.headline)
						.foregroundStyle(palette.primaryText)
					Text(body)
						.font(.subheadline)
						.foregroundStyle(palette.secondaryText)
				}
				Spacer(minLength: 0)
			}
		}
	}
}

struct SettingsView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack { SettingsView().environmentObject(UserSettingsStore()) }
			.environmentObject(EventRepository())
			.environmentObject(DetectionReviewStore())
	}
}
#endif
