# YAML Previewer

A macOS Quick Look extension that shows `.yaml` and `.yml` files with syntax highlighting. Select a YAML file in Finder and press Space.

The preview colours keys, strings, numbers, booleans and nulls, comments, anchors and aliases, tags, and document markers. It uses the system font and colours, so it follows light and dark mode. You can select text and search it with ⌘F.

## Requirements

- macOS 26.2 or later
- Xcode 26 to build

## Install

1. Open `YAMLPreviewer.xcodeproj` in Xcode.
2. Select the **YAMLPreviewer** scheme and run it (⌘R). The app's only job is to host the extension, so its window just tells you that it's installed.
3. If Space still shows plain text, turn on **YAML Preview** under System Settings › General › Login Items & Extensions › Quick Look.

To keep the extension installed, copy the built `YAMLPreviewer.app` to `/Applications` and open it once.

## Limits

- The highlighter matches YAML line by line and does not parse it, so unusual constructs may be coloured wrong.
- Files over 2 MB are cut off at 2 MB, and text over about 1 MB is shown without colours, so large previews still open quickly.
- UTF-8 is the default encoding. UTF-16 and UTF-32 files are detected from their byte order mark.

## Project layout

- `YAMLPreviewer/`: the host app
- `YAMLPreviewExtension/`: the Quick Look extension. `PreviewViewController.swift` reads the file and `YAMLHighlighter.swift` colours it.

## License

MIT. See [LICENSE](LICENSE).
