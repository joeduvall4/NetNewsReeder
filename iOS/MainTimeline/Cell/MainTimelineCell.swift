//
//  MainTimelineCell.swift
//  NetNewsWire-iOS
//
//  Created by Brent Simmons on 6/22/26.
//

import UIKit
import RSCore
import Images

///  Manual-layout timeline cell modeled on the Mac timeline
///  and the pre-7.0 iOS table view cell.
final class MainTimelineCell: UICollectionViewListCell {

	static let reuseIdentifier = "MainTimelineCell"

	var isPreview = false

	private let titleView = MainTimelineCell.multiLineLabel()
	private let summaryView = MainTimelineCell.multiLineLabel()
	private let dateView = MainTimelineCell.singleLineLabel()
	private let feedNameView = MainTimelineCell.singleLineLabel()
	private lazy var iconView = IconView()
	private lazy var indicatorView = IconView()
	private let thumbnailView = UIImageView()
	/// Lines up the system separator with the text.
	private lazy var separatorLeadingConstraint = separatorLayoutGuide.leadingAnchor.constraint(equalTo: contentView.leadingAnchor)

	var cellData: MainTimelineCellData! {
		didSet {
			updateSubviews()
		}
	}

	/// The image shown now, which can be newer than `cellData.thumbnail`. Setting this leaves the rest of the cell as it is.
	var thumbnail: UIImage? {
		get {
			thumbnailView.image
		}
		set {
			setThumbnailImage(newValue)
		}
	}

	override init(frame: CGRect) {
		super.init(frame: frame)
		commonInit()
	}

	required init?(coder: NSCoder) {
		super.init(coder: coder)
		commonInit()
	}

	override func prepareForReuse() {
		super.prepareForReuse()
		indicatorView.isHidden = true
		setThumbnailImage(nil)
	}

	override func preferredLayoutAttributesFitting(_ layoutAttributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
		guard layoutAttributes.frame.width > 0 else {
			return layoutAttributes
		}
		let layout = updatedLayout(width: layoutAttributes.frame.width)
		layoutAttributes.frame.size.height = layout.height
		return layoutAttributes
	}

	override func layoutSubviews() {
		super.layoutSubviews()

		let layout = updatedLayout(width: contentView.bounds.width)

		setFrame(for: titleView, rect: layout.titleRect)
		setFrame(for: summaryView, rect: layout.summaryRect)
		feedNameView.setFrameIfNotEqual(layout.feedNameRect)
		dateView.setFrameIfNotEqual(layout.dateRect)
		iconView.setFrameIfNotEqual(layout.iconImageRect)
		// Small previews fill the text block; large previews retain their original aspect ratio.
        let isSmallThumbnail = cellData.thumbnailsDisplay == .small
        thumbnailView.contentMode = isSmallThumbnail ? .scaleAspectFill : .scaleAspectFit
        thumbnailView.setFrameIfNotEqual(isSmallThumbnail ? layout.thumbnailRect : layout.thumbnailRect.aspectFitRect(for: thumbnailView.image?.size ?? .zero))
		indicatorView.setFrameIfNotEqual(cellData.starred ? layout.starRect : layout.unreadIndicatorRect)
		if separatorLeadingConstraint.constant != layout.separatorRect.minX {
			separatorLeadingConstraint.constant = layout.separatorRect.minX
		}
	}

