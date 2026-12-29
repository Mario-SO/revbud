import PullRequests
import Reading

extension ReadingSession {
    /// Goes to a file, and to one of its lines when asked: the closest one the diff has.
    func show(_ file: ChangedFile, atLine line: Int?, toTheRight: Bool) {
        if toTheRight { reader.split(towards: .right, showing: file.path) } else { reader.show(file.path) }

        guard let line else { return }
        let course = DiffCourse(through: [reader.pullRequest.file(at: file.path) ?? file])
        if let cursor = course.destination(of: .toLine(line), from: course.start) ?? course.start {
            reader.show(cursor)
        }
    }
}
