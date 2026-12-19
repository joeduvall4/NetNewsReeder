//
//  RootSplitViewController.swift
//  NetNewsWire-iOS
//
//  Created by Maurice Parker on 9/4/19.
//  Copyright © 2019 Ranchero Software. All rights reserved.
//

import UIKit
import Account

extension UISplitViewController {
	/// In a collapsed navigation stack, Back always uses the leading edge.
	var navigationEdgeIsOnRight: Bool {
		let isRTL = traitCollection.layoutDirection == .rightToLeft
		return isCollapsed || primaryEdge == .leading ? isRTL : !isRTL
	}
}

final class RootSplitViewController: UISplitViewController {

	var coordinator: SceneCoordinator!

	func updateTimelinePosition() {
		// UIKit places the feed list and timeline together. Keep their column roles
		// so collapsing the split still pushes feeds, timeline, then article.
		let isRTL = traitCollection.layoutDirection == .rightToLeft
		let edge: PrimaryEdge = AppDefaults.timelineOnRight == isRTL ? .leading : .trailing
		if primaryEdge != edge {
			primaryEdge = edge
		}
	}

	/// True during rotation, window resizes, and background snapshots, when UIKit changes the display mode on its own.
	/// Also true when the view’s size differs from its last layout, which covers resizes that skip `viewWillTransition`.
	var isSizeChanging: Bool {
		isTransitioningSize || view.bounds.size != lastLayoutSize
	}

	private var isTransitioningSize = false
	private var lastLayoutSize = CGSize.zero

    private var usesTwoColumnWidth = false
    private(set) var usesPortraitTimelineWidth = false

    override func viewWillLayoutSubviews() {
        updateColumnLayout(for: view.bounds.size)
        super.viewWillLayoutSubviews()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        updateColumnLayout(for: view.bounds.size)
    }

    private func updateColumnLayout(for size: CGSize) {
        let availableWidth = size.width - view.safeAreaInsets.left - view.safeAreaInsets.right
        guard availableWidth > 0 else { return }

        let wasTransitioningSize = isTransitioningSize
        isTransitioningSize = true
        defer { isTransitioningSize = wasTransitioningSize }

        // Respect the user's timeline minimum while retaining a readable article column.
        let timelineMinimum = CGFloat(AppDefaults.timelineMinimumWidth)
        if minimumSupplementaryColumnWidth != timelineMinimum {
            minimumSupplementaryColumnWidth = timelineMinimum
        }
        let canShowTwoColumns = availableWidth >= timelineMinimum + 320
        let portraitLayout = canShowTwoColumns && availableWidth < 900 && size.height > size.width
        if portraitLayout != usesPortraitTimelineWidth {
            usesPortraitTimelineWidth = portraitLayout
            let savedWidth = portraitLayout ? AppDefaults.portraitTimelineWidth : AppDefaults.timelineWidth
            preferredSupplementaryColumnWidth = max(timelineMinimum, CGFloat(savedWidth ?? (portraitLayout ? 280 : 320)))
        }
        if #available(iOS 26, *) {
            // A regular size class alone does not guarantee tiling: UIKit's
            // automatic reader minimum can force an overlay at narrow widths.
            let readerMinimum: CGFloat = canShowTwoColumns ? 320 : UISplitViewController.automaticDimension
            if minimumSecondaryColumnWidth != readerMinimum {
                minimumSecondaryColumnWidth = readerMinimum
            }
        }
        if canShowTwoColumns {
            // Reading an override that has not been set raises a UIKit exception.
            if !traitOverrides.contains(UITraitHorizontalSizeClass.self) || traitOverrides.horizontalSizeClass != .regular {
                traitOverrides.horizontalSizeClass = .regular
            }
        } else {
            traitOverrides.remove(UITraitHorizontalSizeClass.self)
        }

        // Leave room for the reader when a previously saved timeline width is large.
        let maximumTimelineWidth = max(timelineMinimum, min(440, availableWidth - 320))
        if maximumSupplementaryColumnWidth != maximumTimelineWidth {
            maximumSupplementaryColumnWidth = maximumTimelineWidth
        }

