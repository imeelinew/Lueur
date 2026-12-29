#!/bin/zsh
set -euo pipefail

if [[ $# -ne 2 ]]; then
    print -u2 "Usage: $0 <marketing-version> <build-number>"
    exit 64
fi

version="$1"
build="$2"

if [[ ! "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$' ]]; then
    print -u2 "Invalid marketing version (expected X.Y.Z): $version"
    exit 64
fi

if [[ ! "$build" =~ '^[1-9][0-9]*$' ]]; then
    print -u2 "Invalid build number (expected positive integer): $build"
    exit 64
fi

script_dir="${0:A:h}"
repo_root="${script_dir:h}"
project_yml="$repo_root/project.yml"

ruby -e '
  path, version, build = ARGV
  lines = File.readlines(path, chomp: false)
  in_targets = false
  in_lueur = false
  in_settings = false
  in_base = false
  marketing_count = 0
  build_count = 0

  updated = lines.map do |line|
    if line =~ /^targets:\s*$/
      in_targets = true
      in_lueur = in_settings = in_base = false
    elsif line =~ /^[^\s#]/
      in_targets = in_lueur = in_settings = in_base = false
    elsif in_targets && line =~ /^  ([A-Za-z0-9_]+):\s*$/
      in_lueur = ($1 == "Lueur")
      in_settings = in_base = false
    elsif in_lueur && line =~ /^    ([A-Za-z0-9_]+):\s*$/
      in_settings = ($1 == "settings")
      in_base = false
    elsif in_settings && line =~ /^      ([A-Za-z0-9_]+):\s*$/
      in_base = ($1 == "base")
    end

    if in_base
      if line =~ /^(\s*MARKETING_VERSION:\s*).*$/
        marketing_count += 1
        "#{$1}\"#{version}\"\n"
      elsif line =~ /^(\s*CURRENT_PROJECT_VERSION:\s*).*$/
        build_count += 1
        "#{$1}\"#{build}\"\n"
      else
        line
      end
    else
      line
    end
  end

  if marketing_count != 1 || build_count != 1
    warn "Expected 1 MARKETING_VERSION and 1 CURRENT_PROJECT_VERSION in Lueur target, found #{marketing_count} and #{build_count}"
    exit 1
  end

  File.write(path, updated.join)
' "$project_yml" "$version" "$build"

if command -v xcodegen >/dev/null 2>&1; then
    xcodegen generate --spec "$project_yml" --project "$repo_root" >/dev/null
fi

print "Lueur version set to ${version} (${build})"
