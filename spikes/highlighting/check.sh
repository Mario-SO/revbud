set -eu
unset CPATH LIBRARY_PATH
lib=.build/checkouts/tree-sitter/lib
clang -I$lib/include -I$lib/src $lib/src/lib.c check.c -o .build/check
for path in .build/swift-src .build/sizes/tree-sitter-*; do
 for file in "$path"/src/parser.c "$path"/{tsx,typescript,tree-sitter-markdown,tree-sitter-markdown-inline}/src/parser.c; do
 test -f "$file" || continue
 dir=${file%/src/*}
 sym=$(grep -E 'TS_PUBLIC const TSLanguage \*tree_sitter_|extern const TSLanguage \*tree_sitter_' "$file" | head -1 | sed 's/.*\*//;s/(.*//')
 test -n "$sym" || sym=$(grep 'const TSLanguage \*tree_sitter_' "$file" | tail -1 | sed 's/.*\*//;s/(.*//')
 clang -dynamiclib -I"$dir/src" "$dir"/src/*.c -o "$dir/lang.dylib"
 q="$dir/queries/highlights.scm"
 case "$sym" in
 tree_sitter_typescript) q=highlights.scm;;
 tree_sitter_tsx) cat highlights.scm .build/sizes/tree-sitter-javascript/queries/highlights-jsx.scm > .build/tsx.scm; q=.build/tsx.scm;;
 tree_sitter_cpp) cat .build/sizes/tree-sitter-c/queries/highlights.scm "$q" >.build/cpp.scm; q=.build/cpp.scm;;
 tree_sitter_kotlin) echo '(identifier) @variable' >.build/kotlin.scm; q=.build/kotlin.scm;;
 esac
 .build/check "$dir/lang.dylib" "$sym" <"$q" || true
 done
done
