import Appearance

/// What highlight.js calls the pieces of code it finds, and the role each one has here.
enum Scope {
    /// `nil` is code that goes back to plain inside something that has a role, such as `${name}`
    /// in a string. A scope that is missing keeps the role of the code around it. Two scopes are
    /// one inside the other.
    static let roles: [String: SyntaxRole?] = [
        "comment": .comment,
        "quote": .comment,

        "string": .string,
        "regexp": .string,
        "code": .string,
        "link": .string,
        "char.escape": .constant,
        "subst": nil,

        "number": .number,

        "keyword": .keyword,
        "variable.language": .keyword,
        "selector-pseudo": .keyword,

        "operator": .operator,

        "type": .type,
        "title.class": .type,
        "class title": .type,
        "language:csharp title": .type,
        "built_in.type": .type,
        "selector-class": .type,

        "title": .function,
        "built_in": .function,
        "name": .function,
        "section": .function,

        "meta": .macro,
        "built_in.macro": .macro,
        "template-tag": .macro,
        "template-variable": .macro,

        "tag name": .tag,
        "selector-tag": .tag,

        "tag attr": .attribute,
        "selector-attr": .attribute,

        "attr": .property,
        "attribute": .property,
        "property": .property,

        "literal": .constant,
        "literal keyword": .constant,
        "symbol": .constant,
        "variable.constant": .constant,
        "selector-id": .constant,
        "variable": nil,

        "punctuation": .punctuation,
        "bullet": .punctuation,
        "tag": .punctuation,
    ]
}
