// Draws a page as a picture: swift scripts/draw.swift <page.html> <picture.png> <width> <height>
// `bun run og` draws the picture shown with a link, `bun run installer` what is behind the icons
// in the Mac app's disk image.
import AppKit
import WebKit

let website = URL(filePath: FileManager.default.currentDirectoryPath)
let given = Array(CommandLine.arguments[1...])
precondition(given.count == 4, "Usage: swift scripts/draw.swift <page.html> <picture.png> <width> <height>")
let (width, height) = (Int(given[2])!, Int(given[3])!)
let page = website.appending(path: given[0])
let picture = URL(filePath: given[1])

@MainActor final class Artist: NSObject, WKNavigationDelegate {
    let view = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: height))

    func draw() {
        view.navigationDelegate = self
        view.loadFileURL(page, allowingReadAccessTo: website)
    }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        Task {
            do { try await save() } catch { fatalError("\(error)") }
            exit(0)
        }
    }

    func save() async throws {
        _ = try await view.callAsyncJavaScript("await document.fonts.ready; await Promise.all([...document.images].map(image => image.decode()))", contentWorld: .page)
        let options = WKSnapshotConfiguration()
        options.snapshotWidth = NSNumber(value: width)
        let image = try await view.takeSnapshot(configuration: options)
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        try bitmap.representation(using: .png, properties: [:])!.write(to: picture)
    }
}

MainActor.assumeIsolated {
    let artist = Artist()
    artist.draw()
    withExtendedLifetime(artist) { NSApplication.shared.run() }
}
