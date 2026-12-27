#if os(macOS)
import AppKit
import SwiftUI
import CoreText
var seen = Set<Int>()
let n = 5000
let rect = CGRect(x:0,y:0,width:900,height:n*20)
let rows: [NSAttributedString] = (0..<n).map { i in
    let row = NSMutableAttributedString(string:"let value\(i) = calculate(input) // changed",attributes:[.font:NSFont.monospacedSystemFont(ofSize:13,weight:.regular)])
    row.addAttribute(.foregroundColor,value:NSColor.systemPurple,range:NSRange(location:0,length:3))
    row.addAttribute(.foregroundColor,value:NSColor.systemBlue,range:(row.string as NSString).range(of:"calculate"))
    return row
}
struct Probe: Layout {
    let i:Int
    func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }
    func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) {
        MainActor.assumeIsolated { _ = seen.insert(i) }
        subviews[0].place(at:bounds.origin,proposal:proposal)
    }
}
struct Stack: View {
    let values:[AttributedString]
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:0) {
                ForEach(0..<values.count,id:\.self) { i in
                    Probe(i:i) { Text(values[i]).lineLimit(1) }.frame(height:20)
                }
            }
        }.frame(width:rect.width,height:rect.height)
    }
}
class Cell:NSView {
    var line:CTLine?
    var index = -1
    override func layout() { super.layout(); seen.insert(index) }
    override func draw(_ dirtyRect:NSRect) {
        if let line { CTLineDraw(line, NSGraphicsContext.current!.cgContext) }
    }
}
class Delegate:NSObject,NSTableViewDelegate,NSTableViewDataSource {
    func numberOfRows(in tableView:NSTableView)->Int { n }
    func tableView(_ tableView:NSTableView,viewFor tableColumn:NSTableColumn?,row:Int)->NSView? {
        let v = Cell(frame:CGRect(x:0,y:0,width:900,height:20))
        v.line = CTLineCreateWithAttributedString(rows[row])
        _ = CTLineGetTypographicBounds(v.line!,nil,nil,nil)
        v.index = row
        v.needsLayout = true
        return v
    }
}
_ = NSApplication.shared
let values = rows.map { try! AttributedString($0,including:\.appKit) }
let delegate = Delegate()
for i in 0..<4 {
    for mode in (i%2 == 0 ? ["table","stack"] : ["stack","table"]) {
        autoreleasepool {
            seen.removeAll()
            let t = DispatchTime.now().uptimeNanoseconds
            let view:NSView
            if mode == "table" {
                let table = NSTableView(frame:rect)
                table.headerView=nil
                table.intercellSpacing = .zero
                table.rowHeight=20
                table.rowSizeStyle = .custom
                let column = NSTableColumn(identifier:.init("code"))
                column.width=900
                table.addTableColumn(column)
                table.delegate=delegate
                table.dataSource=delegate
                table.reloadData()
                view=table
            } else {
                view=NSHostingView(rootView:Stack(values:values))
                view.frame=rect
            }
            view.layoutSubtreeIfNeeded()
            print(mode,seen.count,Double(DispatchTime.now().uptimeNanoseconds-t)/1e6)
        }
    }
}
#endif
