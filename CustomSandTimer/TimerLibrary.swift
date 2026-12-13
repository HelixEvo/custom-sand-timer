import SwiftUI

struct SceneImage: View {
    let backdrop: Backdrop
    var thumbnail = false
    @State private var photo: UIImage?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [Color.teal, Color.indigo], startPoint: .top, endPoint: .bottom)
                switch backdrop {
                case let .illustration(scene):
                    illustration(scene, in: proxy.size)
                case .photo:
                    ZStack {
                        if let photo {
                            Image(uiImage: photo)
                                .resizable().scaledToFill()
                                .frame(width: proxy.size.width, height: proxy.size.height)
                        } else {
                            Image(systemName: "photo")
                        }
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .task(id: backdrop.photoID) {
            photo = nil
            guard let id = backdrop.photoID else { return }
            let result = await PhotoStore.load(id: id, thumbnail: thumbnail)
            if !Task.isCancelled { photo = result }
        }
        .accessibilityHidden(true)
    }

    // Preserve the illustrated subject above the glass on tall displays. The lower
    // edge blends into the same scene's colours so the controls have a quiet backdrop.
    @ViewBuilder private func illustration(_ scene: Illustration, in size: CGSize) -> some View {
        let artwork = Image(scene.rawValue).resizable().scaledToFill()
        if !thumbnail && size.height > size.width * 1.12 {
            let height = max(size.width * 0.75, size.height * 0.55)
            ZStack(alignment: .top) {
                artwork
                    .frame(width: size.width, height: size.height, alignment: .leading)
                    .clipped()
                    .blur(radius: size.width * 0.09, opaque: true)
                artwork
                    .frame(width: size.width, height: height, alignment: .leading)
                    .clipped()
                    .mask(LinearGradient(stops: [
                        .init(color: .white, location: 0.78), .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
            }
        } else {
            artwork.frame(width: size.width, height: size.height, alignment: .leading)
        }
    }
}

struct TimerLibrary: View {
    let model: TimerModel
    @Environment(\.dismiss) private var dismiss
    @State private var newTimer = false
    @State private var pending: ActivityTimer?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 14)], spacing: 14) {
                    ForEach(model.timers) { timer in
                        Button {
                            if model.current.id != timer.id && model.countdown.inProgress {
                                pending = timer
                            } else {
                                select(timer)
                            }
                        } label: {
                            card(timer)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(timer.id == model.current.id ? .isSelected : [])
                    }
                    Button { newTimer = true } label: {
                        VStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill").font(.largeTitle)
                            Text("New timer").font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 174)
                        .background(Color.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 22))
                    }
                }
                .padding(16)
            }
            .navigationTitle("My timers")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $newTimer) {
                TimerEditor(model: model, timer: nil) {
                    newTimer = false
                    dismiss()
                }
            }
            .alert("Switch timers?", isPresented: Binding(
                get: { pending != nil },
                set: { if !$0 { pending = nil } }
            ), presenting: pending) { timer in
                Button("Switch", role: .destructive) { select(timer) }
                Button("Cancel", role: .cancel) {}
            } message: { timer in
                Text("This will reset \(model.current.name) and load \(timer.name).")
            }
        }
    }

    private func select(_ timer: ActivityTimer) {
        model.select(timer)
        dismiss()
    }

    private func card(_ timer: ActivityTimer) -> some View {
        let selected = timer.id == model.current.id
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return ZStack(alignment: .bottomLeading) {
            SceneImage(backdrop: timer.backdrop, thumbnail: true)
            LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                Text(timer.name).font(.headline).lineLimit(2)
                Text(timer.durationLabel).font(.subheadline.weight(.medium))
            }
            .foregroundStyle(.white)
            .padding(14)
        }
        .frame(height: 174)
        .clipShape(shape)
        .overlay {
            if selected { shape.strokeBorder(Color.accentColor, lineWidth: 3) }
        }
        .overlay(alignment: .topTrailing) {
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.black, Color.accentColor)
                    .font(.title2)
                    .padding(12)
                    .accessibilityHidden(true)
            }
        }
    }
}
