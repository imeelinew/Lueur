#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
repo_root="${script_dir:h}"
app_name="Lueur"
config="${1:-Release}"
installed_app="/Applications/${app_name}.app"

if [[ ! -d "$repo_root/${app_name}.xcodeproj" || "$repo_root/project.yml" -nt "$repo_root/${app_name}.xcodeproj/project.pbxproj" ]]; then
    print "Generating ${app_name}.xcodeproj from project.yml..."
    xcodegen generate --spec "$repo_root/project.yml" --project "$repo_root"
fi

built_app=$(python3 "$script_dir/xcode-path.py" "$config")
build_number=$(git -C "$repo_root" rev-list --count HEAD 2>/dev/null || print "1")

print "Building ${app_name} (${config}, build ${build_number})..."
xcodebuild -quiet -project "$repo_root/${app_name}.xcodeproj" -scheme "$app_name" \
    -configuration "$config" -destination 'generic/platform=macOS' \
    CURRENT_PROJECT_VERSION="$build_number" build

stage_dir=$(mktemp -d "/Applications/.${app_name}-install.XXXXXX")
trap 'rm -rf "$stage_dir"' EXIT

/usr/bin/ditto "$built_app" "$stage_dir/${app_name}.app"
/usr/bin/codesign --verify --all-architectures --deep --strict "$stage_dir/${app_name}.app"

pkill -x "$app_name" 2>/dev/null || true
sleep 0.2

[[ -e "$installed_app" ]] && mv "$installed_app" "$stage_dir/Previous.app"
mv "$stage_dir/${app_name}.app" "$installed_app"
/usr/bin/codesign --verify --all-architectures --deep --strict "$installed_app"

print "Installed: $installed_app"
/usr/bin/open "$installed_app"
