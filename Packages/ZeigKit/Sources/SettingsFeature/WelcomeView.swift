import SwiftUI
import ZeigDesign

/// The welcome guide, in the same format as Filz!'s first-run setup (`InitialSetupView` in the
/// Filz! project), so the two apps introduce themselves the same way:
/// - a sheet with its own navigation bar whose title is the step ("1/5"); it can't be swiped
///   away, and there's no Skip: the bottom button is the only way through;
/// - one page at a time, swapped with a blur (`.blurReplace`, `.smooth`), not a swiping pager;
/// - each page: a large SF Symbol in the accent color that bounces once when the page appears,
///   then a left-aligned large title and a secondary message;
/// - glass capsule buttons at the bottom (bordered before iOS 26).
///
/// On the first launch (until it's finished, `AppSettings.hasSeenWelcome`) and again from
/// Settings › Developer › Show Welcome Guide.
public struct WelcomeView: View {
    let finish: () -> Void

    private enum Page: Int, CaseIterable {
        case welcome
        case whereFilesAre
        case whatItDoes
        case rarCreation
        case finished

        var number: Int { rawValue + 1 }
    }

    @State private var page = Page.welcome
    @State private var symbolAnimationTrigger = 0

    public init(finish: @escaping () -> Void) {
        self.finish = finish
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Group {
                    switch page {
                    case .welcome:
                        welcomePage
                    case .whereFilesAre:
                        whereFilesArePage
                    case .whatItDoes:
                        whatItDoesPage
                    case .rarCreation:
                        rarCreationPage
                    case .finished:
                        finishedPage
                    }
                }
                .id(page)
                .transition(.blurReplace)

                Spacer(minLength: 32)
                pageActions
            }
            .padding(.horizontal, 36)
            .padding(.top, 20)
            .padding(.bottom, 28)
            .navigationTitle(Text(verbatim: "\(page.number)/\(Page.allCases.count)"))
            .inlineNavigationTitle()
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
    }

    // MARK: Pages

    private var welcomePage: some View {
        WelcomePageLayout(
            title: "Welcome to \(AppInfo.displayName)",
            message: "This short guide shows you around. It takes less than a minute."
        ) {
            Image(systemName: "hand.wave")
                .symbolEffect(.bounce.up.byLayer, options: .nonRepeating, value: symbolAnimationTrigger)
                .onAppear(perform: playSymbolAnimation)
        }
    }

    private var whereFilesArePage: some View {
        WelcomePageLayout(
            title: "Where Your Files Are",
            message: "Everything \(AppInfo.displayName) opens and makes lives in its own folder. In the Files app, find it under On My iPhone › \(AppInfo.displayName), where you can also add files for it."
        ) {
            Image(systemName: "folder")
                .symbolEffect(.bounce, options: .nonRepeating, value: symbolAnimationTrigger)
                .onAppear(perform: playSymbolAnimation)
        }
    }

    private var whatItDoesPage: some View {
        WelcomePageLayout(
            title: "Open and Make Archives",
            message: "Extract and compress all the common archive formats, look inside an archive before you extract it, and protect the ones you make with a password."
        ) {
            Image(systemName: "doc.zipper")
                .symbolEffect(.bounce, options: .nonRepeating, value: symbolAnimationTrigger)
                .onAppear(perform: playSymbolAnimation)
        }
    }

    private var rarCreationPage: some View {
        WelcomePageLayout(
            title: "Make RAR Archives Too",
            message: "Besides opening RAR archives, \(AppInfo.displayName) can create them. Choose RAR when you make a new archive."
        ) {
            Image(systemName: "archivebox")
                .symbolEffect(.bounce, options: .nonRepeating, value: symbolAnimationTrigger)
                .onAppear(perform: playSymbolAnimation)
        }
    }

    private var finishedPage: some View {
        WelcomePageLayout(
            title: "Enjoy \(AppInfo.displayName)",
            message: "You’re all set. Have fun with your archives."
        ) {
            Image(systemName: "checkmark.circle")
                .symbolEffect(.bounce.up.byLayer, options: .nonRepeating, value: symbolAnimationTrigger)
                .onAppear(perform: playSymbolAnimation)
        }
    }

    // MARK: Actions

    @ViewBuilder
    private var pageActions: some View {
        VStack(spacing: 12) {
            switch page {
            case .welcome:
                primaryButton("Continue") { advance(to: .whereFilesAre) }
            case .whereFilesAre:
                primaryButton("Continue") { advance(to: .whatItDoes) }
            case .whatItDoes:
                primaryButton("Continue") { advance(to: .rarCreation) }
            case .rarCreation:
                primaryButton("Continue") { advance(to: .finished) }
            case .finished:
                primaryButton("Get Started", action: finish)
            }
        }
    }

    private func primaryButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 30)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .modifier(WelcomePrimaryButtonStyle())
    }

    private func playSymbolAnimation() {
        symbolAnimationTrigger += 1
    }

    private func advance(to nextPage: Page) {
        withAnimation(.smooth) {
            page = nextPage
        }
    }
}

/// Filz!'s primary setup button: prominent glass on 26+, bordered prominent before.
private struct WelcomePrimaryButtonStyle: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}

/// One page, as Filz! lays it out: the symbol large in the accent color, centred in a 210 pt
/// band, then the title and the message, left-aligned, at most 520 wide.
private struct WelcomePageLayout<Symbol: View>: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    @ViewBuilder let symbol: Symbol

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            symbol
                .font(.system(size: 104, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity)
                .frame(height: 210)
                .padding(.bottom, 26)
                .accessibilityHidden(true)

            Text(title)
                .font(.largeTitle.bold())
                .multilineTextAlignment(.leading)
                .accessibilityAddTraits(.isHeader)

            Text(message)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    WelcomeView {}
}
