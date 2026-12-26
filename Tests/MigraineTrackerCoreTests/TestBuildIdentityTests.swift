import MigraineTrackerCore
import Testing

private let commit = "0123456789abcdef0123456789abcdef01234567"

@Test func testBuildsShowTheirVersionBuildAndShortCommit() throws {
  let identity = try #require(
    TestBuildIdentity(infoDictionary: [
      "CFBundleShortVersionString": "1.0.1", "CFBundleVersion": "42.1",
      // The key Publish's scripts/testflight writes into test builds.
      "MigraineTrackerTestBuildCommit": commit,
    ]))
  #expect(identity.versionAndBuild == "1.0.1 (42.1)")
  #expect(identity.shortCommit == "0123456")
  #expect(identity.commit == commit)
}

@Test func theCommitLinksToItsPageOnGitHub() throws {
  let identity = try #require(TestBuildIdentity(version: "1.0.1", build: "42.1", commit: commit))
  #expect(
    identity.commitURL.absoluteString
      == "https://github.com/lunchbox-labs/migraine-tracker/commit/\(commit)")
}

@Test func buildsWithoutARecordedCommitShowNothing() {
  #expect(
    TestBuildIdentity(infoDictionary: [
      "CFBundleShortVersionString": "1.0.1", "CFBundleVersion": "42.1",
    ]) == nil)
}
