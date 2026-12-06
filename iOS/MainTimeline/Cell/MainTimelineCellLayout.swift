//
//  MainTimelineCellLayout.swift
//  NetNewsWire-iOS
//
//  Created by Maurice Parker on 4/29/19.
//  Copyright © 2019 Ranchero Software. All rights reserved.
//

import UIKit
import RSCore
import Images

@MainActor protocol MainTimelineCellLayout {
	var height: CGFloat { get }
	var unreadIndicatorRect: CGRect { get }
	var starRect: CGRect { get }
	var iconImageRect: CGRect { get }
	var titleRect: CGRect { get }
	var summaryRect: CGRect { get }
	var feedNameRect: CGRect { get }
	var dateRect: CGRect { get }
	var thumbnailRect: CGRect { get }
	var separatorRect: CGRect { get }
}

extension MainTimelineCellLayout {

	static func rectForUnreadIndicator(_ point: CGPoint) -> CGRect {
		var r = CGRect.zero
		r.size = CGSize(width: MainTimelineDefaultCellLayout.unreadCircleDimension, height: MainTimelineDefaultCellLayout.unreadCircleDimension)
		r.origin.x = point.x
		r.origin.y = point.y + 5
		return r
	}

	static func rectForStar(_ point: CGPoint) -> CGRect {
		var r = CGRect.zero
		r.size.width = MainTimelineDefaultCellLayout.starDimension
		r.size.height = MainTimelineDefaultCellLayout.starDimension
		r.origin.x = floor(point.x - ((MainTimelineDefaultCellLayout.starDimension - MainTimelineDefaultCellLayout.unreadCircleDimension) / 2.0))
		r.origin.y = point.y + 3
		return r
	}

	static func rectForIconView(_ point: CGPoint, iconSize: IconSize) -> CGRect {
		var r = CGRect.zero
		let dimension: CGFloat = iconSize == .small ? 14 : (iconSize == .medium ? 16 : 20)
        r.size = CGSize(width: dimension, height: dimension)
		r.origin.x = point.x
		r.origin.y = point.y + 1
		return r
	}

