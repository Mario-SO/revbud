import Foundation

/// The `revbud` command: a link, in a folder where terminals look for commands, to the script
/// inside the app.
public struct RevbudCommand: Hashable, Sendable {
    /// What is at a path where the command could be.
    public enum Found: Hashable, Sendable {
        case nothing
        case link(to: String)
        case somethingElse
    }

    public enum Standing: Hashable, Sendable {
        case notInstalled
        case installed(at: String)
        /// The link is there, but the copy of revbud it points at moved, went, or is another one.
        case pointsElsewhere(at: String)
        /// Something that isn't ours has the name.
        case taken(at: String)
    }

    /// Why a script ended.
    public enum Ending: Hashable, Sendable {
        case done
        /// The person closed the password prompt, which is not a problem.
        case cancelled
        case taken
        case failed
    }

    /// The path of the script inside this copy of revbud.
    public let script: String

    public init(script: String) { self.script = script }

    /// Homebrew's needs no password. The other one is in the path of every Mac.
    public static let folders = ["/opt/homebrew/bin", "/usr/local/bin"]

    public static func link(in folder: String) -> String { folder + "/revbud" }

    /// The folder to install in: the first that needs no password, or else the last.
    public static func folder(of folders: [String], isWritable: (String) -> Bool) -> String? {
        folders.first(where: isWritable) ?? folders.last
    }

    /// Whether the app is somewhere it won't stay, so that a link to it would soon lead nowhere.
    /// macOS runs an app that was never moved out of the downloads from a copy of its own, which
    /// can't be written to. Neither can a disk image.
    public static func isPassing(app: String, isOnReadOnlyVolume: Bool) -> Bool {
        isOnReadOnlyVolume || app.contains("/AppTranslocation/")
    }

    /// - Parameters:
    ///   - folder: The one it would be installed in.
    ///   - folders: Every one where it may already be.
    public func standing(in folder: String, of folders: [String], found: (String) -> Found) -> Standing {
        let links = folders.map(Self.link)
        if let link = links.first(where: { found($0) == .link(to: script) }) { return .installed(at: link) }
        let link = Self.link(in: folder)
        return switch found(link) {
        case .nothing: .notInstalled
        case .link(let target) where target.hasSuffix(Self.inApp): .pointsElsewhere(at: link)
        case .link, .somethingElse: .taken(at: link)
        }
    }

    // MARK: Doing it

    /// How every link of ours ends.
    private static let inApp = "/Contents/Resources/revbud.sh"
    private static let takenStatus: Int32 = 73

    /// Looks again before it changes anything, because time passes while someone types a password.
    private static let check = """
    if [ -L "$1" ]; then
        case "$(readlink "$1")" in *\(inApp)) ;; *) exit \(takenStatus) ;; esac
    elif [ -e "$1" ]; then
        exit \(takenStatus)
    fi

    """
    /// Shell scripts that take the link and what it should point at.
    public static let install = check + #"umask 022; mkdir -p "${1%/*}" && ln -sfn "$2" "$1""#
    public static let remove = check + #"rm -f "$1""#

    /// AppleScript that runs a shell script after macOS asked for an administrator's password. It
    /// takes the words of the prompt, the script and the script's arguments, and only `quoted form`
    /// puts them in quotes.
    public static let asAdministrator = """
    on run {thePrompt, theScript, theLink, theTarget}
        do shell script "/bin/sh -c " & quoted form of theScript & " revbud " & quoted form of theLink & " " & quoted form of theTarget \
    with prompt thePrompt with administrator privileges
    end run
    """

    /// - Parameter complaint: What the script wrote as its error. AppleScript ends with the status 1
    ///   whatever happened, and puts the real one in brackets after its words.
    public static func ending(status: Int32, complaint: String) -> Ending {
        let number = complaint.trimmingCharacters(in: .whitespacesAndNewlines).wholeMatch(of: /(?s).*\((-?\d+)\)/).flatMap { Int32($0.1) }
        return switch (status, number) {
        case (0, _): .done
        case (takenStatus, _), (_, takenStatus): .taken
        case (_, -128): .cancelled
        default: .failed
        }
    }
}
