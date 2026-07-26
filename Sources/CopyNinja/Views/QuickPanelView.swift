import SwiftUI

struct QuickPanelView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var isSearchFocused: Bool

    private var visibleClips: [ClipItem] {
        Array(appState.filteredClips.prefix(10))
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(visibleClips.enumerated()), id: \.element.id) { index, item in
                            quickRow(item, index: index)
                                .id(item.id)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: appState.selectedClipID) { clipID in
                    guard let clipID else {
                        return
                    }

                    withAnimation(.easeInOut(duration: 0.1)) {
                        proxy.scrollTo(clipID, anchor: .center)
                    }
                }
            }
            .overlay {
                if visibleClips.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 28))
                        Text(appState.t(.noClipsYet))
                            .font(.headline)
                    }
                    .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text(appState.t(.quickPanelShortcutHint))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: 480, height: 520)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .onAppear {
            isSearchFocused = true
            appState.selectFallbackClipIfNeeded()
        }
        .onChange(of: appState.quickPanelSearchFocusRequest) { _ in
            isSearchFocused = true
        }
        .onChange(of: appState.searchText) { value in
            if !value.isEmpty {
                appState.isQuickPanelSearchActive = true
            }
            appState.selectFallbackClipIfNeeded()
        }
        .onChange(of: appState.filteredClips) { _ in
            appState.selectFallbackClipIfNeeded()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.accentColor)

            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField(appState.t(.searchHistory), text: $appState.searchText)
                    .textFieldStyle(.plain)
                    .focused($isSearchFocused)
                    .onTapGesture {
                        appState.isQuickPanelSearchActive = true
                    }

                if !appState.searchText.isEmpty {
                    Button {
                        appState.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                Color(nsColor: .controlBackgroundColor),
                in: RoundedRectangle(cornerRadius: 8)
            )
        }
        .padding(12)
    }

    private func quickRow(_ item: ClipItem, index: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(index == 9 ? "0" : "\(index + 1)")
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 24)
                .background(
                    Color(nsColor: .controlBackgroundColor),
                    in: RoundedRectangle(cornerRadius: 5)
                )

            Image(systemName: item.kind.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(appState.displayTitle(for: item))
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)

                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }

                Text(item.preview)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            item.id == appState.selectedClipID
                ? Color.accentColor.opacity(0.2)
                : Color.clear,
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            appState.selectedClipID = item.id
            appState.paste(item)
        }
        .simultaneousGesture(TapGesture().onEnded {
            appState.selectedClipID = item.id
        })
    }
}
