import Appearance
@testable import DesignSystem
import SwiftUI
import Testing

struct LineBackgroundTests {
    private let paper = Rectangle().fill(Color(HexColor("#16181D")!))

    /// One colour has to look like the two it stands for, laid over each other.
    @Test @MainActor func mixesTwoColoursAsIfOneLayOverTheOther() throws {
        let (pen, added) = (HexColor("#F2C55C")!, HexColor("#5BB98B")!)

        let one = try pixel(paper.overlay(Color(pen, opacity: 0.17, over: (added, 0.12))))
        let two = try pixel(paper.overlay(Color(added).opacity(0.12)).overlay(Color(pen).opacity(0.17)))

        #expect(zip(one, two).allSatisfy { abs(Int($0) - Int($1)) <= 1 })
        #expect(try one != pixel(paper))
    }

    @MainActor private func pixel(_ view: some View) throws -> [UInt8] {
        let image = try #require(ImageRenderer(content: view.frame(width: 4, height: 4)).cgImage)
        var pixels = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(
            data: &pixels, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return pixels
    }
}
