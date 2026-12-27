set -eu
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH SDKROOT
r=$1; v=$2
d=".build/sizes/${r##*/}"
mkdir -p "$d"
test -f "$d/Package.swift" || curl -fsSL "https://codeload.github.com/$r/tar.gz/refs/tags/$v" | tar xz -C "$d" --strip-components=1
cd "$d"
for f in src/parser.c typescript/src/parser.c tsx/src/parser.c tree-sitter-markdown*/src/parser.c; do
 test -f "$f" || continue
 p=$(dirname "$f")
 for c in "$f" "$p"/scanner.c; do
 test -f "$c" || continue
 xcrun --sdk iphoneos clang -target arm64-apple-ios27.0 -Os -I"$p" -c "$c" -o "$c.o"
 done
 echo "$r $v $f $(grep -m1 '#define LANGUAGE_VERSION' "$f") $(cat "$p"/*.c.o | wc -c)"
done
