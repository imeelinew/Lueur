#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
repo_root="${script_dir:h}"
app_name="Lueur"
config="${1:-Debug}"

if [[ ! -d "$repo_root/${app_name}.xcodeproj" ]]; then
  xcodegen generate --spec "$repo_root/project.yml" --project "$repo_root"
fi

built_app=$(python3 "$script_dir/xcode-path.py" "$config")
build_number=$(git -C "$repo_root" rev-list --count HEAD 2>/dev/null || print "1")

print "Building $app_name ($config, build $build_number)..."
xcodebuild -quiet -project "$repo_root/${app_name}.xcodeproj" -scheme "$app_name" \
    -configuration "$config" -destination 'platform=macOS,arch=arm64' \
    CURRENT_PROJECT_VERSION="$build_number" build

pkill -x "$app_name" 2>/dev/null || true
sleep 0.2
print "Launching: $built_app"
/usr/bin/open "$built_app"