        let usesTwoColumnWidth = canShowTwoColumns && availableWidth < 900
        if usesTwoColumnWidth != self.usesTwoColumnWidth {
            self.usesTwoColumnWidth = usesTwoColumnWidth
            if usesTwoColumnWidth {
                preferredDisplayMode = .oneBesideSecondary
            } else if canShowTwoColumns {
                preferredDisplayMode = UISplitViewController.DisplayMode(rawValue: AppDefaults.splitViewPreferredDisplayMode) ?? .oneBesideSecondary
            }
        }
    }

	override var prefersStatusBarHidden: Bool {
		return coordinator.prefersStatusBarHidden
	}

	override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
		return .slide
	}

	override func viewDidAppear(_ animated: Bool) {
		super.viewDidAppear(animated)
		coordinator.resetFocus()
	}

	override func viewDidLayoutSubviews() {
		super.viewDidLayoutSubviews()
		lastLayoutSize = view.bounds.size
		if #available(iOS 27.1, *), let nav = viewController(for: .supplementary)?.navigationController {
			// Duo can place the navigation bar inside the top safe area beside the clock.
			// A small positive inset keeps the narrow timeline's title and filter below it.
			let needsRoom = usesPortraitTimelineWidth && navigationEdgeIsOnRight &&
				view.safeAreaInsets.top > nav.navigationBar.bounds.height
			let inset: CGFloat = needsRoom ? 1 : 0
			if nav.additionalSafeAreaInsets.top != inset {
				nav.additionalSafeAreaInsets.top = inset
			}
		}
	}

	override func viewWillTransition(to size: CGSize, with transitionCoordinator: UIViewControllerTransitionCoordinator) {
		isTransitioningSize = true
        updateColumnLayout(for: size)
		super.viewWillTransition(to: size, with: transitionCoordinator)
		transitionCoordinator.animate(alongsideTransition: nil) { [weak self] _ in
			self?.isTransitioningSize = false
                self?.coordinator.timelineDidLayout()
		}
	}

	/// Show a column for programmatic navigation.
	/// Pass `bypassDisplayModeRestriction: true` for user-initiated navigation, so it can
	/// reveal a column the display-mode suppression below would otherwise keep hidden.
	/// <https://github.com/Ranchero-Software/NetNewsWire/issues/3138>
	func showColumn(_ column: UISplitViewController.Column, bypassDisplayModeRestriction: Bool = false) {
		guard !coordinator.isNavigationDisabled else { return }

		/// Collapsed navigation must always reveal the requested column.
		if isCollapsed {
			show(column)
			return
		}

		/// In certain scenarios, we don't want to select a feed or article
		/// and have the display mode change as this interferes with state
		/// restoration of the feeds and timeline display modes.
		if !bypassDisplayModeRestriction {

			/// Don't show primary when the display mode is timeline + article or article only.
			if column == .primary && (displayMode == .oneBesideSecondary || displayMode == .secondaryOnly) {
				return
			}

			/// Don't show the timeline when the display mode is article only.
			if column == .supplementary && displayMode == .secondaryOnly {
				return
			}
		}

		show(column)
	}

	// MARK: Keyboard Shortcuts

	@objc func scrollOrGoToNextUnread(_ sender: Any?) {
		coordinator.scrollOrGoToNextUnread()
	}

	@objc func scrollUp(_ sender: Any?) {
		coordinator.scrollUp()
	}

	@objc func goToPreviousUnread(_ sender: Any?) {
		coordinator.selectPrevUnread()
	}

	@objc func nextUnread(_ sender: Any?) {
		coordinator.selectNextUnread()
	}

	@objc func markRead(_ sender: Any?) {
		coordinator.markAsReadForCurrentArticle()
	}

	@objc func markUnreadAndGoToNextUnread(_ sender: Any?) {
		coordinator.markAsUnreadForCurrentArticle()
		coordinator.selectNextUnread()
	}

	@objc func markAllAsReadAndGoToNextUnread(_ sender: Any?) {
		if !coordinator.isTimelineUnreadAvailable {
			coordinator.selectNextUnread()
			return
		}
		let articlesToMark = coordinator.articles
		let title = NSLocalizedString("Mark All as Read", comment: "Command")

		let completion: () -> Void = { [weak self] in
			guard let self else {
				return
			}
			self.coordinator.markAsReadAndShowSidebar(articlesToMark) {
				self.coordinator.selectNextUnread()
			}
		}

		// Anchor to the Mark All as Read button (keyboard shortcut has no source view).
		// <https://github.com/Ranchero-Software/NetNewsWire/issues/5370>
		if let markAllAsReadButton = (viewController(for: .supplementary) as? MainTimelineViewController)?.markAllAsReadButton {
			MarkAsReadAlertController.confirm(self, confirmTitle: title, sourceType: markAllAsReadButton, completion: completion)
		} else {
			MarkAsReadAlertController.confirm(self, confirmTitle: title, sourceType: view as UIView, completion: completion)
		}
	}

	@objc func markAboveAsRead(_ sender: Any?) {
		coordinator.markAboveAsRead()
	}

	@objc func markBelowAsRead(_ sender: Any?) {
		coordinator.markBelowAsRead()
	}

	@objc func markUnread(_ sender: Any?) {
		coordinator.markAsUnreadForCurrentArticle()
	}

	@objc func goToPreviousSubscription(_ sender: Any?) {
		coordinator.selectPrevFeed()
	}

	@objc func goToNextSubscription(_ sender: Any?) {
		coordinator.selectNextFeed()
	}

	@objc func openInBrowser(_ sender: Any?) {
		coordinator.showBrowserForCurrentArticle()
	}

	@objc func openInAppBrowser(_ sender: Any?) {
		coordinator.showInAppBrowser()
	}

	@objc func articleSearch(_ sender: Any?) {
		coordinator.showSearch()
	}

	@objc func addNewFeed(_ sender: Any?) {
		coordinator.showAddFeed()
	}

	@objc func addNewFolder(_ sender: Any?) {
		coordinator.showAddFolder()
	}

	@objc func cleanUp(_ sender: Any?) {
		coordinator.cleanUp(conditional: false)
	}

	@objc func toggleReadFeedsFilter(_ sender: Any?) {
		coordinator.toggleReadFeedsFilter()
	}

	@objc func toggleReadArticlesFilter(_ sender: Any?) {
		coordinator.toggleReadArticlesFilter()
	}

	@objc func refresh(_ sender: Any?) {
		appDelegate.manualRefresh(errorHandler: ErrorHandler.present(self))
	}

	@objc func goToToday(_ sender: Any?) {
		coordinator.selectTodayFeed()
	}

	@objc func goToAllUnread(_ sender: Any?) {
		coordinator.selectAllUnreadFeed()
	}

	@objc func goToStarred(_ sender: Any?) {
		coordinator.selectStarredFeed()
	}

	@objc func goToSettings(_ sender: Any?) {
		coordinator.showSettings()
	}

	@objc func toggleRead(_ sender: Any?) {
		coordinator.toggleReadForCurrentArticle()
	}

	@objc func toggleReaderView(_ sender: Any?) {
		coordinator.toggleReaderViewForCurrentArticle()
	}

	@objc func toggleStarred(_ sender: Any?) {
		coordinator.toggleStarredForCurrentArticle()
	}
}
