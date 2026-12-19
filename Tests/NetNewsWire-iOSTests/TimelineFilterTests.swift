import Articles
import RSParser
import Testing
import UIKit
@testable import Account
@testable import NetNewsWire

@MainActor @Suite(.serialized) struct TimelineFilterTests {

	@Test func starsAreTemporaryAndScopedToTheSelectedItem() {
		let state = HidingReadArticlesState()
		let feed = SidebarItemIdentifier.feed("account", "feed")
		let folder = SidebarItemIdentifier.folder("account", "folder")
		#expect(state.timelineFilter(for: feed) == .all)
		#expect(state.timelineFilter(for: folder) == .unread)

		state.setTimelineFilter(.starred, for: feed)
		#expect(state.timelineFilter(for: feed) == .starred)
		#expect(state.timelineFilter(for: .feed("other", "feed")) == .all)
		#expect(state.timelineFilter(for: folder) == .unread)
		state.resetTemporaryFilter()
		#expect(state.timelineFilter(for: feed) == .all)

		state.setTimelineFilter(.starred, for: folder)
		#expect(state.timelineFilter(for: folder) == .starred)
		state.resetTemporaryFilter()
		#expect(state.timelineFilter(for: folder) == .unread)
	}

	@Test func smartFeedsRetainTheirOwnReadFilters() throws {
		let state = HidingReadArticlesState()
		let smartFeeds = SmartFeedsController.shared
		for smartFeed in [smartFeeds.unreadFeed, smartFeeds.todayFeed, smartFeeds.starredFeed] as [SidebarItem] {
			let id = try #require(smartFeed.sidebarItemID)
			let hidesRead = state.isHidingReadArticles(for: id)
			state.setTimelineFilter(.starred, for: id)
			#expect(state.timelineFilter(for: id) == nil)
			#expect(state.isHidingReadArticles(for: id) == hidesRead)
		}
		let unreadID = try #require(smartFeeds.unreadFeed.sidebarItemID)
		#expect(state.isHidingReadArticles(for: unreadID))
		#expect(!state.canToggleHidingReadArticles(for: unreadID))
	}

	@Test func starredFetchIncludesReadItemsAndRespectsFeedFolderAndAccount() async throws {
		let account = try temporaryAccount()
		defer { removeTemporaryAccount(account) }
		let other = try temporaryAccount()
		defer { removeTemporaryAccount(other) }
		let folder = try #require(account.ensureFolder(with: "Folder"))
		let first = try await seedFeed("first", account: account, folder: folder)
		let second = try await seedFeed("second", account: account, folder: folder)
		let outside = try await seedFeed("outside", account: account)
		let duplicate = try await seedFeed("first", account: other)

		let all = await fetch([first])
		#expect(all.count == 3)
		let unread = await fetch([folder])
		#expect(unread.count == 4)
		#expect(unread.allSatisfy { !$0.status.read })

		let duplicateStars = await duplicate.fetchStarredArticlesAsync()
		let otherID = try #require(duplicateStars.first?.articleID)
		let exception = SingleArticleFetcher(account: other, articleID: otherID)
		let stars = await fetch([first, exception], starredOnly: true)
		#expect(stars.count == 2)
		#expect(stars.contains(accountID: account.accountID, articleID: otherID))
		#expect(stars.allSatisfy { $0.accountID == account.accountID && $0.feedID == first.feedID && $0.status.starred })
		#expect(stars.unreadArticles().count == 1)

		let folderStars = await fetch([folder], starredOnly: true)
		#expect(folderStars.count == 4)
		#expect(Set(folderStars.map(\.feedID)) == [first.feedID, second.feedID])
		#expect(folderStars.allSatisfy { $0.accountID == account.accountID && $0.status.starred })
		let global = await account.fetchArticlesAsync(.starred())
		#expect(global.count == 6)
		#expect(global.contains { $0.feedID == outside.feedID })

		folder.removeFeedsFromTreeAtTopLevel([first, second])
		let empty = await fetch([folder], starredOnly: true)
		#expect(empty.isEmpty)
	}

