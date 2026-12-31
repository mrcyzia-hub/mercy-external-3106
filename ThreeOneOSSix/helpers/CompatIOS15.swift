import SwiftUI

/// iOS 15 compatible replacements for the small set of iOS 16+ SwiftUI APIs
/// used by the MRCY External panel UI. On iOS 16+ every wrapper forwards to
/// the native SwiftUI implementation so behaviour is unchanged; on iOS 15 it
/// falls back to the closest available equivalent.
struct CompatNavigationStack<Content: View>: View {
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            SwiftUI.NavigationStack { content() }
        } else {
            NavigationView { content() }
                .navigationViewStyle(.stack)
        }
    }
}

/// Fallback for `LabeledContent` (iOS 16+). Keeps the same label/content look
/// on iOS 15 through an HStack.
struct CompatLabeledContent<Content: View>: View {
    private let title: String
    private let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    init(_ title: String, value: String) where Content == Text {
        self.title = title
        self.content = { Text(value) }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            content()
                .multilineTextAlignment(.trailing)
        }
    }
}

extension View {
    @ViewBuilder
    func compatScrollDismissesKeyboard() -> some View {
        if #available(iOS 16.0, *) {
            scrollDismissesKeyboard(.interactively)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollContentBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) {
            scrollContentBackground(.hidden)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatHideNavigationBar() -> some View {
        if #available(iOS 16.0, *) {
            toolbar(.hidden, for: .navigationBar)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatToolbarBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) {
            toolbarBackground(.hidden, for: .navigationBar)
        } else {
            self
        }
    }
}
