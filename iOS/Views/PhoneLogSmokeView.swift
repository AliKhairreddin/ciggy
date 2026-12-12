#if os(iOS)
import CiggyShared
import SwiftUI

struct PhoneLogSmokeView: View {
	@Environment(\.colorScheme) private var colorScheme
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }
	@Environment(\.dismiss) private var dismiss
	@Environment(\.dynamicTypeSize) private var dynamicTypeSize
	@EnvironmentObject private var repository: EventRepository
	@State private var localNotes = ""
	var notes: Binding<String>? = nil
	@State private var didSave = false
	@State private var saveError: String?
	@FocusState private var isEditingNotes: Bool
	let onSave: (SmokingEvent) -> Void

	var body: some View {
		NavigationStack {
			ScrollView {
				PhoneLogSmokeForm(notes: notes ?? $localNotes, isEditingNotes: $isEditingNotes,
					didSave: didSave, saveError: saveError, onSave: save)
					.padding(.horizontal, 24)
					.padding(.vertical, 16)
			}
			.background { CiggyBackdrop() }
			.foregroundStyle(palette.primaryText)
			.accessibilityIdentifier("phone-log-scroll")
			.scrollDismissesKeyboard(.interactively)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
				// Keep dismissal in the sheet's navigation bar: the keyboard
				// accessory toolbar produces invalid frames as the sheet resizes.
				ToolbarItem(placement: .confirmationAction) {
					if isEditingNotes {
						Button("Done") { isEditingNotes = false }
							.accessibilityIdentifier("dismiss-note-keyboard")
					}
				}
			}
		}
		.tint(palette.accentText)
		.presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(380), .large])
		.presentationDragIndicator(.visible)
	}

	private func save() {
		guard !didSave else { return }
		guard let event = PhoneSmokingLog.save(notes: notes?.wrappedValue ?? localNotes, repository: repository) else {
			saveError = repository.lastPersistenceError ?? "Couldn't save your cigarette. Your note is still here; try again."
			return
		}
		didSave = true
		saveError = nil
		notes?.wrappedValue = ""
		localNotes = ""
		onSave(event)
		dismiss()
	}
}
struct PhoneLogSmokeForm: View {
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.dynamicTypeSize) private var dynamicTypeSize
	@Binding var notes: String
	@FocusState.Binding var isEditingNotes: Bool
	let didSave: Bool
	let saveError: String?
	let onSave: () -> Void
	private var palette: CiggyPalette { CiggyPalette(colorScheme: colorScheme) }

	var body: some View {
		VStack(alignment: .leading, spacing: 20) {
			HStack(spacing: 20) {
				VStack(alignment: .leading, spacing: 6) {
					Text("For the record.").font(.system(.title, design: .rounded, weight: .black)).tracking(-1)
					Text("One cigarette. The paperwork starts here.").font(.subheadline).foregroundStyle(palette.secondaryText)
				}
				Spacer(minLength: 0)
				if !dynamicTypeSize.isAccessibilitySize { CiggyBrandMark(size: 48) }
			}
			TextField("Add a note (optional)", text: $notes, axis: .vertical)
				.lineLimit(2...4).padding(18)
				.background(palette.surface, in: RoundedRectangle(cornerRadius: 20))
				.overlay(RoundedRectangle(cornerRadius: 20).stroke(isEditingNotes ? palette.accentText : palette.border))
				.accessibilityIdentifier("phone-log-note")
				.disabled(didSave)
				.focused($isEditingNotes)
			if let saveError {
				Text(saveError).font(.caption).foregroundStyle(palette.secondaryText)
					.accessibilityIdentifier("phone-log-save-error")
			}
			Button(action: onSave) {
				Label(didSave ? "Cigarette logged" : (saveError == nil ? "Save 1 cigarette" : "Retry saving cigarette"), systemImage: "checkmark")
					.font(.headline).frame(maxWidth: .infinity).padding(18)
			}
			.buttonStyle(CiggySaveButtonStyle(hasChanges: !didSave))
			.disabled(didSave)
			.accessibilityIdentifier("save-phone-log")
		}.foregroundStyle(palette.primaryText)
	}
}

@MainActor
enum PhoneSmokingLog {
	static func save(notes: String, repository: EventRepository) -> SmokingEvent? {
		let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
		let event = SmokingEvent(source: .manual, notes: note.isEmpty ? nil : note)
		guard repository.addEvent(event) else { return nil }
		return event
	}
}
#endif
