import Appearance
import Foundation
import JavaScriptCore

/// highlight.js, loaded and ready to read code.
///
/// It is meant to write HTML. Here only the tree it builds first is used, and what comes back
/// is one flat list of numbers, because everything handed from JavaScript to Swift is copied.
/// The HTML is never written.
final class Script {
    private let context: JSContext
    private let read: JSValue?
    /// The languages asked for so far, and whether highlight.js knows them.
    private var known: [String: Bool] = [:]

    init() {
        context = JSContext()
        context.evaluateScript(Self.source("highlight.min"))
        read = context.evaluateScript(Self.reader)?.call(withArguments: [Scope.roles.mapValues(Self.number)])
    }

    /// The roles found in the code, in order and never overlapping, or nothing if the script
    /// could not read it.
    func spans(in code: String, as language: String) -> [SyntaxHighlights.Span] {
        guard load(language) else { return [] }

        return autoreleasepool {
            guard let answer = read?.call(withArguments: [code, language]), answer.isObject else { return [] }
            let numbers = numbers(in: answer)

            return stride(from: 0, to: numbers.count, by: 3).map { index in
                let role = SyntaxRole.allCases[Int(numbers[index + 2])]
                return SyntaxHighlights.Span(Int(numbers[index])..<Int(numbers[index + 1]), role)
            }
        }
    }

    /// Copies them in one piece. An ordinary list would come over as one object for each number.
    private func numbers(in answer: JSValue) -> [Int32] {
        // The bytes belong to JavaScript, and are only there as long as the answer is.
        withExtendedLifetime(answer) {
            let (context, list) = (context.jsGlobalContextRef, answer.jsValueRef)
            guard let bytes = JSObjectGetTypedArrayBytesPtr(context, list, nil) else { return [] }

            let count = JSObjectGetTypedArrayLength(context, list, nil)
            return Array(UnsafeBufferPointer(start: bytes.assumingMemoryBound(to: Int32.self), count: count))
        }
    }

    /// The common languages are part of highlight.js. The others are read when first needed.
    private func load(_ language: String) -> Bool {
        if let isKnown = known[language] { return isKnown }
        if !isLoaded(language) { context.evaluateScript(Self.source("languages/\(language).min")) }

        let isKnown = isLoaded(language)
        known[language] = isKnown
        return isKnown
    }

    private func isLoaded(_ language: String) -> Bool {
        context.objectForKeyedSubscript("hljs")?.invokeMethod("getLanguage", withArguments: [language])?.isObject == true
    }

    private static func source(_ name: String) -> String? {
        Bundle.module
            .url(forResource: name, withExtension: "js", subdirectory: "HighlightJS")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    /// JavaScript knows a role by its place in the list, and code without one as -1.
    private static func number(of role: SyntaxRole?) -> Int {
        role.flatMap(SyntaxRole.allCases.firstIndex) ?? -1
    }

    /// Takes the numbers of the roles, and gives back the function that reads code.
    ///
    /// A scope is looked up together with the one around it, then alone, then without its last
    /// part: "title.function.invoke", "title.function", "title". One that is not in the table
    /// says nothing new, so its text keeps the role of the code around it.
    private static let reader = #"""
        (roles) => {
          const type = /^([A-Z]\w*[a-z]\w*|any|bool|boolean|byte|bytes|char|decimal|double|dynamic|float|int|long|never|nint|nuint|num|number|object|sbyte|short|str|string|symbol|uint|ulong|unknown|ushort|void)$/;

          const precise = (scope, text, around) => {
            if (scope === "built_in" && type.test(text)) return "built_in.type";
            if (scope === "built_in" && text.endsWith("!")) return "built_in.macro";
            // <a onClick={…}>: highlight.js takes the braces for an attribute without quotes.
            if (scope === "string" && around === "tag" && text.startsWith("{")) return "subst";
            return scope;
          };

          const roleOf = (node, around, inherited) => {
            let scope = precise(node.scope, String(node.children[0]), around);
            if (scope.startsWith("language:")) return -1;

            const together = roles[around + " " + scope];
            if (together !== undefined) return together;

            while (scope) {
              if (roles[scope] !== undefined) return roles[scope];
              scope = scope.substring(0, scope.lastIndexOf("."));
            }
            return inherited;
          };

          const Tree = hljs.highlightAuto("", [])._emitter.constructor;
          hljs.configure({ __emitter: class extends Tree { toHTML() { return ""; } } });

          return (code, language) => {
            const result = hljs.highlight(code, { language, ignoreIllegals: true });
            if (result.errorRaised) throw result.errorRaised;

            const spans = [];
            let start = 0;

            const visit = (node, scope, role) => {
              for (const child of node.children) {
                if (typeof child !== "string") {
                  visit(child, child.scope, roleOf(child, scope, role));
                  continue;
                }
                const end = start + child.length;
                if (role >= 0) {
                  const last = spans.length - 3;
                  if (spans[last + 1] === start && spans[last + 2] === role) spans[last + 1] = end;
                  else spans.push(start, end, role);
                }
                start = end;
              }
            };

            visit(result._emitter.rootNode, "language:" + language, -1);
            return Int32Array.from(spans);
          };
        }
        """#
}
