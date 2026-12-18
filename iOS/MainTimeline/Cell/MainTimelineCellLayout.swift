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

private extension IconSize {
	var timelineDimension: CGFloat {
		switch self {
		case .small: 14
		case .medium: 16
		case .large: 20
		}
	}
}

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
		r.size = CGSize(width: iconSize.timelineDimension, height: iconSize.timelineDimension)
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

/// Only the publication line reserves space for these icons. The body starts at the row inset.
@MainActor private struct InlineFeedIcons {
	let dimension: CGFloat
	let showsStar: Bool
	private let spacing: CGFloat = 4

	init?(_ cellData: MainTimelineCellData) {
		guard cellData.showIcon, AppDefaults.timelineCompactFavicons, !AppDefaults.timelineShowsUnreadDots else {
			return nil
		}
		dimension = min(cellData.iconSize.timelineDimension - 2, floor(MainTimelineDefaultCellLayout.feedNameFont.lineHeight))
		showsStar = cellData.starred
	}

	var leadingInset: CGFloat { (dimension + spacing) * (showsStar ? 2 : 1) }

	func frames(x: CGFloat, line: CGRect) -> (icon: CGRect, star: CGRect) {
		let size = min(dimension, line.height)
		let icon = CGRect(x: x, y: line.midY - size / 2, width: size, height: size)
		return (icon, showsStar ? icon.offsetBy(dx: dimension + spacing, dy: 0) : .zero)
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

		let inlineIcons = InlineFeedIcons(cellData)
		var iconImageRect = CGRect.zero
		if inlineIcons == nil {
			if cellData.showIcon {
				iconImageRect = Self.rectForIconView(currentPoint, iconSize: cellData.iconSize)
				currentPoint.x = iconImageRect.maxX + Self.iconMarginRight
			} else {
				currentPoint.x += Self.starDimension + 4
			}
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
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, rightEdge - currentPoint.x, leadingInset: inlineIcons?.leadingInset ?? 0)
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
				let dateHeight = Self.rectForDate(cellData, currentPoint, textAreaWidth).height
				y = inlineIcons == nil ? iconImageRect.maxY - dateHeight : Self.cellPadding.top
			}
			currentPoint.y = y
			let metadataWidth = inlineIcons == nil ? textAreaWidth : rightEdge - currentPoint.x
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, metadataWidth, leadingInset: inlineIcons?.leadingInset ?? 0)
		}

		self.feedNameRect = feedNameRect
		self.dateRect = dateRect
		self.unreadIndicatorRect = unreadIndicatorRect
		if let inlineIcons {
			let line = cellData.showFeedName != .none && feedNameRect.height > 0 ? feedNameRect : dateRect
			(iconImageRect, starRect) = inlineIcons.frames(x: currentPoint.x, line: line)
		} else if cellData.showIcon && !AppDefaults.timelineShowsUnreadDots {
			starRect.origin = CGPoint(x: iconImageRect.midX - starRect.width / 2, y: iconImageRect.maxY + 3)
		}
		self.iconImageRect = iconImageRect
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
	static func rectsForFeedNameAndDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat, leadingInset: CGFloat) -> (feedNameRect: CGRect, dateRect: CGRect) {
		let dateRect = Self.rectForDate(cellData, point, textAreaWidth)
		let feedPoint = CGPoint(x: point.x + leadingInset, y: point.y)
		let feedNameWidth = max(0, dateRect.minX - Self.feedRightMargin - feedPoint.x)
		let feedNameRect = Self.rectForFeedName(cellData, feedPoint, feedNameWidth)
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
		var starRect = Self.rectForStar(currentPoint)
		var iconImageRect = CGRect.zero
		let inlineIcons = InlineFeedIcons(cellData)
		if inlineIcons == nil {
			currentPoint.x += MainTimelineDefaultCellLayout.unreadCircleDimension + MainTimelineDefaultCellLayout.unreadCircleMarginRight
			if cellData.showIcon {
				iconImageRect = Self.rectForIconView(currentPoint, iconSize: cellData.iconSize)
				currentPoint.y = iconImageRect.maxY
			}
		}

		let textAreaWidth = width - (currentPoint.x + MainTimelineDefaultCellLayout.cellPadding.right + insets.right)
		self.separatorRect = CGRect(x: currentPoint.x, y: 0, width: textAreaWidth, height: 0)

		var feedNameRect = CGRect.zero
		var dateRect = CGRect.zero
		if cellData.feedNameAndDateAboveTitle {
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, textAreaWidth, leadingInset: inlineIcons?.leadingInset ?? 0)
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
			(feedNameRect, dateRect) = Self.rectsForFeedNameAndDate(cellData, currentPoint, textAreaWidth, leadingInset: inlineIcons?.leadingInset ?? 0)
		}

		if let inlineIcons {
			(iconImageRect, starRect) = inlineIcons.frames(x: currentPoint.x, line: feedNameRect.height > 0 ? feedNameRect : dateRect)
		}
		self.iconImageRect = iconImageRect
		self.starRect = starRect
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
	static func rectsForFeedNameAndDate(_ cellData: MainTimelineCellData, _ point: CGPoint, _ textAreaWidth: CGFloat, leadingInset: CGFloat) -> (feedNameRect: CGRect, dateRect: CGRect) {
		let inlinePoint = CGPoint(x: point.x + leadingInset, y: point.y)
		var datePoint = point
		var feedNameRect = CGRect.zero
		if cellData.showFeedName != .none {
			feedNameRect = Self.rectForFeedName(cellData, inlinePoint, max(0, textAreaWidth - leadingInset))
			datePoint.y = feedNameRect.maxY
		}
		if feedNameRect.height == 0 {
			datePoint = inlinePoint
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
