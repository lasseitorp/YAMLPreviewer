//
//  PreviewViewController.swift
//  YAMLPreviewExtension
//
//  Created by Lars McLachlan on 2026-03-08.
//

import Cocoa
import Quartz

class PreviewViewController: NSViewController, QLPreviewingController {

    /// Files larger than this are shown truncated so Quick Look stays responsive.
    private static let maxPreviewBytes = 2 * 1024 * 1024

    private var textView: NSTextView!

    override func loadView() {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true

        textView = scrollView.documentView as? NSTextView
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.backgroundColor = .textBackgroundColor
        textView.textContainerInset = NSSize(width: 14, height: 14)

        view = scrollView
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let limit = Self.maxPreviewBytes
        let highlighted = try await Task.detached(priority: .userInitiated) {
            let (text, truncated) = try Self.readText(at: url, limit: limit)
            let result = NSMutableAttributedString(attributedString: YAMLHighlighter.highlight(text))
            if truncated {
                let megabytes = limit / (1024 * 1024)
                result.append(NSAttributedString(
                    string: "\n\n… preview truncated at \(megabytes) MB",
                    attributes: [
                        .font: YAMLHighlighter.font,
                        .foregroundColor: NSColor.secondaryLabelColor,
                    ]))
            }
            return SendableAttributedString(value: result)
        }.value

        _ = view // make sure the view is loaded
        textView.textStorage?.setAttributedString(highlighted.value)
    }

    private nonisolated static func readText(at url: URL, limit: Int) throws -> (text: String, truncated: Bool) {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = try handle.read(upToCount: limit + 1) ?? Data()
        let truncated = data.count > limit
        if truncated {
            data = data.prefix(limit)
        }

        if let text = String(data: data, encoding: .utf8) {
            return (text, truncated)
        }
        // Truncation can split a multi-byte UTF-8 sequence; back off a few bytes.
        if truncated {
            for drop in 1...3 {
                if let text = String(data: data.dropLast(drop), encoding: .utf8) {
                    return (text, truncated)
                }
            }
        }
        // YAML may also be UTF-16/32 (with BOM); let Foundation sniff it.
        var converted: NSString?
        let encoding = NSString.stringEncoding(for: data, encodingOptions: nil,
                                               convertedString: &converted, usedLossyConversion: nil)
        if encoding != 0, let converted {
            return (converted as String, truncated)
        }
        return (String(decoding: data, as: UTF8.self), truncated)
    }
}

private struct SendableAttributedString: @unchecked Sendable {
    let value: NSAttributedString
}
