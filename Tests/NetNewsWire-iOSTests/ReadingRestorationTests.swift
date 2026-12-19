import Articles
import Testing
import UIKit
import WebKit
@testable import NetNewsWire

@MainActor @Suite(.serialized) struct ReadingRestorationTests {

	@Test func movingTimelinePreservesColumnsAndReadingSession() throws {
		let saved = AppDefaults.timelineOnRight
		defer { AppDefaults.timelineOnRight = saved }

		AppDefaults.timelineOnRight = true
		let root = try makeRoot()
		defer { root.coordinator = nil }
		let timeline = try #require(root.viewController(for: .supplementary) as? MainTimelineViewController)
		let reader = try #require(root.viewController(for: .secondary) as? ArticleViewController)
		let isRTL = root.traitCollection.layoutDirection == .rightToLeft
		#expect(root.primaryEdge == (isRTL ? .leading : .trailing))

		let width = root.preferredSupplementaryColumnWidth
		AppDefaults.timelineOnRight = false
		root.updateTimelinePosition()
		#expect(root.primaryEdge == (isRTL ? .trailing : .leading))
		#expect(root.viewController(for: .supplementary) === timeline)
		#expect(root.viewController(for: .secondary) === reader)
		#expect(root.preferredSupplementaryColumnWidth == width)
	}

	@Test func onlyNavigationActivitiesOverrideTheSavedSelection() {
		let restore = NSUserActivity(activityType: ActivityType.restoration.rawValue)
		let add = NSUserActivity(activityType: ActivityType.addFeedIntent.rawValue)
		let other = NSUserActivity(activityType: "unrelated")
		#expect(SceneDelegate.navigationActivity(in: [restore, add, other]) == nil)
		for type in [ActivityType.selectFeed, .readArticle, .nextUnread] {
			let link = NSUserActivity(activityType: type.rawValue)
			#expect(SceneDelegate.navigationActivity(in: [restore, add, link]) === link)
		}
	}

	@Test func restoresAllUnreadInACollapsedSectionAndIgnoresRestorationActivity() async throws {
		let defaults = UserDefaults.standard
		let keys = [AppDefaults.Key.selectedSidebarItem, AppDefaults.Key.expandedContainers, AppDefaults.Key.selectedArticle]
		let saved = keys.map { ($0, defaults.object(forKey: $0)) }
		defer {
			for (key, value) in saved {
				defaults.set(value, forKey: key)
			}
		}
		let root = try makeRoot()
		let coordinator = try #require(root.coordinator)
		defer {
			coordinator.suspend()
			root.coordinator = nil
		}
		let unread = SmartFeedsController.shared.unreadFeed
		defaults.set([], forKey: AppDefaults.Key.expandedContainers)
		AppDefaults.selectedSidebarItem = unread.sidebarItemID
		AppDefaults.selectedArticle = nil
		coordinator.restoreWindowState(restoreSelection: true)
		for _ in 0..<100 where coordinator.currentFeedIndexPath == nil {
			try await Task.sleep(for: .milliseconds(10))
		}
		let indexPath = try #require(coordinator.currentFeedIndexPath)
		#expect(coordinator.nodeFor(indexPath)?.representedObject === unread)
		#expect(coordinator.timelineFeed as AnyObject? === unread)
		coordinator.handle(NSUserActivity(activityType: ActivityType.restoration.rawValue))
		#expect(coordinator.timelineFeed as AnyObject? === unread)
		#expect(coordinator.currentFeedIndexPath == indexPath)
	}

	@Test func adjacentPageCannotOverwriteTheSelectedArticlesPosition() throws {
		let saved = StateRestorationInfo()
		let root = try makeRoot()
		defer {
			root.coordinator = nil
			AppDefaults.selectedArticle = saved.selectedArticle
			AppDefaults.articleWindowScrollY = saved.articleWindowScrollY
			AppDefaults.isShowingExtractedArticle = saved.isShowingExtractedArticle
		}
		let selected = makeArticle(accountID: "selected")
		root.coordinator.currentArticle = selected
		let page = WebViewController()
		page.coordinator = root.coordinator
		page.setArticle(selected, updateView: false)
		page.isShowingExtractedArticle = true
		page.windowScrollY = 421

		let adjacent = WebViewController()
		adjacent.coordinator = root.coordinator
		adjacent.setArticle(makeArticle(accountID: "other"), updateView: false)
		adjacent.windowScrollY = 0
		#expect(AppDefaults.articleWindowScrollY == 421)
		#expect(AppDefaults.isShowingExtractedArticle)
		root.coordinator.currentArticle = adjacent.article
		adjacent.saveReadingPosition()
		#expect(AppDefaults.articleWindowScrollY == 0)
		#expect(!AppDefaults.isShowingExtractedArticle)
	}

