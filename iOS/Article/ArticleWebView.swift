//
//  ArticleWebView.swift
//  NetNewsWire-iOS
//
//  Created by Maurice Parker on 2/25/20.
//  Copyright © 2020 Ranchero Software. All rights reserved.
//

import Foundation
import WebKit

final class ArticleWebView: WKWebView {

	private var fullscreenStateObservation: NSKeyValueObservation?

	init(articleIconSchemeHandler: ArticleIconSchemeHandler) {
		let configuration = WebViewConfiguration.configuration(with: articleIconSchemeHandler)
		super.init(frame: .zero, configuration: configuration)
		isInspectable = true
		isFindInteractionEnabled = true
		// Use the system color until WebKit paints the theme, including under the bars.
		// <https://github.com/Ranchero-Software/NetNewsWire/issues/5587>
		backgroundColor = .systemBackground
		updateIndicatorStyle()
		registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
			self.updateIndicatorStyle()
		}
		fullscreenStateObservation = observe(\.fullscreenState, options: []) { [weak self] _, _ in
			Task { @MainActor in
				guard let self else {
					return
				}
				WebViewFullscreenKeeper.shared.updateRetention(for: self)
			}
		}
	}

	required init?(coder: NSCoder) {
		super.init(coder: coder)
	}
}

private extension ArticleWebView {

	// Keep the indicator legible while the page loads and when the appearance changes.
	func updateIndicatorStyle() {
		scrollView.indicatorStyle = traitCollection.userInterfaceStyle == .dark ? .white : .black
	}
}
