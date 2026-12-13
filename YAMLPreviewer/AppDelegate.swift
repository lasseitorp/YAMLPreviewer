//
//  AppDelegate.swift
//  YAMLPreviewer
//
//  Created by Lars McLachlan on 2026-03-08.
//

import Cocoa

@main
class AppDelegate: NSObject, NSApplicationDelegate {

    @IBOutlet var window: NSWindow!

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        // The app only exists to host the Quick Look extension; explain that.
        let title = NSTextField(labelWithString: "YAML Previewer is installed")
        title.font = .systemFont(ofSize: 20, weight: .semibold)

        let body = NSTextField(wrappingLabelWithString:
            "Select a .yaml or .yml file in Finder and press Space to see a syntax-highlighted preview.\n\n"
            + "If the preview does not appear, enable “YAML Preview” under "
            + "System Settings › General › Login Items & Extensions › Quick Look.")
        body.textColor = .secondaryLabelColor
        body.alignment = .center

        let stack = NSStackView(views: [title, body])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        guard let contentView = window.contentView else { return }
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -32),
            body.widthAnchor.constraint(lessThanOrEqualToConstant: 380),
        ])
        window.title = "YAML Previewer"
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }
}
