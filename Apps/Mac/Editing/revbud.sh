#!/bin/sh
# Opens a pull request in revbud:
#
#   revbud                     the pull request of the branch you are on
#   revbud 123                 pull request 123 of this repository
#   revbud owner/repo#123      any other, or its link

fail() {
    echo "revbud: $1" >&2
    exit 1
}

usage() {
    sed -n '2,6s/^# \{0,1\}//p' "$self"
    exit 0
}

# Everything but letters, digits and a few signs, as %XX.
encoded() {
    printf %s "$1" | LC_ALL=C od -An -v -tx1 | tr -d ' \n' | sed 's/../%&/g'
}

# "owner/repo" from a remote's address, with "upstream" first, because that is where the pull
# requests of a fork go.
repository() {
    for remote in upstream origin; do
        address=$(git remote get-url "$remote" 2>/dev/null) || continue
        name=$(printf '%s\n' "$address" | sed -nE 's#^.*github\.com(:[0-9]+)?[:/]([^/]+/[^/]+)$#\2#p' | sed -E 's#(\.git)?/?$##')
        [ -n "$name" ] && printf '%s\n' "$name" && return
    done
    return 1
}

self=$(readlink -f "$0") || fail "can't find the app this command belongs to"
app=${self%/Contents/*}
folder=$(git rev-parse --show-toplevel 2>/dev/null)

[ $# -le 1 ] || fail "takes one pull request at a time"

case ${1-} in
-h | --help | help) usage ;;
'')
    [ -n "$folder" ] || fail "this folder isn't a Git repository. Say which pull request: revbud owner/repo#123"
    command -v gh >/dev/null || fail "finding the pull request of a branch takes GitHub's gh command. Without it, say its number: revbud 123"
    pull=$(gh pr view --json url --jq .url 2>/dev/null) || fail "gh found no pull request for this branch"
    ;;
*[!0-9#]*)
    pull=$1
    ;;
*)
    [ -n "$folder" ] || fail "this folder isn't a Git repository. Say whose pull request it is: revbud owner/repo#$1"
    name=$(repository) || fail "this repository has no remote on GitHub"
    pull="$name#${1#\#}"
    ;;
esac

# The folder only says where files are when the pull request belongs to it.
name=$(printf '%s\n' "$pull" | sed -E 's#^(https?://)?(www\.)?github\.com/##; s![/#](pull/)?[0-9]+.*$!!')
printf '%s' "$pull" | grep -Eq '^((https?://)?(www\.)?github\.com/[^/]+/[^/]+/pull/[0-9]+.*|[^/ ]+/[^/ #]+#[0-9]+)$' \
    || fail "\"$pull\" isn't a pull request. Try revbud 123 or revbud owner/repo#123"

link="revbud://open?pull=$(encoded "$pull")"
if [ -n "$folder" ] && git remote -v | grep -Eiq "[:/]$(printf %s "$name" | sed 's/[.]/\\./g')(\.git)?/?[[:space:]]"; then
    link="$link&folder=$(encoded "$folder")"
fi
open -a "$app" "$link"
