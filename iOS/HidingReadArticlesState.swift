//
//  HidingReadArticlesState.swift
//  NetNewsWire-iOS
//
//  Created by Brent Simmons on 12/8/25.
//  Copyright © 2025 Ranchero Software. All rights reserved.
//

import Foundation
import Account

enum TimelineFilter: Hashable {
	case all, unread, starred
}

@MainActor final class HidingReadArticlesState {
	// Starred lasts for the current sidebar selection, leaving its saved read filter intact.
	private var starredSidebarItemID: SidebarItemIdentifier?
	private var smartFeedsHidingReadArticles = Set<String>()
	private var feedsHidingReadArticles = [String: Set<String>]() // accountID: Set<feed.feedID>
	private var foldersShowingReadArticles = [String: Set<String>]() // accountID: Set<folder.nameForDisplay>

	func copy(from stateRestorationInfo: StateRestorationInfo) {
		resetTemporaryFilter()
		smartFeedsHidingReadArticles = stateRestorationInfo.smartFeedsHidingReadArticles
		feedsHidingReadArticles = stateRestorationInfo.feedsHidingReadArticles
		foldersShowingReadArticles = stateRestorationInfo.foldersShowingReadArticles
	}

	func save() {
		saveSmartFeedsHidingReadArticles()
		saveFeedsHidingReadArticles()
		saveFoldersShowingReadArticles()
	}

	func timelineFilter(for sidebarItemID: SidebarItemIdentifier) -> TimelineFilter? {
		switch sidebarItemID {
		case .smartFeed:
			return nil
		case .feed, .folder:
			if starredSidebarItemID == sidebarItemID {
				return .starred
			}
			return isHidingReadArticles(for: sidebarItemID) ? .unread : .all
		}
	}

	func setTimelineFilter(_ filter: TimelineFilter, for sidebarItemID: SidebarItemIdentifier) {
		guard let current = timelineFilter(for: sidebarItemID), current != filter else {
			return
		}
		if filter == .starred {
			starredSidebarItemID = sidebarItemID
			return
		}
		resetTemporaryFilter()
		let hideRead = filter == .unread
		if hideRead != isHidingReadArticles(for: sidebarItemID) {
			saveHidingReadArticles(for: sidebarItemID, hiding: hideRead)
		}
	}

	func resetTemporaryFilter() {
		starredSidebarItemID = nil
	}

	// A folder's sidebar identifier includes its display name.
	func selectedFolderDidChangeName(_ folder: Folder) {
		if case .folder(let accountID, _)? = starredSidebarItemID, accountID == folder.accountID {
			starredSidebarItemID = folder.sidebarItemID
		}
	}

	func toggleHidingReadArticles(for sidebarItemID: SidebarItemIdentifier) {
		assert(canToggleHidingReadArticles(for: sidebarItemID))
		if !canToggleHidingReadArticles(for: sidebarItemID) {
			return
		}

		let hidesReadArticles = isHidingReadArticles(for: sidebarItemID)
		let toggledValue = !hidesReadArticles
		saveHidingReadArticles(for: sidebarItemID, hiding: toggledValue)
	}

	func isHidingReadArticles(for sidebarItemID: SidebarItemIdentifier) -> Bool {
		if starredSidebarItemID == sidebarItemID {
			return false
		}
		switch sidebarItemID {

		case .smartFeed(let id):
			if isUnreadSmartFeed(sidebarItemID) {
				return true
			}
			return smartFeedsHidingReadArticles.contains(id)

		case .feed(let accountID, let feedID):
			var isHidingReadArticles = false
			if let feedIDs = feedsHidingReadArticles[accountID] {
				isHidingReadArticles = feedIDs.contains(feedID)
			}
			return isHidingReadArticles

		case .folder(let accountID, let folderName):
			// Folders hide read articles by default, so we check if not showing read articles.
			var isHidingReadArticles = true
			if let folderNames = foldersShowingReadArticles[accountID] {
				isHidingReadArticles = !folderNames.contains(folderName)
			}
			return isHidingReadArticles
		}
	}

	func canToggleHidingReadArticles(for sidebarItemID: SidebarItemIdentifier) -> Bool {
		// The only item that can't be toggled is the unread smart feed.
		!isUnreadSmartFeed(sidebarItemID)
	}
}

private extension HidingReadArticlesState {

	func isUnreadSmartFeed(_ sidebarItemID: SidebarItemIdentifier) -> Bool {
		sidebarItemID == SmartFeedsController.shared.unreadFeed.sidebarItemID
	}

	func saveHidingReadArticles(for sidebarItemID: SidebarItemIdentifier, hiding: Bool) {
		switch sidebarItemID {

		case .smartFeed(let id):
			if isUnreadSmartFeed(sidebarItemID) {
				return
			}
			if hiding {
				smartFeedsHidingReadArticles.insert(id)
			} else {
				smartFeedsHidingReadArticles.remove(id)
			}
			saveSmartFeedsHidingReadArticles()

		case .feed(let accountID, let feedID):
			if hiding {
				var feedIDs = feedsHidingReadArticles[accountID] ?? Set<String>()
				feedIDs.insert(feedID)
				feedsHidingReadArticles[accountID] = feedIDs
			} else {
				feedsHidingReadArticles[accountID]?.remove(feedID)
			}
			saveFeedsHidingReadArticles()

		case .folder(let accountID, let folderName):
			// Folders hide read articles by default, so we store the folder
			// only if it's showing read articles. It's the opposite of
			// feedsHidingReadArticles.
			if hiding {
				foldersShowingReadArticles[accountID]?.remove(folderName)
			} else {
				var folderNames = foldersShowingReadArticles[accountID] ?? Set<String>()
				folderNames.insert(folderName)
				foldersShowingReadArticles[accountID] = folderNames
			}
			saveFoldersShowingReadArticles()
		}
	}

	func saveFoldersShowingReadArticles() {
		var d = foldersShowingReadArticles

		// Filter out accounts and folders that no longer exist.
		for accountID in Array(d.keys) {
			guard let account = AccountManager.shared.existingAccount(accountID: accountID) else {
				d[accountID] = nil
				continue
			}
			d[accountID] = d[accountID]?.filter { account.existingFolder(withDisplayName: $0) != nil }
		}

		AppDefaults.foldersShowingReadArticles = d
	}

	func saveFeedsHidingReadArticles() {
		var d = feedsHidingReadArticles

		// Filter out accounts and feeds that no longer exist.
		for accountID in Array(d.keys) {
			guard let account = AccountManager.shared.existingAccount(accountID: accountID) else {
				d[accountID] = nil
				continue
			}
			d[accountID] = d[accountID]?.filter { account.existingFeed(withFeedID: $0) != nil }
		}

		AppDefaults.feedsHidingReadArticles = d
	}

	func saveSmartFeedsHidingReadArticles() {
		AppDefaults.smartFeedsHidingReadArticles = smartFeedsHidingReadArticles
	}
}
