import PhotosUI
import SwiftUI

struct TimerEditor: View {
    let model: TimerModel
    let onSaved: () -> Void
    private let creating: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ActivityTimer
    @State private var selection: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var loading = false
    @State private var saving = false
    @State private var confirmReplacement = false
    @State private var confirmDelete = false
    @State private var photoError: String?

    init(model: TimerModel, timer: ActivityTimer?, onSaved: @escaping () -> Void) {
        self.model = model
        self.onSaved = onSaved
        creating = timer == nil
        _draft = State(initialValue: timer ?? ActivityTimer(
            name: "", seconds: 300, backdrop: .illustration(.hometime)
        ))
    }

    private var defaultName: String {
        if case let .illustration(scene) = draft.backdrop { return scene.rawValue }
        return "My timer"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Name").font(.headline)
                        TextField(defaultName, text: $draft.name)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .padding(14)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
                    }
                    DurationPicker(seconds: $draft.seconds)
                    backgrounds
                    if !creating && model.timers.count > 1 {
                        Button("Delete timer", role: .destructive) { confirmDelete = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .alert("Delete this timer?", isPresented: $confirmDelete) {
                                Button("Delete", role: .destructive) {
                                    model.deleteCurrent()
                                    onSaved()
                                }
                                Button("Cancel", role: .cancel) {}
                            } message: {
                                Text(model.syncEnabled
                                     ? "This removes the timer and its background from iCloud and synced devices. Your original photo is unaffected."
                                     : "This removes the saved timer and its local background. Your original photo is unaffected.")
                            }
                    }
                }
                .padding(20)
                .disabled(saving)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(creating ? "New timer" : "Edit timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if model.countdown.inProgress && (creating || model.current.seconds != draft.seconds) {
                            confirmReplacement = true
                        } else {
                            save()
                        }
                    }
                    .disabled(loading || saving || draft.seconds == 0)
                }
            }
            .alert("Reset the current timer?", isPresented: $confirmReplacement) {
                Button("Reset and save", role: .destructive) { save() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will stop the countdown and put all the sand back at the top.")
            }
        }
        .interactiveDismissDisabled(saving)
        .onAppear { model.editingTimer = true }
        .onDisappear { model.editingTimer = false }
        .task(id: selection) {
            guard let selection else { return }
            loading = true
            photoError = nil
            do {
                let data = try await PhotoStore.prepare(selection)
                try Task.checkCancellation()
                photoData = data
                draft.backdrop = .photo(UUID())
            } catch {
                if !Task.isCancelled { photoError = "Couldn’t open this image. Try another photo." }
            }
            if !Task.isCancelled {
                loading = false
                self.selection = nil
            }
        }
    }

    private var backgrounds: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Background").font(.headline)
            HStack(spacing: 10) {
                ForEach(Illustration.allCases, id: \.self) { scene in
                    let selected = draft.backdrop == .illustration(scene)
                    Button {
                        if draft.name == defaultName { draft.name = scene.rawValue }
                        draft.backdrop = .illustration(scene)
                        photoData = nil
                        photoError = nil
                    } label: {
                        VStack(spacing: 6) {
                            SceneImage(backdrop: .illustration(scene), thumbnail: true)
                                .aspectRatio(1.25, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .overlay {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 14)
                                            .strokeBorder(Color.accentColor, lineWidth: 3)
                                    }
                                }
                            Text(scene.rawValue)
                                .font(.subheadline.weight(.medium))
                                .minimumScaleFactor(0.6)
                                .lineLimit(1)
                                .foregroundStyle(selected ? Color.accentColor : .primary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            PhotosPicker(selection: $selection, matching: .images) {
                HStack(spacing: 12) {
                    if loading {
                        ProgressView()
                    } else if let photoData, let image = UIImage(data: photoData) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 68, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                    } else if draft.backdrop.photoID != nil {
                        SceneImage(backdrop: draft.backdrop, thumbnail: true)
                            .frame(width: 68, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        Image(systemName: "photo.on.rectangle.angled").font(.title2)
                    }
                    Text(draft.backdrop.photoID == nil ? "Choose a photo" : "Change photo")
                        .font(.headline)
                    Spacer()
                    Image(systemName: draft.backdrop.photoID == nil ? "chevron.right" : "checkmark.circle.fill")
                }
                .padding(12)
                .frame(minHeight: 58)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
            }
            if let photoError { Text(photoError).font(.callout).foregroundStyle(.orange) }
        }
        .disabled(loading)
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.name = name.isEmpty ? defaultName : name
        saving = true
        Task {
            do {
                if let data = photoData, let id = draft.backdrop.photoID {
                    try await Task.detached(priority: .userInitiated) {
                        try PhotoStore.save(data, id: id)
                    }.value
                }
                model.save(draft)
                onSaved()
            } catch {
                photoError = "Couldn’t save this photo. Check the free space on your device and try again."
                saving = false
            }
        }
    }
}

private struct DurationPicker: View {
    @Binding var seconds: Int

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Duration").font(.headline)
                Spacer()
                if seconds == 0 {
                    Text("Choose at least 1 second").font(.caption).foregroundStyle(.orange)
                }
            }
            HStack(spacing: 0) {
                wheel("Hours", unit: 3600, limit: 1000)
                wheel("Minutes", unit: 60, limit: 60)
                wheel("Seconds", unit: 1, limit: 60)
            }
            .padding(.top, 10)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
            HStack(spacing: 6) {
                ForEach([5, 15, 30, 60, 300], id: \.self) { minutes in
                    Button {
                        seconds = minutes * 60
                    } label: {
                        Text(minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.accentColor.opacity(seconds == minutes * 60 ? 0.24 : 0.08),
                                        in: Capsule())
                    }
                    .accessibilityLabel(Duration.seconds(minutes * 60).formatted(.units(width: .wide)))
                }
            }
        }
    }

    private func wheel(_ name: String, unit: Int, limit: Int) -> some View {
        let value = Binding<Int>(
            get: { seconds / unit % limit },
            set: { seconds += ($0 - seconds / unit % limit) * unit }
        )
        return VStack(spacing: 0) {
            Text(name).font(.subheadline).lineLimit(1).minimumScaleFactor(0.65)
            Picker(name, selection: value) {
                ForEach(0..<limit, id: \.self) { Text(String($0)).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .frame(height: 128)
            .clipped()
            .accessibilityLabel(name)
        }
    }
}
