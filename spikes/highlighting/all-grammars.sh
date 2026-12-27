set -eu
export HOME="$PWD/.home" TMPDIR="$PWD/.tmp"
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH SDKROOT
mkdir -p .build/swift-src
curl -fsSL https://github.com/alex-pinkus/tree-sitter-swift/releases/download/0.7.3/tree-sitter-swift.tar.gz -o .build/swift.tar.gz
echo 'c595b41459b0816f246ec27f60e08392ff453135e12ef47a1852ed37fe6705fe  .build/swift.tar.gz' | shasum -a 256 -c -
tar xzf .build/swift.tar.gz -C .build/swift-src src queries LICENSE
for f in .build/swift-src/src/{parser,scanner}.c; do
 xcrun --sdk iphoneos clang -target arm64-apple-ios27.0 -Os -I.build/swift-src/src -c "$f" -o "$f.o"
done
wc -c .build/swift-src/src/*.o
xargs -P 3 -n2 bash size.sh < pins
bash check.sh
