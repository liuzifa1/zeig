import SwiftUI
import ZeigCore
import ZeigDesign

/// Settings → Format Guide: every topic, formats first.
public struct FormatGuideView: View {
    @Environment(\.fontTheme) private var fonts

    public init() {}

    public var body: some View {
        List {
            Section("Formats") {
                ForEach(GuideTopic.formats) { link($0) }
            }
            Section("Settings when creating") {
                ForEach(GuideTopic.settings) { link($0) }
            }
        }
        .navigationTitle("Format Guide")
        .inlineNavigationTitle()
    }

    private func link(_ topic: GuideTopic) -> some View {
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

/// One topic's full explanation: its paragraphs, or for a topic with sections, a grouped list
/// with the summary first and a titled section (with its symbol) for each part.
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
                if let demo = GuideDemo.forTopic(topic.id) {
                    GuideDemoView(demo: demo)
                        .padding(.top, 6)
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
