import SwiftUI
import SwiftData
import PhotosUI
import AVKit
import UniformTypeIdentifiers

// A piece of media loaded from the picker, before it's saved.
struct LoadedMedia: Identifiable {
    let id = UUID()
    let data: Data
    let isVideo: Bool
}

enum MediaLoader {
    static func load(_ items: [PhotosPickerItem]) async -> [LoadedMedia] {
        var out: [LoadedMedia] = []
        for item in items {
            let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
            if let d = try? await item.loadTransferable(type: Data.self) {
                out.append(LoadedMedia(data: d, isVideo: isVideo))
            }
        }
        return out
    }
}

// MARK: - Thumbnails

struct MediaThumb: View {
    let photo: Photo
    var size: CGFloat = 84
    @State private var show = false

    var body: some View {
        Button { show = true } label: {
            ZStack {
                if photo.isVideo {
                    RoundedRectangle(cornerRadius: 10).fill(Color.black)
                        .frame(width: size, height: size)
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: size * 0.34)).foregroundStyle(.white)
                } else if let d = photo.data, let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $show) {
            MediaFullView(photo: photo)
        }
    }
}

struct MediaStrip: View {
    let photos: [Photo]
    var body: some View {
        if !photos.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(photos) { MediaThumb(photo: $0) }
                }
            }
        }
    }
}

// Small previews of just-picked (unsaved) media in a form.
struct LoadedMediaStrip: View {
    let items: [LoadedMedia]
    var body: some View {
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items) { m in
                        ZStack {
                            if m.isVideo {
                                RoundedRectangle(cornerRadius: 8).fill(Color.black)
                                    .frame(width: 70, height: 70)
                                Image(systemName: "play.circle.fill").foregroundStyle(.white)
                            } else if let img = UIImage(data: m.data) {
                                Image(uiImage: img).resizable().scaledToFill()
                                    .frame(width: 70, height: 70)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Full-screen viewer

struct MediaFullView: View {
    let photo: Photo
    @Environment(\.dismiss) private var dismiss
    @State private var videoURL: URL?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if photo.isVideo {
                if let url = videoURL {
                    VideoPlayer(player: AVPlayer(url: url)).ignoresSafeArea()
                } else {
                    ProgressView().tint(.white)
                }
            } else if let d = photo.data, let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFit()
            }
            VStack {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title).foregroundStyle(.white.opacity(0.85))
                            .padding()
                    }
                }
                Spacer()
            }
        }
        .task {
            guard photo.isVideo, videoURL == nil, let d = photo.data else { return }
            // Write the stored video to a temp file so AVPlayer can stream it.
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + ".mov")
            try? d.write(to: url)
            videoURL = url
        }
    }
}

// MARK: - Reusable "add photos/videos" picker section for forms

struct MediaPickerSection: View {
    @Binding var picks: [PhotosPickerItem]
    @Binding var loaded: [LoadedMedia]

    var body: some View {
        Section("Photos & videos") {
            PhotosPicker(selection: $picks, maxSelectionCount: 10,
                         matching: .any(of: [.images, .videos])) {
                Label("Add photos or videos", systemImage: "camera.fill")
            }
            LoadedMediaStrip(items: loaded)
        }
        .onChange(of: picks) { _, newValue in
            Task { loaded = await MediaLoader.load(newValue) }
        }
    }
}
