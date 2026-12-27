import Foundation
import JavaScriptCore
import SwiftTreeSitter
import Grammar

func measure(_ name: String, _ body: () -> Int) {
    var values = [Double]()
    for i in 0...5 {
        let start = DispatchTime.now().uptimeNanoseconds
        let n = body()
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
        if i > 0 { values.append(ms) }
        print(name, i, ms, n)
    }
    print(name, "median", values.sorted()[2])
}
let source = try String(contentsOfFile:"parser.ts", encoding:.utf8)
let string = source as NSString
let lang = Language(tree_sitter_typescript())
let parser = Parser()
try parser.setLanguage(lang)
let query = try Query(language:lang, data:Data(contentsOf:URL(fileURLWithPath:"highlights.scm")))
let context = SwiftTreeSitter.Predicate.Context(textProvider:{ r,_ in string.substring(with:r) })
let starts = [0] + string.getCharactersForLines()
let visible = NSRange(location:starts[5000], length:starts[5080]-starts[5000])
measure("parse") { parser.parse(source)!.rootNode!.range.length }
let tree = parser.parse(source)!
print("parse errors",tree.rootNode!.hasError)
for (name,range) in [("80",visible),("full",NSRange(location:0,length:string.length))] {
    measure(name) {
        let cursor = query.execute(in:tree)
        cursor.setRange(range)
        var spans = [(NSRange,Int)]()
        while let match = cursor.next() {
            if match.allowed(in:context) {
                for capture in match.captures { spans.append((capture.range,capture.index)) }
            }
        }
        return spans.count
    }
}
let js = JSContext()!
js.exceptionHandler = { _,e in fatalError(e!.toString()) }
js.evaluateScript(try String(contentsOfFile:".build/hl.js",encoding:.utf8))
let highlight = js.evaluateScript("(s)=>hljs.highlight(s,{language:'typescript',ignoreIllegals:true}).value")!
measure("JSC HTML") { highlight.call(withArguments:[source])!.toString().utf8.count }

extension NSString {
    func getCharactersForLines() -> [Int] {
        var offsets = [Int]()
        for i in 0..<length where character(at:i) == 10 { offsets.append(i+1) }
        return offsets
    }
}
