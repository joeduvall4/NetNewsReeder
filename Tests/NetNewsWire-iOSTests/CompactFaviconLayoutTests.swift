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

	@Test func foldedTimelineMeasuresTextBesideTheVerticalToolbar() throws {
		let frame = CGRect(x: 0, y: 0, width: 466, height: 678)
		let layout = MainTimelineViewController.timelineLayout(.init(appearance: .plain))
		let collection = CoverCollectionView(frame: frame, collectionViewLayout: layout)
		collection.register(MainTimelineCell.self, forCellWithReuseIdentifier: MainTimelineCell.reuseIdentifier)
		let data = cellData(starred: false, metadataAboveTitle: true)
		let source = UICollectionViewDiffableDataSource<Int, Int>(collectionView: collection) { view, path, _ in
			let cell = view.dequeueReusableCell(withReuseIdentifier: MainTimelineCell.reuseIdentifier, for: path) as! MainTimelineCell
			cell.cellData = data
			return cell
		}
		var snapshot = NSDiffableDataSourceSnapshot<Int, Int>()
		snapshot.appendSections([0])
		snapshot.appendItems([0, 1])
		source.applySnapshotUsingReloadData(snapshot)
		collection.layoutIfNeeded()
		let attributes = try #require(collection.layoutAttributesForItem(at: IndexPath(item: 0, section: 0)))
		let available = frame.width - collection.safeAreaInsets.right
		#expect(attributes.frame.width == available)
		let row = MainTimelineDefaultCellLayout(width: available, insets: .zero, cellData: data)
		#expect(attributes.frame.height >= row.summaryRect.maxY)
	}

	private final class CoverCollectionView: UICollectionView {
		override var safeAreaInsets: UIEdgeInsets {
			UIEdgeInsets(top: 82, left: 0, bottom: 34, right: 84)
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
