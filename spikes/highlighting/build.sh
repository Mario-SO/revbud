set -eu
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH SDKROOT
export HOME="$PWD/.home" TMPDIR="$PWD/.tmp" CLANG_MODULE_CACHE_PATH="$PWD/.build/modules" SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/modules"
swift build -c release --disable-sandbox --cache-path "$PWD/.build/cache" --config-path "$PWD/.build/config" --security-path "$PWD/.build/security" "$@"
