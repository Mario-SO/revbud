// Draws public/og.png, the picture shown with a link to the site. Run it with `bun run og`.
import AppKit
import WebKit

let website = URL(filePath: FileManager.default.currentDirectoryPath)
let page = website.appending(path: "scripts/og.html")
let picture = website.appending(path: "public/og.png")

@MainActor final class Artist: NSObject, WKNavigationDelegate {
    let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 1200, height: 630))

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
        options.snapshotWidth = 1200
        let image = try await view.takeSnapshot(configuration: options)
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 630, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: 1200, height: 630))
        try bitmap.representation(using: .png, properties: [:])!.write(to: picture)
    }
}

MainActor.assumeIsolated {
    let artist = Artist()
    artist.draw()
    withExtendedLifetime(artist) { NSApplication.shared.run() }
}
