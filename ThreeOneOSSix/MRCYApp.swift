import SwiftUI

@main
struct MRCYExternalApp: App {
    @StateObject private var patchDraftCoordinator = PatchDraftCoordinator()
    @StateObject private var fileOperationCoordinator = FileOperationCoordinator()
    @StateObject private var patchStore = PatchProjectStore()
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.english.rawValue

    init() {
        AntiCrackGuard.hardenProcess()
        setupLogCapture()
    }

    private var language: AppLanguage {
        AppLanguage(rawValue: languageCode) ?? .english
    }

    var body: some Scene {
        WindowGroup {
            MRCYRootView()
                .environmentObject(patchDraftCoordinator)
                .environmentObject(fileOperationCoordinator)
                .environmentObject(patchStore)
                .environment(\.appLanguage, language)
                .environment(\.locale, language.locale)
        }
    }
}