	static func rectForTitle(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> (CGRect, Int) {
		var r = CGRect.zero
		if cellData.title.isEmpty {
			return (r, 0)
		}
		r.origin = point
		let sizeInfo = MultilineUILabelSizer.size(for: cellData.title, font: MainTimelineDefaultCellLayout.titleFont, numberOfLines: MainTimelineCellData.fullTitleMaximumNumberOfLines, width: Int(max(1, textAreaWidth)))
		r.size.width = textAreaWidth
		r.size.height = sizeInfo.size.height
		if sizeInfo.numberOfLinesUsed < 1 {
			r.size.height = 0
		}
		return (r, sizeInfo.numberOfLinesUsed)
	}

	static func rectForSummary(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat, _ linesUsed: Int) -> CGRect {
		// The preview has its own line budget, independent of title length.
        let linesLeft = cellData.title.isEmpty ? 3 : AppDefaults.timelinePreviewLines
        guard linesLeft > 0 else { return .zero }
		var r = CGRect.zero
		if cellData.summary.isEmpty {
			return r
		}
		r.origin = point
		let sizeInfo = MultilineUILabelSizer.size(for: cellData.summary, font: MainTimelineDefaultCellLayout.summaryFont, numberOfLines: linesLeft, width: Int(textAreaWidth))
		r.size.width = textAreaWidth
		r.size.height = sizeInfo.size.height
		if sizeInfo.numberOfLinesUsed < 1 {
			r.size.height = 0
		}
		return r
	}

	static func rectForFeedName(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> CGRect {
		var r = CGRect.zero
		r.origin = point
		let feedName = cellData.showFeedName == .feed ? cellData.feedName : cellData.byline
		let size = SingleLineUILabelSizer.size(for: feedName, font: MainTimelineDefaultCellLayout.feedNameFont)
		r.size = size
		if r.size.width > textAreaWidth {
			r.size.width = textAreaWidth
		}
		return r
	}
}

// MARK: - Default

struct MainTimelineDefaultCellLayout: MainTimelineCellLayout {

	static let cellPadding = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 10)

	static let unreadCircleMarginLeft = CGFloat(0)
	static let unreadCircleDimension = CGFloat(12)
	static let unreadCircleMarginRight = CGFloat(8)

	static let starDimension = CGFloat(16)

	static let iconMarginRight = CGFloat(8)
	static let iconCornerRadius = CGFloat(4)

	// Keep the fork's compact sizing confined to iOS.
    static var textPointSize: CGFloat { 9 + CGFloat(AppDefaults.timelineTextSize.rawValue) * 2 }
    static var titleFont: UIFont { UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: textPointSize, weight: .medium)) }
	static var titleBottomMargin: CGFloat { CGFloat(AppDefaults.timelineTextSpacing) }

	static var feedNameFont: UIFont { UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: max(10, textPointSize - 2))) }
	static let feedRightMargin = CGFloat(8)

	static var dateFont: UIFont { feedNameFont }
	static let dateMarginBottom = CGFloat(1)

	static var feedNameAndDateBottomMargin: CGFloat { titleBottomMargin }

	static var summaryFont: UIFont { UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: textPointSize)) }

	// A three-line title and one-line preview form the reference square.
    // Measuring with the same sizer keeps the width consistent with text scaling.
    static var thumbnailDimension: CGFloat {
        let titleHeight = MultilineUILabelSizer.size(for: "Ag\nAg\nAg", font: titleFont, numberOfLines: 3, width: 1000).size.height
        let summaryHeight = MultilineUILabelSizer.size(for: "Ag", font: summaryFont, numberOfLines: 1, width: 1000).size.height
        return titleHeight + titleBottomMargin + summaryHeight
    }
	static let thumbnailMarginLeft = CGFloat(8)
	static let thumbnailCornerRadius = CGFloat(4)
	static let largeThumbnailMarginTop = CGFloat(8)
	static let largeThumbnailHeight = CGFloat(180)

	let height: CGFloat
	let unreadIndicatorRect: CGRect
	let starRect: CGRect
	let iconImageRect: CGRect
	let titleRect: CGRect
	let summaryRect: CGRect
	let feedNameRect: CGRect
	let dateRect: CGRect
	let thumbnailRect: CGRect
	let separatorRect: CGRect

	init(width: CGFloat, insets: UIEdgeInsets, cellData: MainTimelineCellData) {

		var currentPoint = CGPoint.zero
		currentPoint.x = Self.cellPadding.left + insets.left + Self.unreadCircleMarginLeft
		currentPoint.y = Self.cellPadding.top

		var unreadIndicatorRect = Self.rectForUnreadIndicator(currentPoint)
		var starRect = Self.rectForStar(currentPoint)

		if AppDefaults.timelineShowsUnreadDots {
                currentPoint.x += Self.unreadCircleDimension + Self.unreadCircleMarginRight
            }

		if cellData.showIcon {
			self.iconImageRect = Self.rectForIconView(currentPoint, iconSize: cellData.iconSize)
			currentPoint.x = self.iconImageRect.maxX + Self.iconMarginRight
		} else {
			self.iconImageRect = CGRect.zero
            currentPoint.x += Self.starDimension + 4
		}

		let rightEdge = width - (Self.cellPadding.right + insets.right)
		let showsSmallThumbnail = cellData.showThumbnail && cellData.thumbnailsDisplay == .small
		let smallThumbnailSpace = showsSmallThumbnail ? Self.thumbnailDimension + Self.thumbnailMarginLeft : 0
		let textAreaWidth = max(1, rightEdge - currentPoint.x - smallThumbnailSpace)
		self.separatorRect = CGRect(x: currentPoint.x, y: 0, width: rightEdge - currentPoint.x, height: 0)

		var feedNameRect = CGRect.zero
		var dateRect = CGRect.zero
		if cellData.feedNameAndDateAboveTitle {
			// Spans the small thumbnail too, which lines up with the title.
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, rightEdge - currentPoint.x)
			currentPoint.y = [feedNameRect, dateRect].maxY() + Self.feedNameAndDateBottomMargin
			// Centered on the feed name and date line, which is the first line.
			unreadIndicatorRect.origin.y = floor(dateRect.midY - (unreadIndicatorRect.height / 2.0))
			starRect.origin.y = floor(dateRect.midY - (starRect.height / 2.0))
		}
		let titleOriginY = currentPoint.y

		let (titleRect, numberOfLinesForTitle) = Self.rectForTitle(cellData, currentPoint, textAreaWidth)
		self.titleRect = titleRect

		if self.titleRect != CGRect.zero {
			currentPoint.y = self.titleRect.maxY + Self.titleBottomMargin
		}
		self.summaryRect = Self.rectForSummary(cellData, currentPoint, textAreaWidth, numberOfLinesForTitle)

		if !cellData.feedNameAndDateAboveTitle {
			var y = [self.titleRect, self.summaryRect].maxY()
			if y == 0 {
				y = iconImageRect.origin.y + iconImageRect.height
				let tmp = Self.rectForDate(cellData, currentPoint, textAreaWidth)
				y -= tmp.height
			}
			currentPoint.y = y
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, textAreaWidth)
		}

		self.feedNameRect = feedNameRect
		self.dateRect = dateRect
		self.unreadIndicatorRect = unreadIndicatorRect
		if cellData.showIcon && !AppDefaults.timelineShowsUnreadDots {
            starRect.origin = CGPoint(x: iconImageRect.midX - starRect.width / 2, y: iconImageRect.maxY + 3)
        }
        self.starRect = starRect

		let textMaxY = [self.titleRect, self.summaryRect, self.feedNameRect, self.dateRect].maxY()

		if showsSmallThumbnail {
			// Fill the title and preview block, keeping the same width in every row.
            let bodyHeight = max(1, [self.titleRect, self.summaryRect].maxY() - titleOriginY)
            self.thumbnailRect = CGRect(x: rightEdge - Self.thumbnailDimension, y: titleOriginY, width: Self.thumbnailDimension, height: bodyHeight)
		} else if cellData.showThumbnail && cellData.thumbnailsDisplay == .large {
			// Below the text and icon, from the icon’s left edge (or the text’s) to the right padding.
			let originX = cellData.showIcon ? self.iconImageRect.minX : currentPoint.x
			let originY = ceil(max(textMaxY, self.iconImageRect.maxY) + Self.largeThumbnailMarginTop)
			self.thumbnailRect = CGRect(x: originX, y: originY, width: rightEdge - originX, height: Self.largeThumbnailHeight)
		} else {
			self.thumbnailRect = CGRect.zero
		}

		self.height = max(textMaxY, [self.iconImageRect, self.thumbnailRect, self.starRect].maxY()) + Self.cellPadding.bottom
	}

	/// One line: the feed name at the left and the date at the right.
	static func rectsForFeedNameAndDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> (feedNameRect: CGRect, dateRect: CGRect) {
		let dateRect = Self.rectForDate(cellData, point, textAreaWidth)
		let feedNameWidth = textAreaWidth - (Self.feedRightMargin + dateRect.size.width)
		let feedNameRect = Self.rectForFeedName(cellData, point, feedNameWidth)
		return (feedNameRect, dateRect)
	}

	static func rectForDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> CGRect {
		var r = CGRect.zero
		let size = SingleLineUILabelSizer.size(for: cellData.dateString, font: Self.dateFont)
		r.size = size
		r.origin.x = (point.x + textAreaWidth) - size.width
		r.origin.y = point.y
		return r
	}
}

