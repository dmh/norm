import NormCore
import Testing

private let changelog = """
    # Changelog

    All changes of Norm.

    ## Unreleased

    - Not ready.

    ## 0.10.0 Beta (2027-02-10)

    Norm learns your usual levels again.

    ### New

    - **Disk:** see how full it is, also
      with several disks.
    - A second item.

    ### Fixed

    * An old bug.

    ## 0.9.0 Beta (2027-01-15)

    ### Changed

    - Something else.

    ## 0.1.0 Beta (2026-12-28)

    ### New

    - First version.
    """

@Test func onlyTheReleasesAfterTheVersionAreNew() {
    #expect(
        releases(in: changelog, after: "0.1.0").map(\.title)
            == ["0.10.0 Beta (2027-02-10)", "0.9.0 Beta (2027-01-15)"])
    #expect(releases(in: changelog, after: "0.9.0").map(\.title) == ["0.10.0 Beta (2027-02-10)"])
    #expect(releases(in: changelog, after: "0.10.0").isEmpty)
    #expect(releases(in: "404: Not Found", after: "0.1.0").isEmpty)
}

@Test(arguments: ["\n", "\r\n"])
func aReleaseKeepsItsHeadingsAndItems(lineEnd: String) throws {
    let text = changelog.replacing("\n", with: lineEnd)
    let release = try #require(releases(in: text, after: "0.9.0").first)
    #expect(
        release.lines == [
            .text("Norm learns your usual levels again."),
            .heading("New"),
            .item("**Disk:** see how full it is, also with several disks."),
            .item("A second item."),
            .heading("Fixed"),
            .item("An old bug."),
        ])
}