	@Test func restoresReadingPositionAfterTheSnapshotClampsTheScrollOffset() {
		let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 428, height: 951))
		scrollView.contentInset = UIEdgeInsets(top: 82, left: 0, bottom: 82, right: 0)
		scrollView.contentSize = CGSize(width: 428, height: 962)
		scrollView.contentOffset.y = 93
		let position = WebViewController.ReadingPosition(scrollView)
		#expect(position.documentOffset == 175)
		scrollView.contentOffset.y = 11
		position.restore(in: scrollView)
		#expect(scrollView.contentOffset.y == 93)

		scrollView.bounds.size.width = 320
		scrollView.contentOffset.y = 11
		position.restore(in: scrollView)
		#expect(scrollView.contentOffset.y == 11)
	}

	@Test func fractionalWebKitOffsetsAreRoundedAndInvalidOffsetsAreIgnored() {
		#expect(WebViewController.scrollOffset(from: NSNumber(value: 419.75)) == 420)
		#expect(WebViewController.scrollOffset(from: -2.5) == 0)
		#expect(WebViewController.scrollOffset(from: 33_554_432) == nil)
		#expect(WebViewController.scrollOffset(from: Double.nan) == nil)
		#expect(WebViewController.scrollOffset(from: nil) == nil)
	}

	@Test func delayedContentRestoresTheOffsetUnlessTheReaderAlreadyScrolled() async throws {
		for userScrolled in [false, true] {
			// Simulate an image expanding the document after the initial scroll attempt.
			let body = """
				<script>
					document.addEventListener("DOMContentLoaded", function() {
						document.body.style.height = "2000px";
						if (\(userScrolled)) window.scrollTo(0, 120);
					});
				</script>
				"""
			let rendering = ArticleRenderer.Rendering(style: "", html: body, title: "Test", baseURL: "about:blank")
			let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 428, height: 951))
			webView.loadHTMLString(ArticleRenderer.pageHTML(rendering, windowScrollY: 420), baseURL: nil)
			for _ in 0..<200 where webView.isLoading {
				try await Task.sleep(for: .milliseconds(20))
			}
			let y = try await webView.evaluateJavaScript("window.scrollY") as? Int
			#expect(y == (userScrolled ? 120 : 420))
		}
	}

	@Test func themeBackgroundExtendsUnderReaderControls() async throws {
		let root = try makeRoot()
		defer { root.coordinator = nil }
		let handler = ArticleIconSchemeHandler(coordinator: root.coordinator)
		let webView = ArticleWebView(articleIconSchemeHandler: handler)
		webView.frame = CGRect(x: 0, y: 0, width: 428, height: 951)
		webView.loadHTMLString("<html style='background: #f7f6f4'><body>No selection</body></html>", baseURL: nil)
		let srgb = try #require(CGColorSpace(name: CGColorSpace.sRGB))
		func rgba(_ color: UIColor?) -> [Int]? {
			color?.cgColor.converted(to: srgb, intent: .defaultIntent, options: nil)?.components?.map {
				Int(($0 * 255).rounded())
			}
		}
		// WebKit can publish the page background after navigation finishes.
		let expected = [247, 246, 244, 255]
		for _ in 0..<200 {
			if rgba(webView.scrollView.backgroundColor) == expected { break }
			try await Task.sleep(for: .milliseconds(20))
		}
		#expect(rgba(webView.underPageBackgroundColor) == expected)
		#expect(rgba(webView.scrollView.backgroundColor) == expected)
	}

	private func makeRoot() throws -> RootSplitViewController {
		let storyboard = UIStoryboard(name: "Main", bundle: .main)
		let root = try #require(storyboard.instantiateInitialViewController() as? RootSplitViewController)
		root.coordinator = SceneCoordinator(rootSplitViewController: root)
		root.delegate = root.coordinator
		return root
	}

	private func makeArticle(accountID: String) -> Article {
		let status = ArticleStatus(articleID: "id", read: true, starred: false, dateArrived: Date())
		return Article(accountID: accountID, articleID: "id", feedID: "feed", uniqueID: "id", title: "Title",
					   contentHTML: nil, contentText: "Text", markdown: nil, url: nil, externalURL: nil, summary: nil,
					   imageURL: nil, thumbnailURL: nil, datePublished: nil, dateModified: nil, authors: nil,
					   attachments: nil, status: status)
	}
}