// MARK: - Accessibility

struct MainTimelineAccessibilityCellLayout: MainTimelineCellLayout {

	let height: CGFloat
	let unreadIndicatorRect: CGRect
	let starRect: CGRect
	let iconImageRect: CGRect
	let titleRect: CGRect
	let summaryRect: CGRect
	let feedNameRect: CGRect
	let dateRect: CGRect
	let thumbnailRect: CGRect
	let separatorRect: CGRect

	init(width: CGFloat, insets: UIEdgeInsets, cellData: MainTimelineCellData) {

		var currentPoint = CGPoint.zero
		currentPoint.x = MainTimelineDefaultCellLayout.cellPadding.left + insets.left + MainTimelineDefaultCellLayout.unreadCircleMarginLeft
		currentPoint.y = MainTimelineDefaultCellLayout.cellPadding.top

		self.unreadIndicatorRect = Self.rectForUnreadIndicator(currentPoint)
		self.starRect = Self.rectForStar(currentPoint)

		currentPoint.x += MainTimelineDefaultCellLayout.unreadCircleDimension + MainTimelineDefaultCellLayout.unreadCircleMarginRight

		if cellData.showIcon {
			self.iconImageRect = Self.rectForIconView(currentPoint, iconSize: cellData.iconSize)
			currentPoint.y = self.iconImageRect.maxY
		} else {
			self.iconImageRect = CGRect.zero
		}

		let textAreaWidth = width - (currentPoint.x + MainTimelineDefaultCellLayout.cellPadding.right + insets.right)
		self.separatorRect = CGRect(x: currentPoint.x, y: 0, width: textAreaWidth, height: 0)

		var feedNameRect = CGRect.zero
		var dateRect = CGRect.zero
		if cellData.feedNameAndDateAboveTitle {
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, textAreaWidth)
			currentPoint.y = dateRect.maxY + MainTimelineDefaultCellLayout.feedNameAndDateBottomMargin
		}

