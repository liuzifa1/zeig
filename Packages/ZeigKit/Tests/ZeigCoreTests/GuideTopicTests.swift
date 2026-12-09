import Testing
@testable import ZeigCore

@Suite struct GuideTopicTests {
    @Test func topicIDsAreUnique() {
        let ids = GuideTopic.all.map(\.id)
        #expect(Set(ids).count == ids.count, "duplicate ids: \(ids.filter { id in ids.filter { $0 == id }.count > 1 })")
    }

    /// The guide shows topics as titled parts; one without them would fall back to a wall of text.
    @Test func everyTopicIsSectioned() {
        let plain = GuideTopic.all.filter { $0.sections.isEmpty }.map(\.id)
        #expect(plain.isEmpty, "topics without sections: \(plain)")
    }

    /// `body` is the plain text of the sections, so tests and search see the same words.
    @Test func bodyFollowsTheSections() {
        for topic in GuideTopic.all {
            #expect(Array(topic.body.prefix(topic.sections.count)) == topic.sections.map(\.text), "\(topic.id)")
        }
    }

    @Test func appGuideIsSeparateFromTheFormatGuide() {
        #expect(!GuideTopic.app.isEmpty)
        #expect(GuideTopic.app.allSatisfy { $0.id.hasPrefix("app-") })
        #expect(GuideTopic.all.count == GuideTopic.formats.count + GuideTopic.settings.count + GuideTopic.app.count)
    }
}
