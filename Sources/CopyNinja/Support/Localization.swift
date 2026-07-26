import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english
    case simplifiedChinese

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system:
            "跟随系统 / System"
        case .english:
            "English"
        case .simplifiedChinese:
            "简体中文"
        }
    }
}

enum L10nKey: String {
    case accessibilityPermission
    case accessibilityPrompt
    case appTitle
    case capturedImageClip
    case capturedTextClip
    case clearHistory
    case clearNonFavoriteClips
    case clearNonFavorites
    case clearSearch
    case clipCount
    case clipboard
    case clipboardMonitoringPaused
    case clipboardMonitoringResumed
    case copiedClipAccessibilityRequired
    case copiedClipPasteCancelled
    case copiedToPasteboard
    case copy
    case copySelectedClip
    case copyWhileRunning
    case delete
    case deletedClip
    case deleteClipsOlderThanDays
    case favorite
    case favoritesAreKept
    case history
    case image
    case imageClip
    case imagePreviewUnavailable
    case keepUpToClips
    case language
    case movedExistingClipToTop
    case monitoringClipboard
    case monitoringPaused
    case noClipSelected
    case noClipsYet
    case openPrompt
    case paste
    case pastedClip
    case pauseMonitoring
    case retention
    case recentClips
    case removeFavorite
    case requiredForAutomaticPaste
    case resumeMonitoring
    case searchHistory
    case storageLimit
    case showCopyNinja
    case text
    case textPasteModeRequiresText
    case togglePauseMonitoring
    case toggleResumeMonitoring
    case pasteClip
    case shortcutHint
    case quitCopyNinja
    case quickPanelShortcutHint
    case ready
    case transformPaste
    case transformPasteHint
    case convertFullWidthToHalfWidth
    case removeTrackingParameters
    case tidyWhitespace
    case loadHistoryFailed
    case saveHistoryFailed
}

enum L10n {
    static func text(_ key: L10nKey, language: AppLanguage, _ args: CVarArg...) -> String {
        text(key, language: language, arguments: args)
    }

    static func text(_ key: L10nKey, language: AppLanguage, arguments args: [CVarArg]) -> String {
        let template = table(for: effectiveLanguage(language))[key] ?? english[key] ?? key.rawValue

        guard !args.isEmpty else {
            return template
        }

        return String(format: template, locale: locale(for: effectiveLanguage(language)), arguments: args)
    }

    private static func effectiveLanguage(_ language: AppLanguage) -> AppLanguage {
        switch language {
        case .english, .simplifiedChinese:
            return language
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
            return preferred.hasPrefix("zh") ? .simplifiedChinese : .english
        }
    }

    private static func locale(for language: AppLanguage) -> Locale {
        switch language {
        case .simplifiedChinese:
            Locale(identifier: "zh-Hans")
        case .system, .english:
            Locale(identifier: "en")
        }
    }

    private static func table(for language: AppLanguage) -> [L10nKey: String] {
        switch language {
        case .simplifiedChinese:
            simplifiedChinese
        case .system, .english:
            english
        }
    }

    private static let english: [L10nKey: String] = [
        .accessibilityPermission: "Accessibility Permission...",
        .accessibilityPrompt: "Accessibility permission",
        .appTitle: "copyNinja",
        .capturedImageClip: "Captured image clip",
        .capturedTextClip: "Captured text clip",
        .clearHistory: "Clear History",
        .clearNonFavoriteClips: "Clear non-favorite clips",
        .clearNonFavorites: "Clear Non-Favorites",
        .clearSearch: "Clear search",
        .clipCount: "%d clips",
        .clipboard: "Clipboard",
        .clipboardMonitoringPaused: "Clipboard monitoring paused",
        .clipboardMonitoringResumed: "Clipboard monitoring resumed",
        .copiedClipAccessibilityRequired: "Copied clip. Enable Accessibility permission for automatic paste.",
        .copiedClipPasteCancelled: "Copied clip. Automatic paste was cancelled because the target or clipboard changed.",
        .copiedToPasteboard: "Copied to pasteboard",
        .copy: "Copy",
        .copySelectedClip: "Copy Selected Clip",
        .copyWhileRunning: "Copy text or an image while copyNinja is running.",
        .delete: "Delete",
        .deletedClip: "Deleted clip",
        .deleteClipsOlderThanDays: "Delete clips older than %d days",
        .favorite: "Favorite",
        .favoritesAreKept: "Favorite clips are kept during automatic cleanup.",
        .history: "History",
        .image: "Image",
        .imageClip: "Image clip",
        .imagePreviewUnavailable: "Image preview unavailable",
        .keepUpToClips: "Keep up to %d non-favorite clips",
        .language: "Language",
        .movedExistingClipToTop: "Moved existing clip to top",
        .monitoringClipboard: "Monitoring clipboard",
        .monitoringPaused: "Monitoring paused",
        .noClipSelected: "No clip selected",
        .noClipsYet: "No clips yet",
        .openPrompt: "Open Prompt",
        .paste: "Paste",
        .pastedClip: "Pasted clip",
        .pauseMonitoring: "Pause Monitoring",
        .retention: "Retention",
        .recentClips: "Recent Clips",
        .removeFavorite: "Remove Favorite",
        .requiredForAutomaticPaste: "Required for automatic paste into the previous app.",
        .resumeMonitoring: "Resume Monitoring",
        .searchHistory: "Search history",
        .storageLimit: "Keep storage under %@",
        .shortcutHint: "Option-Command-V opens copyNinja",
        .showCopyNinja: "Show copyNinja",
        .text: "Text",
        .textPasteModeRequiresText: "Plain-text and transformed paste require a text clip.",
        .togglePauseMonitoring: "Pause monitoring",
        .toggleResumeMonitoring: "Resume monitoring",
        .pasteClip: "Paste: %@",
        .quitCopyNinja: "Quit copyNinja",
        .quickPanelShortcutHint: "Return paste · ⌥Return plain text · ⌃Return transform · 1–0 quick paste · / search",
        .ready: "Ready",
        .transformPaste: "Transformed Paste",
        .transformPasteHint: "Use Control-Return in the quick panel or manager.",
        .convertFullWidthToHalfWidth: "Convert full-width ASCII to half-width",
        .removeTrackingParameters: "Remove URL tracking parameters",
        .tidyWhitespace: "Collapse whitespace",
        .loadHistoryFailed: "Could not load history: %@",
        .saveHistoryFailed: "Could not save history: %@"
    ]

