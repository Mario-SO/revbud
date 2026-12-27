import SwiftUI

/// revbud's signature: a pencil line down the gutter beside the marked lines, which runs on
/// into the comment about them and ends at its number.
struct Bracket: Shape {
    let opens: Bool
    let closes: Bool
    let lineWidth: CGFloat

    private let reach: CGFloat = 9
    private let radius: CGFloat = 4

    func path(in rect: CGRect) -> Path {
        let edge = rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)

        return Path { path in
            if opens {
                path.move(to: CGPoint(x: reach, y: edge.minY))
                path.addArc(
                    tangent1End: CGPoint(x: edge.minX, y: edge.minY),
                    tangent2End: CGPoint(x: edge.minX, y: edge.maxY),
                    radius: radius
                )
            } else {
                path.move(to: CGPoint(x: edge.minX, y: rect.minY))
            }

            if closes {
                path.addArc(
                    tangent1End: CGPoint(x: edge.minX, y: edge.maxY),
                    tangent2End: CGPoint(x: reach, y: edge.maxY),
                    radius: radius
                )
                path.addLine(to: CGPoint(x: reach, y: edge.maxY))
            } else {
                path.addLine(to: CGPoint(x: edge.minX, y: rect.maxY))
            }
        }
    }
}

/// The end of the bracket: down from the lines above, then across to the comment's number.
struct BracketTie: Shape {
    let lineWidth: CGFloat
    /// The middle of the number.
    let turn: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: lineWidth / 2, y: rect.minY))
            path.addArc(
                tangent1End: CGPoint(x: lineWidth / 2, y: turn),
                tangent2End: CGPoint(x: rect.maxX, y: turn),
                radius: 7
            )
            path.addLine(to: CGPoint(x: rect.maxX, y: turn))
        }
    }
}

extension LineMark.Stage {
    var lineWidth: CGFloat { self == .current ? 3 : 2 }
    var opacity: Double { self == .current ? 1 : 0.75 }
}