	@Test func rapidChangesUnstarUndoAndReturningToTheFeed() async throws {
		try await withTimeline { coordinator, timeline, account, folder, feed in
			let unreadIDs = Set(coordinator.articles.filter { !$0.status.read }.map(\.uniqueID))
			#expect(unreadIDs == ["unread-star", "unread"])
			let opened = try #require(coordinator.articles.first { $0.status.read })
			coordinator.currentArticle = opened

			coordinator.setTimelineFilter(.starred)
			coordinator.setTimelineFilter(.all)
			coordinator.setTimelineFilter(.unread)
			coordinator.setTimelineFilter(.starred)
			try await waitUntil { !coordinator.isChangingTimelineFilter }
			#expect(coordinator.timelineFilter == .starred)
			#expect(coordinator.articles.count == 2)
			#expect(coordinator.articles.allSatisfy { $0.status.starred })
			#expect(coordinator.timelineUnreadCount == 1)
			let afterSwitch = await feed.fetchUnreadArticlesAsync()
			#expect(Set(afterSwitch.map(\.uniqueID)) == unreadIDs)
			#expect(AppDefaults.feedsHidingReadArticles[account.accountID]?.contains(feed.feedID) == true)

			let button = try #require(timeline.navigationItem.rightBarButtonItem)
			let menu = try #require(button.menu)
			let actions = try #require(menu.children as? [UIAction])
			#expect(actions.first?.title == NSLocalizedString("Search Articles", comment: "Search Articles"))
			let choices = actions.dropFirst()
			#expect(choices.map { $0.title } == [
				NSLocalizedString("All", comment: "Timeline filter for all articles in the current feed or folder"),
				NSLocalizedString("Unread", comment: "Unread"),
				NSLocalizedString("Starred", comment: "Starred")
			])
			#expect(choices.map { $0.state } == [.off, .off, .on])
			#expect(button.accessibilityValue == choices.last?.title)

			let undo = UndoManager()
			defer { undo.removeAllActions() }
			let unstar = try #require(MarkStatusCommand(initialArticles: [opened], markingStarred: false, undoManager: undo))
			unstar.perform()
			try await waitUntil { coordinator.articles.count == 1 }
			#expect(coordinator.articles.first?.uniqueID == "unread-star")
			#expect(coordinator.currentArticle == opened)
			undo.undo()
			try await waitUntil { coordinator.articles.count == 2 }
			#expect(coordinator.articles.contains(opened))
			#expect(opened.status.read)

