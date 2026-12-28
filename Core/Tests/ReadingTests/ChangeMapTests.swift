import CoreGraphics
import PullRequests
import Reading
import Testing

struct ChangeMapTests {
    private func files(_ count: Int) -> [ChangedFile] {
        (0..<count).map { ChangedFile(path: "src/\($0 % 7)/file\($0).ts", additions: ($0 * 37) % 300, deletions: $0 % 9, content: .unavailable) }
            .sorted { $0.path < $1.path }
    }

    @Test(arguments: [1, 3, 31, 200])
    func everyFileHasItsOwnRoom(count: Int) {
        let map = ChangeMap(of: files(count), width: 380, height: 560)
        #expect(map.blocks.count == count)
        #expect(Set(map.blocks.map(\.path)).count == count)
        for (index, block) in map.blocks.enumerated() {
            #expect(block.frame.width > 40 && block.frame.height > 28, "\(block)")
            #expect(CGRect(x: -0.5, y: -0.5, width: 381, height: map.height + 1).contains(block.frame))
            #expect(!map.blocks[(index + 1)...].contains { $0.frame.insetBy(dx: 0.5, dy: 0.5).intersects(block.frame) })
        }
    }

    @Test func aSmallOneFillsTheScreenAndALargeOneScrolls() {
        #expect(ChangeMap(of: files(12), width: 380, height: 560).height == 560)
        #expect(ChangeMap(of: files(200), width: 380, height: 560).height > 900)
    }

    @Test func nothingChangedIsNoTrouble() {
        #expect(ChangeMap(of: [], width: 380, height: 560).blocks.isEmpty)
    }
}
