import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HeaderView()

            Divider()

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    SearchField(text: $appState.searchText)
                        .focused($isSearchFocused)
                        .padding(12)

                    ClipListView(selectedClipID: $appState.selectedClipID)
                }
                .frame(minWidth: 330, idealWidth: 380, maxWidth: 460)

                Divider()

                DetailView(item: appState.selectedClip)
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
            appState.selectFallbackClipIfNeeded()
        }
        .onChange(of: appState.filteredClips) { clips in
            appState.selectFallbackClipIfNeeded()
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

private struct RowDoubleClickHandler: NSViewRepresentable {
    let onDoubleClick: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDoubleClick: onDoubleClick)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            context.coordinator.installIfNeeded(from: view)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onDoubleClick = onDoubleClick

        DispatchQueue.main.async {
            context.coordinator.installIfNeeded(from: nsView)
        }
    }

    final class Coordinator: NSObject {
        var onDoubleClick: () -> Void
        private weak var targetView: NSView?
        private var recognizer: NSClickGestureRecognizer?

        init(onDoubleClick: @escaping () -> Void) {
            self.onDoubleClick = onDoubleClick
        }

        deinit {
            if let recognizer, let targetView {
                targetView.removeGestureRecognizer(recognizer)
            }
        }

        func installIfNeeded(from view: NSView) {
            guard let targetView = view.superview,
                  self.targetView !== targetView else {
                return
            }

            if let recognizer, let previousTargetView = self.targetView {
                previousTargetView.removeGestureRecognizer(recognizer)
            }

            let recognizer = NSClickGestureRecognizer(target: self, action: #selector(handleDoubleClick(_:)))
            recognizer.numberOfClicksRequired = 2
            recognizer.buttonMask = 0x1

            targetView.addGestureRecognizer(recognizer)
            self.targetView = targetView
            self.recognizer = recognizer
        }

        @objc private func handleDoubleClick(_ recognizer: NSClickGestureRecognizer) {
            guard recognizer.state == .ended else {
                return
            }

            onDoubleClick()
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

                Text(appState.isMonitoring ? appState.t(.monitoringClipboard) : appState.t(.monitoringPaused))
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
            .help(appState.isMonitoring ? appState.t(.togglePauseMonitoring) : appState.t(.toggleResumeMonitoring))

            Button {
                appState.clearHistory()
            } label: {
                Image(systemName: "trash")
                    .frame(width: 20, height: 20)
            }
            .help(appState.t(.clearNonFavoriteClips))
            .disabled(appState.clips.isEmpty)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct SearchField: View {
    @EnvironmentObject private var appState: AppState
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(appState.t(.searchHistory), text: $text)
                .textFieldStyle(.plain)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(appState.t(.clearSearch))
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
        ScrollViewReader { proxy in
            List(appState.filteredClips) { item in
                ClipRowView(item: item)
                    .id(item.id)
                    .listRowBackground(rowBackground(for: item))
                    .background(RowDoubleClickHandler {
                        selectedClipID = item.id
                        appState.paste(item)
                    })
                    .simultaneousGesture(TapGesture(count: 1).onEnded {
                        selectedClipID = item.id
                    })
                    .contextMenu {
                        Button(appState.t(.paste)) {
                            appState.paste(item)
                        }

                        Button(appState.t(.copy)) {
                            appState.copyToPasteboard(item)
                        }

                        Button(item.isFavorite ? appState.t(.removeFavorite) : appState.t(.favorite)) {
                            appState.toggleFavorite(item)
                        }

                        Divider()

                        Button(appState.t(.delete), role: .destructive) {
                            appState.delete(item)
                        }
                    }
            }
            .listStyle(.sidebar)
            .onChange(of: selectedClipID) { clipID in
                scrollToClip(clipID, with: proxy)
            }
            .onChange(of: appState.selectedClipScrollRequest) { _ in
                scrollToClip(selectedClipID, with: proxy)
            }
            .onChange(of: appState.filteredClips) { _ in
                scrollToClip(selectedClipID, with: proxy)
            }
            .overlay {
                if appState.filteredClips.isEmpty {
                    EmptyStateView()
                }
            }
        }
    }

    private func rowBackground(for item: ClipItem) -> Color {
        item.id == selectedClipID ? Color.accentColor.opacity(0.18) : Color.clear
    }

    private func scrollToClip(_ clipID: ClipItem.ID?, with proxy: ScrollViewProxy) {
        guard let clipID else {
            return
        }

        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.12)) {
                proxy.scrollTo(clipID, anchor: .center)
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
                    Text(appState.displayTitle(for: item))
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
            .help(appState.t(.paste))
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

private struct DetailView: View {
    @EnvironmentObject private var appState: AppState
    let item: ClipItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let item {
                HStack(spacing: 8) {
                    Label(appState.label(for: item.kind), systemImage: item.kind.systemImage)
                        .font(.headline)

                    Spacer()

                    Button {
                        appState.toggleFavorite(item)
                    } label: {
                        Image(systemName: item.isFavorite ? "star.fill" : "star")
                            .frame(width: 20, height: 20)
                    }
                    .help(item.isFavorite ? appState.t(.removeFavorite) : appState.t(.favorite))

                    Button {
                        appState.copyToPasteboard(item)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .frame(width: 20, height: 20)
                    }
                    .help(appState.t(.copy))

                    Button {
                        appState.paste(item)
                    } label: {
                        Image(systemName: "arrow.turn.down.left")
                            .frame(width: 20, height: 20)
                    }
                    .help(appState.t(.paste))

                    Button(role: .destructive) {
                        appState.delete(item)
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 20, height: 20)
                    }
                    .help(appState.t(.delete))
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
    @EnvironmentObject private var appState: AppState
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
                Text(appState.t(.imagePreviewUnavailable))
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
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 30))
                .foregroundStyle(.secondary)

            Text(appState.t(.noClipsYet))
                .font(.headline)

            Text(appState.t(.copyWhileRunning))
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
            Text(appState.t(.clipCount, appState.clips.count))
            Text(appState.t(.shortcutHint))
            Spacer()
            Text(appState.statusMessage)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}
