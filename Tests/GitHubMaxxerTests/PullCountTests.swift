import Testing

@testable import GitHubMaxxer

struct PullCountTests {
  @Test func pluralizesPullRequests() {
    #expect(pullCount(0) == "0 PRs")
    #expect(pullCount(1) == "1 PR")
    #expect(pullCount(3) == "3 PRs")
  }

  @Test func inflectsAccountsAndRepositories() {
    #expect(String(inflecting: "^[\(1) repository](inflect: true)") == "1 repository")
    #expect(String(inflecting: "^[\(2) account](inflect: true)") == "2 accounts")
  }
}