		let (titleRect, numberOfLinesForTitle) = Self.rectForTitle(cellData, currentPoint, textAreaWidth)
		self.titleRect = titleRect

		if self.titleRect != CGRect.zero {
			currentPoint.y = self.titleRect.maxY + MainTimelineDefaultCellLayout.titleBottomMargin
		}
		self.summaryRect = Self.rectForSummary(cellData, currentPoint, textAreaWidth, numberOfLinesForTitle)

		if !cellData.feedNameAndDateAboveTitle {
			currentPoint.y = [self.titleRect, self.summaryRect].maxY()
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, textAreaWidth)
		}

		self.feedNameRect = feedNameRect
		self.dateRect = dateRect

		let textMaxY = [self.titleRect, self.summaryRect, self.feedNameRect, self.dateRect].maxY()

		// Below the text, at the text’s left edge. Large spans the text area.
		if cellData.showThumbnail && cellData.thumbnailsDisplay != .none {
			let originY = ceil(textMaxY + MainTimelineDefaultCellLayout.largeThumbnailMarginTop)
			if cellData.thumbnailsDisplay == .large {
				self.thumbnailRect = CGRect(x: currentPoint.x, y: originY, width: textAreaWidth, height: MainTimelineDefaultCellLayout.largeThumbnailHeight)
			} else {
				self.thumbnailRect = CGRect(x: currentPoint.x, y: originY, width: MainTimelineDefaultCellLayout.thumbnailDimension, height: MainTimelineDefaultCellLayout.thumbnailDimension)
			}
		} else {
			self.thumbnailRect = CGRect.zero
		}

		self.height = max(textMaxY, self.thumbnailRect.maxY) + MainTimelineDefaultCellLayout.cellPadding.bottom
	}

	/// Two lines: the feed name, when shown, and then the date.
	static func rectsForFeedNameAndDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> (feedNameRect: CGRect, dateRect: CGRect) {
		var datePoint = point
		var feedNameRect = CGRect.zero
		if cellData.showFeedName != .none {
			feedNameRect = Self.rectForFeedName(cellData, point, textAreaWidth)
			datePoint.y = feedNameRect.maxY
		}
		let dateRect = Self.rectForDate(cellData, datePoint, textAreaWidth)
		return (feedNameRect, dateRect)
	}

	static func rectForDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat) -> CGRect {
		var r = CGRect.zero
		let size = SingleLineUILabelSizer.size(for: cellData.dateString, font: MainTimelineDefaultCellLayout.dateFont)
		r.size = size
		r.origin = point
		return r
	}
}
