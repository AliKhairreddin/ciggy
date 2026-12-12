#if os(iOS)
import Charts
import CiggyShared
import SwiftUI

struct TrackingDetailsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repository: EventRepository
    @ObservedObject private var connectivity = ConnectivityManager.shared
    @ObservedObject private var tracking = TrackingStatusStore.shared
    @StateObject private var viewModel = ReportsViewModel()
    private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    trackingStatusCard(at: context.date)
                }
                CiggyPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How counting works").font(.headline).accessibilityAddTraits(.isHeader)
                        Text("Wear your Watch on the hand you smoke with. Ciggy estimates cigarettes from repeated gestures. Check your total and adjust any misses or false detections. Heart rate is optional and never decides the count.")
                        DisclosureGroup("When checks run") {
                            Text("Ciggy requests checks about every 15 minutes. watchOS sets the schedule. A Ciggy complication on your active Watch face gives the app more chances to check.")
                        }
                        Divider()
                        DisclosureGroup("How to read a review") {
                            Text("New estimates join that day’s pending review. Checks without detections don’t create reviews. Times show when Ciggy counted each cigarette, even if it synced later. Gaps between logs don’t prove continuous coverage.")
                        }
                        Divider()
                        DisclosureGroup("Which movements count") {
                            Text("Ciggy compares wrist orientation on three axes with your resting pose. It can work sitting or standing. Small movements or a different return pose can be missed. Balanced sensitivity requires five gestures over at least five minutes.")
                        }
                    }
                    .font(.subheadline)
                    .tint(palette.mint)
                    .foregroundStyle(palette.primaryText)
                }
                heartRateCard
                CiggyPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Live Activity").font(.headline)
                        Text("The Today screen can start a Live Activity showing your count, daily limit and time since your last log on the Lock Screen and Dynamic Island on supported iPhones. It is visible outside Ciggy. Sessions last up to eight hours and end by midnight.")
                    }.font(.subheadline).foregroundStyle(palette.primaryText)
                }
            }.padding(20)
        }
        .background { CiggyBackdrop() }
        .navigationTitle("Tracking details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear { viewModel.bind(repository: repository) }
    }

	private func trackingStatusCard(at now: Date) -> some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 10) {
				Label { Text(tracking.status?.title(at: now) ?? "Waiting for Watch tracking status") } icon: { CiggyIconView(.watch, size: 20) }
					.font(.subheadline.weight(.bold))
					.foregroundStyle(palette.primaryText)
				Text(tracking.status?.detail(at: now) ?? "The Today screen shows your saved count. Ciggy requests recent motion from your paired Watch; today's total may still be incomplete until it responds.")
					.font(.caption)
					.foregroundStyle(palette.secondaryText)
				Label(connectivity.isLiveSyncAvailable ? "Watch connected" : "Waiting for background delivery",
				      systemImage: connectivity.isLiveSyncAvailable ? "checkmark.circle" : "clock")
					.font(.caption.weight(.semibold))
					.foregroundStyle(palette.primaryText)
				Button {
					ConnectivityManager.shared.requestHistoryRefresh()
				} label: {
					Label("Check Watch", systemImage: "arrow.clockwise")
						.font(.subheadline.weight(.semibold))
						.frame(minHeight: 44)
				}
				.buttonStyle(.plain)
				.foregroundStyle(palette.mint)
				.disabled(!HistoryRefreshPolicy.shouldRequest(at: now, lastRequestedAt: connectivity.lastHistoryRefreshRequestedAt))
				.accessibilityIdentifier("check-watch-history")
				if let requested = connectivity.lastHistoryRefreshRequestedAt,
				   now.timeIntervalSince(requested) < 60,
				   tracking.status?.historyCheckedAt.map({ $0 < requested }) ?? true {
					Text("Check requested. Your Watch can respond in the background when watchOS allows.")
						.font(.caption)
						.foregroundStyle(palette.secondaryText)
				}
			}
		}
	}

	private var heartRateCard: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 12) {
				HStack {
					Image(systemName: "heart.fill")
						.foregroundStyle(CiggyTheme.ember)
					Text("Heart-rate context")
						.font(.headline)
						.foregroundStyle(palette.primaryText)
					Spacer()
					Text("Optional")
						.font(.caption2.weight(.bold))
						.foregroundStyle(CiggyTheme.ember)
						.padding(.horizontal, 8)
						.padding(.vertical, 4)
						.background(CiggyTheme.ember.opacity(0.12), in: Capsule())
				}

				if viewModel.heartRateTrend.isEmpty {
					HStack(spacing: 12) {
						Image(systemName: "waveform.path.ecg")
							.font(.title2)
							.foregroundStyle(palette.secondaryText)
						Text("No heart-rate samples are attached to logged events yet.")
							.font(.subheadline)
							.foregroundStyle(palette.secondaryText)
					}
					.frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
				} else {
					Chart(viewModel.heartRateTrend, id: \.0) { pair in
						LineMark(x: .value("Time", pair.0), y: .value("BPM", pair.1))
							.foregroundStyle(CiggyTheme.ember)
						PointMark(x: .value("Time", pair.0), y: .value("BPM", pair.1))
							.foregroundStyle(CiggyTheme.sunlight)
					}
					.frame(height: 190)
				}
			}
		}
	}

}
#endif
