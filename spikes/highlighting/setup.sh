set -eu
mkdir -p Grammar/include .home .tmp
curl -fsSL https://codeload.github.com/tree-sitter/tree-sitter-typescript/tar.gz/refs/tags/v0.23.2 | tar xz -C Grammar --strip-components=1 tree-sitter-typescript-0.23.2/{typescript/src,common,LICENSE}
echo 'struct TSLanguage; const struct TSLanguage *tree_sitter_typescript(void);' > Grammar/include/grammar.h
curl -fsSL https://raw.githubusercontent.com/microsoft/TypeScript/v5.9.3/src/compiler/parser.ts -o parser.ts
mkdir -p .build
curl -fsSL https://raw.githubusercontent.com/highlightjs/cdn-release/11.13.0/build/highlight.min.js -o .build/hl.js
curl -fsSL https://raw.githubusercontent.com/tree-sitter/tree-sitter-javascript/v0.25.0/queries/highlights.scm > highlights.scm
curl -fsSL https://raw.githubusercontent.com/tree-sitter/tree-sitter-typescript/v0.23.2/queries/highlights.scm >> highlights.scm
