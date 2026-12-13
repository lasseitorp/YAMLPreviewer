//
//  YAMLHighlighter.swift
//  YAMLPreviewExtension
//
//  A small line-based YAML syntax highlighter. It is not a YAML parser: it
//  recognises the common lexical shapes (keys, scalars, comments, anchors,
//  tags, block scalars, document markers) well enough for a readable preview.
//

import Cocoa

enum YAMLHighlighter {

    static let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    /// Above this size the text is shown without colours.
    private static let maxHighlightLength = 1_000_000

    private enum Token {
        case key, string, number, keyword, comment, anchor, tag, marker, punctuation

        var color: NSColor {
            switch self {
            case .key: return .systemBlue
            case .string: return .systemRed
            case .number: return .systemPurple
            case .keyword: return .systemPink
            case .comment: return .secondaryLabelColor
            case .anchor: return .systemOrange
            case .tag: return .systemTeal
            case .marker: return .tertiaryLabelColor
            case .punctuation: return .secondaryLabelColor
            }
        }
    }

    // MARK: - Patterns

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Patterns are compile-time constants; a failure here is a programmer error.
        try! NSRegularExpression(pattern: pattern)
    }

    private static let quoted = #""(?:[^"\\]|\\.)*"|'(?:[^']|'')*'"#
    private static let number = #"[-+]?(?:0x[0-9a-fA-F]+|0o[0-7]+|\d[\d_]*(?:\.\d*)?(?:[eE][-+]?\d+)?|\.\d+(?:[eE][-+]?\d+)?|\.(?:inf|Inf|INF))|\.(?:nan|NaN|NAN)"#
    private static let keyword = #"true|True|TRUE|false|False|FALSE|null|Null|NULL|yes|Yes|YES|no|No|NO|on|On|ON|off|Off|OFF|~"#

    /// 1: indentation and sequence dashes, 2: key, 3: colon
    private static let keyLine = regex(
        #"^([ \t]*(?:-[ \t]+)*)(\#(quoted)|[^\s"'#\[\]{},&*!|>%@`-][^#]*?|-[^\s#][^#]*?)[ \t]*(:)(?=[ \t]|$)"#)
    /// 1: indentation and sequence dashes
    private static let dashLine = regex(#"^([ \t]*(?:-[ \t]+)*-)(?=[ \t]|$)"#)
    private static let documentMarker = regex(#"^(?:---|\.\.\.)(?=[ \t]|$)"#)
    private static let directive = regex(#"^%\w+.*$"#)
    /// Leading tag / anchor properties of a value. 1: tag, 2: anchor
    private static let property = regex(#"\G[ \t]*(?:(![^\s,\[\]{}]*)|(&[^\s,\[\]{}]+))"#)
    private static let alias = regex(#"\G[ \t]*(\*[^\s,\[\]{}]+)[ \t]*$"#)
    private static let blockScalar = regex(#"\G[ \t]*([|>][-+0-9]*)[ \t]*$"#)
    private static let wholeNumber = regex(#"\G[ \t]*(\#(number))[ \t]*$"#)
    private static let wholeKeyword = regex(#"\G[ \t]*(\#(keyword))[ \t]*$"#)
    private static let wholeQuoted = regex(#"\G[ \t]*(\#(quoted))[ \t]*$"#)
    /// Tokens inside flow collections. 1: string, 2: key, 3: tag, 4: anchor/alias, 5: number, 6: keyword, 7: punctuation
    private static let flowToken = regex(
        #"(\#(quoted))"#
        + #"|(?<=[\[{,])[ \t]*([^\s,\[\]{}:"'][^,\[\]{}:]*?)[ \t]*(?=:(?:[ \t]|$))"#
        + #"|(?<![^\s\[{,])(![^\s,\[\]{}]*)"#
        + #"|(?<![^\s\[{,])([&*][^\s,\[\]{}]+)"#
        + #"|(?<![^\s\[{,:])(\#(number))(?=[ \t]*(?:[,\]}]|$))"#
        + #"|(?<![^\s\[{,:])(\#(keyword))(?=[ \t]*(?:[,\]}]|$))"#
        + #"|([\[\]{},])"#)

    // MARK: - Highlighting

    static func highlight(_ text: String) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph,
        ])
        let source = text as NSString
        guard source.length <= maxHighlightLength else { return result }

        func paint(_ token: Token, _ range: NSRange) {
            guard range.location != NSNotFound, range.length > 0 else { return }
            result.addAttribute(.foregroundColor, value: token.color, range: range)
        }

        // Indentation of the construct that opened the current block scalar, or nil.
        var blockScalarIndent: Int?

        result.beginEditing()
        source.enumerateSubstrings(in: NSRange(location: 0, length: source.length),
                                   options: [.byLines, .substringNotRequired]) { _, line, _, _ in
            let indent = indentation(of: line, in: source)

            if let parentIndent = blockScalarIndent {
                if indent == line.length || indent > parentIndent {
                    paint(.string, line)
                    return
                }
                blockScalarIndent = nil
            }

            if let match = documentMarker.firstMatch(in: text, options: [.anchored], range: line) {
                paint(.marker, match.range)
            } else if directive.firstMatch(in: text, options: [.anchored], range: line) != nil {
                paint(.keyword, line)
                return
            }

            // Split off a trailing comment.
            var content = line
            if let commentStart = commentStart(in: line, of: source) {
                paint(.comment, NSRange(location: commentStart, length: NSMaxRange(line) - commentStart))
                content.length = commentStart - line.location
            }

            // Structure: optional "- " markers and an optional "key:".
            var valueStart = content.location
            var parentIndent = indent
            if let match = keyLine.firstMatch(in: text, options: [], range: content) {
                paint(.punctuation, match.range(at: 1))
                paint(.key, match.range(at: 2))
                paint(.punctuation, match.range(at: 3))
                valueStart = NSMaxRange(match.range)
                parentIndent = match.range(at: 2).location - line.location
            } else if let match = dashLine.firstMatch(in: text, options: [], range: content) {
                paint(.punctuation, match.range(at: 1))
                valueStart = NSMaxRange(match.range)
                parentIndent = NSMaxRange(match.range) - 1 - line.location
            } else if documentMarker.firstMatch(in: text, options: [.anchored], range: content) != nil {
                valueStart = content.location + 3
            }

            var value = NSRange(location: valueStart, length: NSMaxRange(content) - valueStart)

            // Node properties: !tag and &anchor, in any order.
            while let match = property.firstMatch(in: text, options: [], range: value) {
                paint(.tag, match.range(at: 1))
                paint(.anchor, match.range(at: 2))
                let end = NSMaxRange(match.range)
                value = NSRange(location: end, length: NSMaxRange(value) - end)
            }

            if let match = blockScalar.firstMatch(in: text, options: [], range: value) {
                paint(.punctuation, match.range(at: 1))
                blockScalarIndent = parentIndent
            } else if let match = alias.firstMatch(in: text, options: [], range: value) {
                paint(.anchor, match.range(at: 1))
            } else if let match = wholeQuoted.firstMatch(in: text, options: [], range: value) {
                paint(.string, match.range(at: 1))
            } else if let match = wholeNumber.firstMatch(in: text, options: [], range: value) {
                paint(.number, match.range(at: 1))
            } else if let match = wholeKeyword.firstMatch(in: text, options: [], range: value) {
                paint(.keyword, match.range(at: 1))
            } else if isFlowCollection(value, in: source) {
                flowToken.enumerateMatches(in: text, options: [], range: value) { match, _, _ in
                    guard let match else { return }
                    paint(.string, match.range(at: 1))
                    paint(.key, match.range(at: 2))
                    paint(.tag, match.range(at: 3))
                    paint(.anchor, match.range(at: 4))
                    paint(.number, match.range(at: 5))
                    paint(.keyword, match.range(at: 6))
                    paint(.punctuation, match.range(at: 7))
                }
            }
            // Anything else is a plain (unquoted) scalar and keeps the default colour.
        }
        result.endEditing()
        return result
    }

    // MARK: - Helpers

    private static let space: unichar = 0x20
    private static let tab: unichar = 0x09

    private static func indentation(of line: NSRange, in source: NSString) -> Int {
        var count = 0
        while count < line.length {
            let character = source.character(at: line.location + count)
            guard character == space || character == tab else { break }
            count += 1
        }
        return count
    }

    private static func isFlowCollection(_ value: NSRange, in source: NSString) -> Bool {
        var index = value.location
        while index < NSMaxRange(value) {
            let character = source.character(at: index)
            if character == space || character == tab {
                index += 1
                continue
            }
            return character == 0x5B /* [ */ || character == 0x7B /* { */
        }
        return false
    }

    /// Location of the `#` starting a comment on this line, ignoring `#` inside quoted strings.
    private static func commentStart(in line: NSRange, of source: NSString) -> Int? {
        let hash: unichar = 0x23, singleQuote: unichar = 0x27, doubleQuote: unichar = 0x22, backslash: unichar = 0x5C
        // Characters after which a quote opens a quoted scalar: whitespace and  [ { , : -
        let openers: Set<unichar> = [space, tab, 0x5B, 0x7B, 0x2C, 0x3A, 0x2D]

        var quote: unichar?
        var previous: unichar = space
        var index = line.location
        let end = NSMaxRange(line)
        while index < end {
            let character = source.character(at: index)
            if let open = quote {
                if open == doubleQuote && character == backslash {
                    index += 1 // skip the escaped character
                } else if character == open {
                    quote = nil
                }
            } else if (character == singleQuote || character == doubleQuote) && openers.contains(previous) {
                quote = character
            } else if character == hash && (previous == space || previous == tab) {
                return index
            }
            previous = character
            index += 1
        }
        return nil
    }
}
