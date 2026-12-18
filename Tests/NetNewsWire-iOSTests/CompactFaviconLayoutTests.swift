import Articles
import Testing
import UIKit
@testable import NetNewsWire

@MainActor struct CompactFaviconLayoutTests {

	@Test(arguments: [true, false])
	func compactFaviconsFollowMetadataAndYieldToUnreadDots(metadataAboveTitle: Bool) {
		let defaults = UserDefaults.standard
		let compactKey = AppDefaults.Key.timelineCompactFavicons
		let dotsKey = "timelineShowsUnreadDots"
		let savedCompact = defaults.object(forKey: compactKey)
		let savedDots = defaults.object(forKey: dotsKey)
		let previewKey = "timelinePreviewLines"
		let savedPreview = defaults.object(forKey: previewKey)
		defaults.set(1, forKey: previewKey)
		defer {
			defaults.set(savedCompact, forKey: compactKey)
			defaults.set(savedDots, forKey: dotsKey)
			defaults.set(savedPreview, forKey: previewKey)
		}

		for starred in [false, true] {
			let data = cellData(starred: starred, metadataAboveTitle: metadataAboveTitle)
			for accessibility in [false, true] {
				func layout(compact: Bool, dots: Bool) -> any MainTimelineCellLayout {
					defaults.set(compact, forKey: compactKey)
					defaults.set(dots, forKey: dotsKey)
					if accessibility {
						return MainTimelineAccessibilityCellLayout(width: 240, insets: .zero, cellData: data)
					}
					return MainTimelineDefaultCellLayout(width: 240, insets: .zero, cellData: data)
				}

				let baseline = layout(compact: false, dots: false)
				let compact = layout(compact: true, dots: false)
				#expect(compact.iconImageRect.width == 12)
				#expect(compact.iconImageRect.midY == compact.feedNameRect.midY)
				#expect(compact.iconImageRect.maxX < compact.feedNameRect.minX)
				#expect(compact.titleRect.minX == compact.iconImageRect.minX)
				#expect(compact.summaryRect.minX == compact.titleRect.minX)
				#expect(compact.separatorRect.minX == compact.titleRect.minX)
				#expect(compact.titleRect.width > baseline.titleRect.width)
				if starred {
					#expect(compact.starRect.minX > compact.iconImageRect.maxX)
					#expect(compact.starRect.maxX < compact.feedNameRect.minX)
					#expect(compact.starRect.midY == compact.feedNameRect.midY)
				} else {
					#expect(compact.starRect == .zero)
				}

				let dots = layout(compact: false, dots: true)
				let fallback = layout(compact: true, dots: true)
				#expect(fallback.iconImageRect == dots.iconImageRect)
				#expect(fallback.unreadIndicatorRect == dots.unreadIndicatorRect)
				#expect(fallback.starRect == dots.starRect)
				#expect(fallback.titleRect == dots.titleRect)
				#expect(fallback.height == dots.height)
			}
		}
	}

	private func cellData(starred: Bool, metadataAboveTitle: Bool) -> MainTimelineCellData {
		let id = "article"
		let status = ArticleStatus(articleID: id, read: false, starred: starred, dateArrived: Date())
		let article = Article(accountID: "account", articleID: id, feedID: "feed", uniqueID: id,
							  title: "A headline long enough to wrap beside a small thumbnail",
							  contentHTML: nil, contentText: "A short preview.", markdown: nil, url: nil,
							  externalURL: nil, summary: nil, imageURL: nil, thumbnailURL: nil,
							  datePublished: Date(), dateModified: nil, authors: nil, attachments: nil, status: status)
		return MainTimelineCellData(article: article, showFeedName: .feed, feedName: "Publication", byline: nil,
									iconImage: nil, showIcon: true, numberOfLines: 5, iconSize: .small,
									thumbnail: nil, showThumbnail: true, thumbnailsDisplay: .small,
									fadesReadArticles: false, feedNameAndDateAboveTitle: metadataAboveTitle,
									showsFullTitles: false)
	}
}