    private static let simplifiedChinese: [L10nKey: String] = [
        .accessibilityPermission: "辅助功能权限...",
        .accessibilityPrompt: "辅助功能权限",
        .appTitle: "copyNinja",
        .capturedImageClip: "已捕获图片剪贴内容",
        .capturedTextClip: "已捕获文本剪贴内容",
        .clearHistory: "清空历史",
        .clearNonFavoriteClips: "清空非收藏剪贴内容",
        .clearNonFavorites: "清空非收藏",
        .clearSearch: "清空搜索",
        .clipCount: "%d 条剪贴内容",
        .clipboard: "剪贴板",
        .clipboardMonitoringPaused: "已暂停剪贴板监听",
        .clipboardMonitoringResumed: "已恢复剪贴板监听",
        .copiedClipAccessibilityRequired: "已复制剪贴内容。开启辅助功能权限后可自动粘贴。",
        .copiedClipPasteCancelled: "已复制剪贴内容。目标应用或剪贴板发生变化，已取消自动粘贴。",
        .copiedToPasteboard: "已复制到剪贴板",
        .copy: "复制",
        .copySelectedClip: "复制选中内容",
        .copyWhileRunning: "copyNinja 运行时，复制文本或图片后会自动记录。",
        .delete: "删除",
        .deletedClip: "已删除剪贴内容",
        .deleteClipsOlderThanDays: "删除超过 %d 天的剪贴内容",
        .favorite: "收藏",
        .favoritesAreKept: "自动清理会保留收藏内容。",
        .history: "历史",
        .image: "图片",
        .imageClip: "图片剪贴内容",
        .imagePreviewUnavailable: "无法预览图片",
        .keepUpToClips: "最多保留 %d 条非收藏剪贴内容",
        .language: "语言",
        .movedExistingClipToTop: "已将已有剪贴内容移到顶部",
        .monitoringClipboard: "正在监听剪贴板",
        .monitoringPaused: "已暂停监听",
        .noClipSelected: "未选择剪贴内容",
        .noClipsYet: "暂无剪贴内容",
        .openPrompt: "打开授权提示",
        .paste: "粘贴",
        .pastedClip: "已粘贴剪贴内容",
        .pauseMonitoring: "暂停监听",
        .retention: "保留策略",
        .recentClips: "最近剪贴内容",
        .removeFavorite: "取消收藏",
        .requiredForAutomaticPaste: "自动粘贴到上一个 App 需要开启此权限。",
        .resumeMonitoring: "继续监听",
        .searchHistory: "搜索历史",
        .storageLimit: "存储占用低于 %@",
        .shortcutHint: "Option-Command-V 打开 copyNinja",
        .showCopyNinja: "显示 copyNinja",
        .text: "文本",
        .textPasteModeRequiresText: "纯文本和转换粘贴仅适用于文本剪贴内容。",
        .togglePauseMonitoring: "暂停监听",
        .toggleResumeMonitoring: "继续监听",
        .pasteClip: "粘贴：%@",
        .quitCopyNinja: "退出 copyNinja",
        .quickPanelShortcutHint: "回车粘贴 · ⌥回车纯文本 · ⌃回车转换 · 1–0 快速粘贴 · / 搜索",
        .ready: "就绪",
        .transformPaste: "转换粘贴",
        .transformPasteHint: "在快捷面板或主窗口中按 Control-回车使用。",
        .convertFullWidthToHalfWidth: "全角 ASCII 转半角",
        .removeTrackingParameters: "清除 URL 跟踪参数",
        .tidyWhitespace: "整理连续空白",
        .loadHistoryFailed: "无法加载历史：%@",
        .saveHistoryFailed: "无法保存历史：%@"
    ]
}
