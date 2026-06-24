import SwiftUI
import CoreData

struct FindView: View {
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Note.updatedAt, ascending: false)])
    private var notes: FetchedResults<Note>
    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Tag.name, ascending: true)])
    private var tags: FetchedResults<Tag>
    @State private var query = ""
    @State private var activeTag: String?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private var results: [Note] {
        notes.filter { note in
            if let activeTag, !note.tagList.contains(where: { $0.name == activeTag }) { return false }
            if query.isEmpty { return true }
            let q = query.lowercased()
            if note.title.lowercased().contains(q) { return true }
            if note.body.lowercased().contains(q) { return true }
            if note.tagList.contains(where: { $0.name.contains(q) }) { return true }
            if let a = note.asset, a.name.lowercased().contains(q) { return true }
            return false
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Find").font(.display(28, .bold)).foregroundStyle(Brand.ink)
                        Text("Everything you've saved, instantly").font(.system(size: 14)).foregroundStyle(Brand.inkSecondary)
                    }

                    SearchField(text: $query)

                    if !tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(tags) { tag in
                                    let on = activeTag == tag.name
                                    Button {
                                        withAnimation(.easeOut(duration: 0.15)) { activeTag = on ? nil : tag.name }
                                    } label: {
                                        Text("#\(tag.name)")
                                            .font(.system(size: 14, weight: .medium))
                                            .padding(.horizontal, 14).padding(.vertical, 8)
                                            .background(Capsule().fill(on ? Brand.accent : Brand.surface))
                                            .overlay(Capsule().strokeBorder(Brand.line, lineWidth: on ? 0 : 0.6))
                                            .foregroundStyle(on ? Color.white : Brand.ink)
                                    }
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    }

                    if results.isEmpty {
                        ContentUnavailableView(
                            notes.isEmpty ? "Nothing saved yet" : "No matches",
                            systemImage: "magnifyingglass",
                            description: Text(notes.isEmpty
                                ? "Tap ➕ to snap a photo or jot a note. Add a tag and you'll find it instantly later."
                                : "Try another word or clear the tag filter.")
                        )
                        .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(results) { NoteGridCard(note: $0) }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 84)
            }
            .luxBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct SearchField: View {
    @Binding var text: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Brand.inkSecondary)
            TextField("Search your house", text: $text)
                .foregroundStyle(Brand.ink)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.inkSecondary)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
    }
}

struct NoteGridCard: View {
    @ObservedObject var note: Note

    private var firstPhoto: Photo? { note.photoList.first }

    var body: some View {
        NavigationLink {
            NoteDetail(note: note)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                if let p = firstPhoto, !p.isVideo, let d = p.data, let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(height: 110).frame(maxWidth: .infinity)
                        .clipped()
                } else if let p = firstPhoto, p.isVideo {
                    ZStack {
                        Rectangle().fill(Brand.ink.opacity(0.85)).frame(height: 110)
                        Image(systemName: "play.circle.fill").font(.system(size: 30)).foregroundStyle(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 7) {
                    if !note.title.isEmpty {
                        Text(note.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Brand.ink)
                            .lineLimit(2).multilineTextAlignment(.leading)
                    }
                    if !note.body.isEmpty {
                        Text(note.body).font(.system(size: 13)).foregroundStyle(Brand.inkSecondary)
                            .lineLimit(3).multilineTextAlignment(.leading)
                    }
                    if let first = note.tagList.sorted(by: { $0.name < $1.name }).first {
                        TagChip(text: first.name)
                    }
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Brand.surface))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Brand.line, lineWidth: 0.6))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
    }
}
