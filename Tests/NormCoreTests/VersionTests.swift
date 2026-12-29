import Foundation
import NormCore
import Testing

@Test func theReleasePageNamesTheVersion() throws {
    let releases = try #require(URL(string: "https://github.com/dmh/norm/releases"))
    #expect(releaseVersion(in: releases.appending(path: "tag/1.2.3")) == "1.2.3")
    #expect(releaseVersion(in: releases.appending(path: "tag/v1.2.3")) == "1.2.3")
    // Without a release, GitHub shows the list, and for an unknown project the address stays as it was.
    #expect(releaseVersion(in: releases) == nil)
    #expect(releaseVersion(in: releases.appending(path: "latest")) == nil)
}

@Test func versionsAreComparedAsNumbers() {
    #expect(isNewer("1.10.0", than: "1.9.0"))
    #expect(isNewer("1.9.1", than: "1.9"))
    #expect(!isNewer("1.9.0", than: "1.9.0"))
    #expect(!isNewer("1.9.0", than: "1.10.0"))
}
