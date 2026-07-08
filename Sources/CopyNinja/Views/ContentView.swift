import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var isSearchFocused: Bool
    @State private var selectedClipID: ClipItem.ID?

    private var selectedClip: ClipItem? {
        guard let selectedClipID else {
            return appState.filteredClips.first
        }

        return appState.clips.first { $0.id == selectedClipID }
            ?? appState.filteredClips.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderView()

            Divider()

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    SearchField(text: $appState.searchText)
                        .focused($isSearchFocused)
                        .padding(12)

                    ClipListView(selectedClipID: $selectedClipID)
                }
                .frame(minWidth: 330, idealWidth: 380, maxWidth: 460)

                Divider()

                DetailView(item: selectedClip)
                    .frame(minWidth: 360)
            }

            Divider()

            FooterView()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .background(WindowAccessor { window in
            appState.registerMainWindow(window)
        })
        .onAppear {
            isSearchFocused = true
        }
        .onChange(of: appState.filteredClips) { clips in
            if selectedClipID == nil || !clips.contains(where: { $0.id == selectedClipID }) {
                selectedClipID = clips.first?.id
            }
        }
    }
}

private struct WindowAccessor: NSViewRepresentable {
    let onWindowAvailable: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                onWindowAvailable(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                onWindowAvailable(window)
            }
        }
    }
}

private struct HeaderView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text("copyNinja")
                    .font(.headline)

                Text(appState.isMonitoring ? "Monitoring clipboard" : "Monitoring paused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                appState.toggleMonitoring()
            } label: {
                Image(systemName: appState.isMonitoring ? "pause.fill" : "play.fill")
                    .frame(width: 20, height: 20)
            }
            .help(appState.isMonitoring ? "Pause monitoring" : "Resume monitoring")

            Button {
                appState.clearHistory()
            } label: {
                Image(systemName: "trash")
                    .frame(width: 20, height: 20)
            }
            .help("Clear non-favorite clips")
            .disabled(appState.clips.isEmpty)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Search history", text: $text)
                .textFieldStyle(.plain)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ClipListView: View {
    @EnvironmentObject private var appState: AppState
    @Binding var selectedClipID: ClipItem.ID?

    var body: some View {
        List(appState.filteredClips, selection: $selectedClipID) { item in
            ClipRowView(item: item)
                .tag(item.id)
                .contextMenu {
                    Button("Paste") {
                        appState.paste(item)
                    }

                    Button("Copy") {
                        appState.copyToPasteboard(item)
                    }

                    Button(item.isFavorite ? "Remove Favorite" : "Favorite") {
                        appState.toggleFavorite(item)
                    }

                    Divider()

                    Button("Delete", role: .destructive) {
                        appState.delete(item)
                    }
                }
        }
        .listStyle(.sidebar)
        .overlay {
            if appState.filteredClips.isEmpty {
                EmptyStateView()
            }
        }
    }
}

private struct ClipRowView: View {
    @EnvironmentObject private var appState: AppState
    let item: ClipItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ClipIconView(item: item)
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)

                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }

                Text(item.preview)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button {
                appState.paste(item)
            } label: {
                Image(systemName: "arrow.turn.down.left")
            }
            .buttonStyle(.plain)
            .help("Paste")
        }
        .padding(.vertical, 4)
    }
}

private struct DetailView: View {
    @EnvironmentObject private var appState: AppState
    let item: ClipItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let item {
                HStack(spacing: 8) {
                    Label(item.kind.label, systemImage: item.kind.systemImage)
                        .font(.headline)

                    Spacer()

                    Button {
                        appState.toggleFavorite(item)
                    } label: {
                        Image(systemName: item.isFavorite ? "star.fill" : "star")
                            .frame(width: 20, height: 20)
                    }
                    .help(item.isFavorite ? "Remove favorite" : "Favorite")

                    Button {
                        appState.copyToPasteboard(item)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .frame(width: 20, height: 20)
                    }
                    .help("Copy")

                    Button {
                        appState.paste(item)
                    } label: {
                        Image(systemName: "arrow.turn.down.left")
                            .frame(width: 20, height: 20)
                    }
                    .help("Paste")

                    Button(role: .destructive) {
                        appState.delete(item)
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 20, height: 20)
                    }
                    .help("Delete")
                }
                .buttonStyle(.borderless)
                .padding(14)

                Divider()

                ClipPreviewView(item: item)
                    .padding(14)

                Spacer(minLength: 0)

                Divider()

                ClipMetadataView(item: item)
                    .padding(14)
            } else {
                EmptyStateView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct ClipPreviewView: View {
    let item: ClipItem

    var body: some View {
        switch item.kind {
        case .text:
            ScrollView {
                Text(item.text ?? "")
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .image:
            if let data = item.imageData, let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Image preview unavailable")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct ClipIconView: View {
    let item: ClipItem

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))

            if item.kind == .image,
               let data = item.imageData,
               let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Image(systemName: item.kind.systemImage)
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
    }
}

private struct ClipMetadataView: View {
    let item: ClipItem

    var body: some View {
        HStack(spacing: 12) {
            Label(item.createdAt.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")

            if item.useCount > 0 {
                Label("\(item.useCount)", systemImage: "arrow.turn.down.left")
            }

            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 30))
                .foregroundStyle(.secondary)

            Text("No clips yet")
                .font(.headline)

            Text("Copy text or an image while copyNinja is running.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding()
    }
}

private struct FooterView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            Text("\(appState.clips.count) clips")
            Text("Option-Command-V opens copyNinja")
            Spacer()
            Text(appState.statusMessage)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}