	override func updateConfiguration(using state: UICellConfigurationState) {
		super.updateConfiguration(using: state)

		var backgroundConfig = UIBackgroundConfiguration.listCell().updated(for: state)
		// The Settings timeline preview fills its card, like the other Settings rows.
		let usesExpandedStyle = !isPreview && isInExpandedSplitView
		if !usesExpandedStyle {
			// Full-bleed rectangle selection when the timeline has the screen to itself.
			// When the split view is expanded — iPad, or a large iPhone in landscape —
			// it gets the rounded, inset selection below.
			backgroundConfig.cornerRadius = 0
			backgroundConfig.backgroundInsets = .zero
			backgroundConfig.edgesAddingLayoutMarginsToBackgroundInsets = []
        } else {
            // Keep the compact row's icon and text inside a gently rounded highlight.
            backgroundConfig.cornerRadius = 8
            backgroundConfig.edgesAddingLayoutMarginsToBackgroundInsets = []
            backgroundConfig.backgroundInsets = NSDirectionalEdgeInsets(top: 2, leading: 3, bottom: 2, trailing: 3)
        }

		let showsAccentSelection = isActiveSelection(state)

		if state.isSwiped {
			backgroundConfig.backgroundColor = .secondarySystemFill
		} else if state.isSelected {
			// When collapsed, keep the standard system selection color from updated(for: state).
			if isInExpandedSplitView {
				backgroundConfig.backgroundColor = showsAccentSelection ? Assets.Colors.primaryAccent : .tertiarySystemFill
			}
		} else {
			backgroundConfig.backgroundColor = .clear
		}

		if isPreview {
			backgroundConfig.backgroundColor = traitCollection.userInterfaceStyle == .dark ? .secondarySystemBackground : .white
		}
		backgroundConfiguration = backgroundConfig

		// Text goes white only on the accent background. On gray, labels keep their normal colors.
		updateColors(active: showsAccentSelection)
		updateIndicatorView(active: showsAccentSelection)
		contentView.alpha = 1
	}
}

// MARK: - Private

private extension MainTimelineCell {

	static func singleLineLabel() -> UILabel {
		let label = NonIntrinsicLabel()
		label.lineBreakMode = .byTruncatingTail
		label.allowsDefaultTighteningForTruncation = false
		label.adjustsFontForContentSizeCategory = true
		return label
	}

	static func multiLineLabel() -> UILabel {
		let label = NonIntrinsicLabel()
		label.numberOfLines = 0
		label.lineBreakMode = .byTruncatingTail
		label.allowsDefaultTighteningForTruncation = false
		label.adjustsFontForContentSizeCategory = true
		return label
	}

	func commonInit() {
		isAccessibilityElement = true
		separatorLeadingConstraint.isActive = true
		// The section already excludes the vertical toolbar from the cell width.
		separatorLayoutGuide.trailingAnchor.constraint(equalTo: contentView.trailingAnchor).isActive = true
		thumbnailView.contentMode = .scaleAspectFit
		thumbnailView.clipsToBounds = true
		thumbnailView.layer.cornerRadius = MainTimelineDefaultCellLayout.thumbnailCornerRadius
		thumbnailView.backgroundColor = Assets.Colors.thumbnailPlaceholder
		for view in [titleView, summaryView, dateView, feedNameView, iconView, indicatorView, thumbnailView] {
			contentView.addSubview(view)
			view.isAccessibilityElement = false
		}
		indicatorView.isHidden = true
		thumbnailView.isHidden = true
	}

	func updatedLayout(width: CGFloat) -> MainTimelineCellLayout {
		guard cellData != nil else {
			return MainTimelineDefaultCellLayout(width: width, insets: .zero, cellData: MainTimelineCellData())
		}
		if traitCollection.preferredContentSizeCategory.isAccessibilityCategory {
			return MainTimelineAccessibilityCellLayout(width: width, insets: .zero, cellData: cellData)
		}
		return MainTimelineDefaultCellLayout(width: width, insets: .zero, cellData: cellData)
	}

	/// Lays out again, since the thumbnail view is sized to the image. The placeholder color shows until there’s an image.
	func setThumbnailImage(_ image: UIImage?) {
		if thumbnailView.image !== image {
			thumbnailView.image = image
			thumbnailView.backgroundColor = image == nil ? Assets.Colors.thumbnailPlaceholder : nil
			setNeedsLayout()
		}
	}

	func setFrame(for label: UILabel, rect: CGRect) {
		if Int(floor(rect.height)) == 0 || Int(floor(rect.width)) == 0 {
			label.isHidden = true
		} else {
			label.isHidden = false
			label.setFrameIfNotEqual(rect)
		}
	}

