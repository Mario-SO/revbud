import Foundation
import PullRequests

/// An editor that opens a line when it is given a link.
public struct Editor: Hashable, Sendable, Identifiable {
    /// The scheme of its links, which says whether it is installed.
    public let id: String
    public let name: String
    private let form: Form

    private enum Form {
        /// `zed://file/Users/me/app/main.rs:12`
        case path
        /// `idea://open?file=/Users/me/app/main.rs&line=12`
        case file
        /// `txmt://open?url=file:///Users/me/app/main.rs&line=12`
        case url
    }

    public static let all: [Editor] = [
        Editor(id: "zed", name: "Zed", form: .path),
        Editor(id: "cursor", name: "Cursor", form: .path),
        Editor(id: "vscode", name: "Visual Studio Code", form: .path),
        Editor(id: "vscode-insiders", name: "VS Code Insiders", form: .path),
        Editor(id: "vscodium", name: "VSCodium", form: .path),
        Editor(id: "windsurf", name: "Windsurf", form: .path),
        Editor(id: "idea", name: "IntelliJ IDEA", form: .file),
        Editor(id: "webstorm", name: "WebStorm", form: .file),
        Editor(id: "pycharm", name: "PyCharm", form: .file),
        Editor(id: "goland", name: "GoLand", form: .file),
        Editor(id: "rustrover", name: "RustRover", form: .file),
        Editor(id: "phpstorm", name: "PhpStorm", form: .file),
        Editor(id: "rubymine", name: "RubyMine", form: .file),
        Editor(id: "clion", name: "CLion", form: .file),
        Editor(id: "txmt", name: "TextMate", form: .url),
        Editor(id: "x-bbedit", name: "BBEdit", form: .url),
        Editor(id: "mvim", name: "MacVim", form: .url),
    ]

    /// The scheme alone, to ask the system who opens it.
    public var scheme: URL { URL(string: "\(id)://")! }

    /// - Parameter file: The whole path, from the root of the disk.
    public func link(to file: String, line: Int) -> URL? {
        let path = Self.encoded(file)
        let text = switch form {
        case .path: "\(id)://file\(path):\(line)"
        case .file: "\(id)://open?file=\(path)&line=\(line)"
        case .url: "\(id)://open?url=\(Self.encoded("file://" + path))&line=\(line)"
        }
        return URL(string: text)
    }

    /// Stricter than a path has to be, because `?`, `#`, `&` and `+` are allowed in file names.
    private static func encoded(_ path: String) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/:")
        return path.addingPercentEncoding(withAllowedCharacters: plain) ?? path
    }
}

/// A command of one's own that opens a line, for an editor without links or in a terminal.
public struct EditorCommand: Hashable, Sendable {
    public let text: String

    public init(_ text: String) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The names that stand for what to open.
    public static let placeholders = ["{file}", "{line}", "{folder}"]

    /// Without the file it would open the same thing every time.
    public var isUsable: Bool { text.contains("{file}") }

    /// A script that takes the file, the line and the project's folder, and runs the command. They
    /// reach it as variables in quotes, so nothing in the name of a file can be run.
    public var script: String {
        var command = text
        for placeholder in Self.placeholders {
            let variable = "\"$\(placeholder.dropFirst().dropLast())\""
            // Quotes around a placeholder would end the ones around the variable.
            for quoted in ["\"\(placeholder)\"", "'\(placeholder)'", placeholder] {
                command = command.replacingOccurrences(of: quoted, with: variable)
            }
        }
        return """
        file=$1 line=$2 folder=$3
        PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
        cd "$folder" || exit 1
        \(command)

        """
    }
}

extension ChangedFile {
    /// The line in the new version for a place in the diff: its own, or for a removed line the
    /// next one that is still there.
    public func newLine(at position: LinePosition?) -> Int {
        let lines = hunks.flatMap(\.lines)
        guard let position, let index = lines.firstIndex(where: { $0.id == position }) else {
            return lines.first { $0.kind != .unchanged }.flatMap { newLine(at: $0.id) } ?? 1
        }
        let line = lines[index...].lazy.compactMap(\.newNumber).first ?? lines[..<index].lazy.reversed().compactMap(\.newNumber).first
        return line ?? 1
    }
}