			coordinator.selectFeed(folder)
			try await waitUntil { coordinator.timelineFilter == .unread && coordinator.articles.count == 2 }
			#expect(coordinator.articles.allSatisfy { !$0.status.read })
			coordinator.setTimelineFilter(.all)
			try await waitUntil { !coordinator.isChangingTimelineFilter }
			#expect(coordinator.articles.count == 3)
			#expect(AppDefaults.foldersShowingReadArticles[account.accountID]?.contains(folder.nameForDisplay) == true)
			coordinator.selectFeed(feed)
			try await waitUntil { coordinator.timelineFilter == .unread && coordinator.articles.count == 2 }
			#expect(coordinator.articles.allSatisfy { !$0.status.read })
			#expect(Set(coordinator.articles.map(\.uniqueID)) == unreadIDs)
		}
	}

	@Test func searchHereStaysInStarredAndLateDismissalRespectsTheNewSource() async throws {
		// Same article IDs in both accounts make an unscoped “Here” search observable.
		let other = AccountManager.shared.createAccount(type: .onMyMac)
		defer { AccountManager.shared.deleteAccount(other) }
		let duplicate = try await seedFeed("selected", account: other)

		try await withTimeline(expanding: other) { coordinator, _, account, _, feed in
			coordinator.setTimelineFilter(.starred)
			try await waitUntil { !coordinator.isChangingTimelineFilter }
			coordinator.beginSearching()
			// Both unread articles match, but only one was in the Starred timeline.
			coordinator.searchArticles("unread", .timeline)
			try await waitUntil { !coordinator.articles.isEmpty }
			#expect(coordinator.articles.map(\.uniqueID) == ["unread-star"])
			#expect(coordinator.articles.first?.accountID == account.accountID)
			coordinator.endSearching()
			try await waitUntil { coordinator.articles.count == 2 }
			#expect(coordinator.timelineFeed?.sidebarItemID == feed.sidebarItemID)
			#expect(coordinator.timelineFilter == .starred)
			#expect(Set(coordinator.articles.map(\.uniqueID)) == ["read-star", "unread-star"])

			coordinator.beginSearching()
			coordinator.searchArticles("unread", .timeline)
			coordinator.selectFeed(duplicate)
			try await waitUntil { coordinator.articles.count == 3 }
			coordinator.endSearching()
			#expect(!coordinator.isSearching)
			#expect(coordinator.timelineFeed?.sidebarItemID == duplicate.sidebarItemID)
			#expect(coordinator.timelineFilter == .all)
			#expect(coordinator.articles.count == 3)
			#expect(coordinator.articles.allSatisfy { $0.accountID == other.accountID })
			for source in [feed, duplicate] {
				let unread = await source.fetchUnreadArticlesAsync()
				#expect(Set(unread.map(\.uniqueID)) == ["unread-star", "unread"])
			}
		}
	}

	private func withTimeline(expanding otherAccount: Account? = nil,
							  _ exercise: @MainActor (SceneCoordinator, MainTimelineViewController, Account, Folder, Feed) async throws -> Void) async throws {
		// The sidebar and MarkStatusCommand resolve accounts through the shared manager.
		let keys = [AppDefaults.Key.selectedSidebarItem, AppDefaults.Key.selectedArticle,
					AppDefaults.Key.articleWindowScrollY, AppDefaults.Key.isShowingExtractedArticle,
					AppDefaults.Key.expandedContainers, AppDefaults.Key.hideReadFeeds,
					AppDefaults.Key.feedsHidingReadArticles, AppDefaults.Key.foldersShowingReadArticles]
		let defaults = UserDefaults.standard
		let domain = defaults.persistentDomain(forName: try #require(Bundle.main.bundleIdentifier))
		let saved = keys.map { ($0, domain?[$0]) }
		let account = AccountManager.shared.createAccount(type: .onMyMac)
		defer {
			AccountManager.shared.deleteAccount(account)
			for (key, value) in saved {
				defaults.set(value, forKey: key)
			}
		}
		let folder = try #require(account.ensureFolder(with: "Filters"))
		let feed = try await seedFeed("selected", account: account, folder: folder)
		let storyboard = UIStoryboard(name: "Main", bundle: .main)
		let root = try #require(storyboard.instantiateInitialViewController() as? RootSplitViewController)
		let coordinator = SceneCoordinator(rootSplitViewController: root)
		root.coordinator = coordinator
		root.delegate = coordinator
		defer { root.tearDownTestScene() }

		let timeline = try #require(root.viewController(for: .supplementary) as? MainTimelineViewController)
		timeline.loadViewIfNeeded()
		root.viewController(for: .secondary)?.loadViewIfNeeded()
		AppDefaults.hideReadFeeds = false
		if let otherAccount {
			AppDefaults.expandedContainers.insert(.account(otherAccount.accountID))
		}
		AppDefaults.selectedSidebarItem = feed.sidebarItemID
		AppDefaults.selectedArticle = nil
		coordinator.restoreWindowState(restoreSelection: true)
		try await waitUntil { coordinator.articles.count == 3 }
		#expect(coordinator.timelineFilter == .all)
		try await exercise(coordinator, timeline, account, folder, feed)
	}

	private func waitUntil(_ condition: () -> Bool) async throws {
		for _ in 0..<300 {
			if condition() { return }
			try await Task.sleep(for: .milliseconds(10))
		}
		try #require(condition())
	}

	private func fetch(_ fetchers: [ArticleFetcher], starredOnly: Bool = false) async -> Set<Article> {
		await withCheckedContinuation { continuation in
			let operation = FetchRequestOperation(id: 1, hidingReadArticlesState: HidingReadArticlesState(),
												  fetchers: fetchers, findsThumbnailURLs: false, starredOnly: starredOnly) { articles, _ in
				continuation.resume(returning: articles)
			}
			operation.run { _ in }
		}
	}

	private func temporaryAccount() throws -> Account {
		let id = UUID().uuidString
		let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		return Account(dataFolder: directory.path, type: .onMyMac, accountID: id)
	}

	private func removeTemporaryAccount(_ account: Account) {
		account.isDeleted = true
		account.deleteSettings()
		try? FileManager.default.removeItem(atPath: account.dataFolder)
	}

	private func seedFeed(_ name: String, account: Account, folder: Folder? = nil) async throws -> Feed {
		let url = "https://\(name).example.invalid/feed.xml"
		let feed = account.createFeed(with: name, url: url, feedID: url, homePageURL: nil)
		if let folder {
			folder.addFeedToTreeAtTopLevel(feed)
		} else {
			account.addFeedToTreeAtTopLevel(feed)
		}
		let items = ["read-star", "unread-star", "unread"].map { id in
			ParsedItem(syncServiceID: nil, uniqueID: id, feedURL: url, url: nil, externalURL: nil, title: id,
					   language: nil, contentHTML: nil, contentText: id, markdown: nil, summary: nil,
					   imageURL: nil, thumbnailURL: nil, bannerImageURL: nil, datePublished: Date(),
					   dateModified: nil, authors: nil, tags: nil, attachments: nil)
		}
		_ = await account.updateAsync(feedID: url, parsedItems: Set(items))
		let read = Article.calculatedArticleID(feedID: url, uniqueID: "read-star")
		let unread = Article.calculatedArticleID(feedID: url, uniqueID: "unread-star")
		try await account.markArticles(articleIDs: [read], statusKey: .read, flag: true)
		try await account.markArticles(articleIDs: [read, unread], statusKey: .starred, flag: true)
		return feed
	}
}