	func updateSubviews() {
		titleView.numberOfLines = MainTimelineCellData.fullTitleMaximumNumberOfLines
        summaryView.numberOfLines = cellData.title.isEmpty ? 3 : max(1, AppDefaults.timelinePreviewLines)
        titleView.font = MainTimelineDefaultCellLayout.titleFont
		titleView.attributedText = cellData.attributedTitle.applyingBaseFont(MainTimelineDefaultCellLayout.titleFont)

		summaryView.font = MainTimelineDefaultCellLayout.summaryFont
		summaryView.text = cellData.summary

		dateView.font = MainTimelineDefaultCellLayout.dateFont
		dateView.text = cellData.dateString

		switch cellData.showFeedName {
		case .feed:
			feedNameView.font = MainTimelineDefaultCellLayout.feedNameFont
			feedNameView.text = cellData.feedName
			feedNameView.isHidden = false
		case .byline:
			feedNameView.font = MainTimelineDefaultCellLayout.feedNameFont
			feedNameView.text = cellData.byline
			feedNameView.isHidden = false
		case .none:
			feedNameView.isHidden = true
		}

		if cellData.showIcon, let iconImage = cellData.iconImage {
			iconView.iconImage = iconImage
			iconView.isHidden = false
		} else {
			iconView.iconImage = nil
			iconView.isHidden = true
		}

		if cellData.showThumbnail {
			setThumbnailImage(cellData.thumbnail)
			thumbnailView.isHidden = false
		} else {
			setThumbnailImage(nil)
			thumbnailView.isHidden = true
		}

		let active = isActiveSelection(configurationState)
		updateColors(active: active)
		updateIndicatorView(active: active)
		contentView.alpha = 1
		updateAccessibilityLabel()
		setNeedsLayout()
	}

	/// Matches the feeds list: accent background (and white text) when the timeline is first responder, gray otherwise.
	func isActiveSelection(_ state: UICellConfigurationState) -> Bool {
		state.isSelected && isInExpandedSplitView && enclosingViewController?.isFirstResponder == true
	}

	func updateColors(active: Bool) {
        guard cellData != nil else { return }
        let textAlpha: CGFloat = active && cellData.read && !AppDefaults.timelineShowsUnreadDots ? 0.65 : 1
        for label in [titleView, summaryView, dateView, feedNameView] {
            label.alpha = textAlpha
        }
		titleView.textColor = active ? .white : (cellData.read && !AppDefaults.timelineShowsUnreadDots ? .secondaryLabel : .label)
		summaryView.textColor = active ? .white : (cellData.title.isEmpty && !cellData.read ? .label : .secondaryLabel)
		dateView.textColor = active ? .white : .secondaryLabel
		feedNameView.textColor = active ? .white : .secondaryLabel
	}

	func updateIndicatorView(active: Bool) {
		guard cellData != nil else {
			indicatorView.isHidden = true
			return
		}
		if cellData.starred {
			indicatorView.iconImage = Assets.Images.starredFeed
			indicatorView.tintColor = active ? .white : Assets.Colors.star
			indicatorView.isHidden = false
        } else if AppDefaults.timelineShowsUnreadDots && !cellData.read {
            indicatorView.iconImage = Assets.Images.unreadCellIndicator
            indicatorView.tintColor = active ? .white : Assets.Colors.secondaryAccent
            indicatorView.isHidden = false
        } else {
            indicatorView.isHidden = true
		}
	}

	func updateAccessibilityLabel() {
		let starredStatus = cellData.starred ? "\(NSLocalizedString("Starred", comment: "Starred")), " : ""
		let unreadStatus = cellData.read ? "" : "\(NSLocalizedString("Unread", comment: "Unread")), "
		accessibilityLabel = starredStatus + unreadStatus + "\(cellData.feedName), \(cellData.title), \(cellData.summary), \(cellData.dateString)"
	}
}
