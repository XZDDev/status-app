import SwiftUI
import UIKit

struct SettingsView: View {
    /// Presents the onboarding tutorial again from the app-level sheet host.
    let startOnboardingAction: () -> Void

    @State private var presentedWebPage: SettingsWebPage?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "Unknown"
    }

    private var usesIPadLayout: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    var body: some View {
        NavigationStack {
            ZStack {
                OliloDarkGradientBackground()

                if usesIPadLayout {
                    iPadSettingsGrid
                } else {
                    settingsForm
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    OliloToolbarLogo()
                }
            }
        }
        .tint(Color.oliloTheme)
        .modifier(
            SettingsWebPagePresenter(
                webPage: $presentedWebPage,
                usesIPadLayout: usesIPadLayout
            )
        )
    }

    private var settingsForm: some View {
        Form {
            Section("Notifications") {
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    SettingsRowLabel(title: "Status Updates", systemImage: "bell.badge")
                }
            }

            Section("Appearance") {
                NavigationLink {
                    AppearanceSettingsView()
                } label: {
                    SettingsRowLabel(title: "Theme", systemImage: "paintpalette")
                }
            }

            Section("Support") {
                NavigationLink {
                    ContactUsView()
                } label: {
                    SettingsRowLabel(title: "Contact Us", systemImage: "envelope")
                }
                Link(destination: URL(string: "https://gitlab.com/team-olilo/olilo-status/-/boards/11373269")!) {
                    SettingsRowLabel(title: "Report a Problem", systemImage: "exclamationmark.bubble")
                }
            }

            Section("Contributors") {
                NavigationLink {
                    CreditsView()
                } label: {
                    SettingsRowLabel(title: "Credits", systemImage: "megaphone")
                }
            }

            Section("Compliance") {
                Button { presentedWebPage = .privacyPolicy } label: {
                    SettingsRowLabel(title: "Privacy Policy", systemImage: "hand.raised")
                }
                .buttonStyle(.plain)
                Button { presentedWebPage = .termsAndConditions } label: {
                    SettingsRowLabel(title: "Terms & Conditions", systemImage: "doc.plaintext")
                }
                .buttonStyle(.plain)
            }

            Section("Version") {
                Link(destination: URL(string: "https://gitlab.com/team-olilo/status-app")!) {
                    SettingsAssetRowLabel(title: "Contribute to Olilo Status", imageName: "GitLab")
                }
                .listRowSeparator(.hidden)

                Text(appVersion)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityLabel("App version \(appVersion)")
                    .listRowSeparator(.hidden)

                VStack(spacing: 10) {
                    SettingsLogo()
                    Text("© 2026-2027 Olilo UK & Ireland Ltd. Company number: 16352417")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .listRowSeparator(.hidden)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var iPadSettingsGrid: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                alignment: .leading,
                spacing: 16
            ) {
                SettingsSectionCard(title: "Notifications") {
                    NavigationLink { NotificationSettingsView() } label: {
                        SettingsCardRow(title: "Status Updates", systemImage: "bell.badge")
                    }
                }
                SettingsSectionCard(title: "Appearance") {
                    NavigationLink { AppearanceSettingsView() } label: {
                        SettingsCardRow(title: "Theme", systemImage: "paintpalette")
                    }
                }
                SettingsSectionCard(title: "Support") {
                    NavigationLink { ContactUsView() } label: {
                        SettingsCardRow(title: "Contact Us", systemImage: "envelope")
                    }
                    SettingsCardDivider()
                    Link(destination: URL(string: "https://gitlab.com/team-olilo/olilo-status/-/boards/11373269")!) {
                        SettingsCardRow(title: "Report a Problem", systemImage: "exclamationmark.bubble", isExternal: true)
                    }
                }
                SettingsSectionCard(title: "Compliance") {
                    Button { presentedWebPage = .privacyPolicy } label: {
                        SettingsCardRow(title: "Privacy Policy", systemImage: "hand.raised")
                    }
                    SettingsCardDivider()
                    Button { presentedWebPage = .termsAndConditions } label: {
                        SettingsCardRow(title: "Terms & Conditions", systemImage: "doc.plaintext")
                    }
                }
                SettingsSectionCard(title: "Contributors") {
                    NavigationLink { CreditsView() } label: {
                        SettingsCardRow(title: "Credits", systemImage: "megaphone")
                    }
                }
                SettingsSectionCard(title: "Version") {
                    versionContent
                }
            }
            .padding(16)
        }
        .scrollContentBackground(.hidden)
    }

    private var versionContent: some View {
        VStack(spacing: 14) {
            Link(destination: URL(string: "https://gitlab.com/team-olilo/status-app")!) {
                SettingsAssetRowLabel(title: "Contribute to Olilo Status", imageName: "GitLab")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(appVersion)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                }
                .accessibilityLabel("App version \(appVersion)")
            SettingsLogo()
            Text("© 2026-2027 Olilo UK & Ireland Ltd. Company number: 16352417")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SettingsSectionCard<Content: View>: View {
    let title: String
    private let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            VStack(spacing: 0) {
                content
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.oliloCardBackground)
                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        )
    }
}

private struct SettingsCardRow: View {
    let title: String
    let systemImage: String
    var isExternal = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(Color.oliloTheme)
                .frame(width: 22)
            Text(title)
                .foregroundStyle(.white)
            Spacer()
            Image(systemName: isExternal ? "arrow.up.forward.square" : "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

private struct SettingsCardDivider: View {
    var body: some View {
        Divider().overlay(.white.opacity(0.12))
    }
}

struct IPadReadableContent: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var usesIPadLayout: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular
    }

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: usesIPadLayout ? 760 : .infinity)
            .padding(.horizontal, usesIPadLayout ? 32 : 0)
    }
}

extension View {
    func iPadReadableContent() -> some View {
        modifier(IPadReadableContent())
    }
}

private struct SettingsWebPagePresenter: ViewModifier {
    @Binding var webPage: SettingsWebPage?
    let usesIPadLayout: Bool

    func body(content: Content) -> some View {
        if usesIPadLayout {
            content.fullScreenCover(item: $webPage) { webPage in
                OliloWebViewSheet(title: webPage.title, url: webPage.url)
                    .ignoresSafeArea(edges: .bottom)
            }
        } else {
            content.sheet(item: $webPage) { webPage in
                OliloWebViewSheet(title: webPage.title, url: webPage.url)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }
}

private enum SettingsWebPage: Identifiable {
    case privacyPolicy
    case termsAndConditions

    var id: String { title }

    var title: String {
        switch self {
        case .privacyPolicy: return "Privacy Policy"
        case .termsAndConditions: return "Terms & Conditions"
        }
    }

    var url: URL {
        switch self {
        case .privacyPolicy: return URL(string: "https://olilo.co.uk/privacy")!
        case .termsAndConditions: return URL(string: "https://olilo.co.uk/terms")!
        }
    }
}

private struct SettingsRowLabel: View {
    let title: String
    let systemImage: String
    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(.white)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Color.oliloTheme)
        }
    }
}

private struct SettingsAssetRowLabel: View {
    let title: String
    let imageName: String

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(.white)
        } icon: {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
        }
    }
}

private struct SettingsLogo: View {
    var body: some View {
        Image("Olilo")
            .resizable()
            .scaledToFit()
            .frame(height: 44)
            .accessibilityHidden(true)
    }
}
