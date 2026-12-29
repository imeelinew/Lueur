#!/bin/zsh
set -euo pipefail
umask 077

if [[ $# -ne 2 ]]; then
    print -u2 "Usage: $0 <marketing-version> <build-number>"
    exit 64
fi

version="$1"
build="$2"
tag="v${version}"
script_dir="${0:A:h}"
repo_root="${script_dir:h}"
github_repo="${LUEUR_GITHUB_REPOSITORY:-imeelinew/Lueur}"
team_id="${LUEUR_TEAM_ID:-5Q5QT76MJU}"
work_dir=$(mktemp -d /tmp/lueur-release.XXXXXX)
trap 'rm -rf "$work_dir"' EXIT

cd "$repo_root"

for required_command in git gh xcodebuild xcodegen security codesign ditto ruby; do
    command -v "$required_command" >/dev/null || {
        print -u2 "Missing command: $required_command"
        exit 69
    }
done

[[ "$(git branch --show-current)" == "main" ]] || {
    print -u2 "Release must run from main"
    exit 65
}
[[ -z "$(git status --porcelain)" ]] || {
    print -u2 "Commit or discard local changes before releasing"
    exit 65
}
gh auth status >/dev/null
if git rev-parse -q --verify "refs/tags/${tag}" >/dev/null; then
    print -u2 "Git tag already exists locally: $tag"
    exit 65
fi
if [[ -n "$(git ls-remote --tags origin "refs/tags/${tag}")" ]]; then
    print -u2 "Git tag already exists on origin: $tag"
    exit 65
fi
if gh release view "$tag" --repo "$github_repo" >/dev/null 2>&1; then
    print -u2 "Release already exists: $tag"
    exit 65
fi

signing_identities=$(security find-identity -v -p codesigning)
[[ "$signing_identities" == *'Apple Development:'* ]] || {
    print -u2 "No Apple Development certificate found in the login Keychain"
    exit 66
}

"$script_dir/set-version.sh" "$version" "$build"
git add project.yml
if ! git diff --cached --quiet; then
    git commit -m "Release $tag"
fi

archive_path="$work_dir/Lueur.xcarchive"
derived_data="$work_dir/DerivedData"
xcodebuild archive \
    -project Lueur.xcodeproj \
    -scheme Lueur \
    -configuration Release \
    -archivePath "$archive_path" \
    -derivedDataPath "$derived_data" \
    -destination 'generic/platform=macOS' \
    DEVELOPMENT_TEAM="$team_id" \
    CODE_SIGN_IDENTITY='Apple Development' \
    MARKETING_VERSION="$version" \
    CURRENT_PROJECT_VERSION="$build" \
    LUEUR_SKIP_GIT_BUILD_VERSION=1

app_path="$archive_path/Products/Applications/Lueur.app"
[[ -d "$app_path" ]] || {
    print -u2 "Archived app not found"
    exit 70
}
codesign --verify --deep --strict --verbose=2 "$app_path"

archive_file="$work_dir/Lueur-${version}.zip"
ditto -c -k --sequesterRsrc --keepParent "$app_path" "$archive_file"

git fetch origin main
git merge-base --is-ancestor origin/main HEAD || {
    print -u2 "Local main does not contain origin/main; integrate remote changes first"
    exit 65
}
git tag -a "$tag" -m "Release $tag"
git push origin HEAD:main "refs/tags/${tag}"

# Intentionally blank release description. Never add --generate-notes or a notes file.
gh release create "$tag" \
    "$archive_file" \
    --repo "$github_repo" \
    --target "$(git rev-parse HEAD)" \
    --title "$tag" \
    --notes '' \
    --latest

print "Published $tag with an empty description"
print "GitHub Actions will sign the archive and publish the Sparkle appcast"
