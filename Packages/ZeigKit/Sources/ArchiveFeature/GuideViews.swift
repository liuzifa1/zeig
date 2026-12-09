import SwiftUI
import ZeigCore
import ZeigDesign

/// Settings → Help → App Guide: how each part of the app works.
public struct AppGuideView: View {
    public init() {}

    public var body: some View {
        List {
            ForEach(GuideTopic.app) { GuideTopicLink(topic: $0) }
        }
        .navigationTitle("App Guide")
        .inlineNavigationTitle()
    }
}

/// Settings → Format Guide: every format and setting topic, formats first.
public struct FormatGuideView: View {
    public init() {}

    public var body: some View {
        List {
            Section("Formats") {
                ForEach(GuideTopic.formats) { GuideTopicLink(topic: $0) }
            }
            Section("Settings when creating") {
                ForEach(GuideTopic.settings) { GuideTopicLink(topic: $0) }
            }
        }
        .navigationTitle("Format Guide")
        .inlineNavigationTitle()
    }
}

/// A guide list's row: the topic's title and summary, pushing its page.
private struct GuideTopicLink: View {
    let topic: GuideTopic
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        NavigationLink {
            GuideTopicView(topic: topic)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(topic.title)
                Text(topic.summary).font(fonts.font(.guide, .caption)).foregroundStyle(.secondary)
            }
        }
    }
}

/// One topic's full explanation, as a grouped list: the summary, the Try it demo if the topic
/// has one, then a titled section (with its symbol) for each part. A topic without sections
/// shows its paragraphs instead.
public struct GuideTopicView: View {
    let topic: GuideTopic
    @Environment(\.fontTheme) private var fonts

    public init(topic: GuideTopic) {
        self.topic = topic
    }

    public var body: some View {
        if topic.sections.isEmpty {
            paragraphs
        } else {
            sectioned
        }
    }

    private var sectioned: some View {
        List {
            Section {
                Text(topic.summary)
                    .font(fonts.font(.guide, .headline, weight: .semibold))
                    .padding(.vertical, 4)
            }
            if let demo = GuideDemo.forTopic(topic.id) {
                Section {
                    GuideDemoView(demo: demo)
                        .padding(.vertical, 6)
                } header: {
                    Label("Try it", systemImage: "hand.tap")
                        .font(fonts.font(.indicator, .subheadline))
                }
            }
            ForEach(topic.sections, id: \.self) { section in
                Section {
                    Text(section.text)
                        .font(fonts.font(.guide, .body))
                        .padding(.vertical, 2)
                } header: {
                    Label(section.title, systemImage: section.symbol)
                        .font(fonts.font(.indicator, .subheadline))
                }
            }
            if let footnote = topic.footnote {
                Section {
                    Text(footnote)
                        .font(fonts.font(.guide, .footnote))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(topic.title)
        .inlineNavigationTitle()
    }

    private var paragraphs: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(topic.summary)
                    .font(fonts.font(.guide, .headline, weight: .semibold))
                ForEach(topic.body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(fonts.font(.guide, .body))
                }
            }
            .padding()
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(topic.title)
        .inlineNavigationTitle()
    }
}
