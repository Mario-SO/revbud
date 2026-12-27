import PullRequests
import Reading

extension ReadingSession {
    /// Goes to a file, and to one of its lines when asked: the closest one the diff has.
    func show(_ file: ChangedFile, atLine line: Int?, toTheRight: Bool) {
        if toTheRight { reader.split(towards: .right, showing: file.path) } else { reader.show(file.path) }

        let course = DiffCourse(through: [file])
        if let line, let cursor = course.destination(of: .toLine(line), from: course.start) ?? course.start {
            reader.show(cursor)
        }
    }
}
