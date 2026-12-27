// swift-tools-version: 6.4
import PackageDescription
let package = Package(name: "Bench", platforms: [.macOS("27.0"), .iOS("27.0")], dependencies: [
 .package(url:"https://github.com/tree-sitter/swift-tree-sitter",exact:"0.10.0"),
 .package(url:"https://github.com/tree-sitter/tree-sitter",exact:"0.25.10"),
 .package(url:"https://github.com/appstefan/HighlightSwift",exact:"1.2.0")
],targets:[
 .executableTarget(name:"Layout"),
 .target(name:"Grammar",path:"Grammar",sources:["typescript/src/parser.c","typescript/src/scanner.c"],publicHeadersPath:"include",cSettings:[.headerSearchPath("typescript/src")]),
 .executableTarget(name:"Bench", dependencies:["Grammar",.product(name:"SwiftTreeSitter",package:"swift-tree-sitter"),"HighlightSwift"])
])
