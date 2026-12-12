#if os(iOS)
import CiggyShared
import SwiftUI

struct LiveActivityCard: View {
	@EnvironmentObject private var liveActivity: LiveActivityManager
	@Environment(\.colorScheme) private var colorScheme
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }

	var body: some View {
		CiggyPanel {
			VStack(alignment: .leading, spacing: 12) {
				Label("The lock-screen edition", systemImage: "capsule")
					.font(.headline).foregroundStyle(palette.primaryText)
				Text(liveActivity.isActive ? "Your tally is visible on the Lock Screen." : "Show today’s count and limit on the Lock Screen.")
					.font(.caption).foregroundStyle(palette.secondaryText)
				Button {
					Task {
						if liveActivity.isActive { await liveActivity.stop() }
						else { await liveActivity.start() }
					}
				} label: {
					Label(liveActivity.isActive ? "Stop Live Activity" : "Start Live Activity",
					      systemImage: liveActivity.isActive ? "stop.circle" : "play.circle")
						.font(.subheadline.weight(.bold))
						.frame(maxWidth: .infinity).padding(.vertical, 12)
						.ciggyGlass(in: RoundedRectangle(cornerRadius: 14), interactive: true)
				}
				.buttonStyle(.plain).foregroundStyle(palette.primaryText)
				.disabled(liveActivity.isBusy || (!liveActivity.activitiesEnabled && !liveActivity.isActive))
				.accessibilityIdentifier("live-activity-button")
				if !liveActivity.activitiesEnabled {
					Text("Live Activities are off for Ciggy.")
						.font(.caption).foregroundStyle(palette.secondaryText)
					Link("Open iPhone Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
						.font(.subheadline.bold()).foregroundStyle(palette.mint)
				}
				if let message = liveActivity.errorMessage {
					Text(message).font(.caption).foregroundStyle(palette.secondaryText)
						.accessibilityIdentifier("live-activity-error")
				}
			}
		}
	}
}
#endif
