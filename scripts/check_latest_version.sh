#!/bin/bash

set -e

# shellcheck disable=SC2145
echo "::group::Debug Information"
echo "Script started with parameters: $*"
echo "GITHUB_REPOSITORY_OWNER: ${GITHUB_REPOSITORY_OWNER:-Not set}"
echo "GITHUB_REPOSITORY: ${GITHUB_REPOSITORY:-Not set}"
echo "GITHUB_OUTPUT: ${GITHUB_OUTPUT:-Not set}"

GITHUB_OUTPUT="${GITHUB_OUTPUT:-/dev/null}"

# Normalize a version-ish string: strip leading 'v', 'V', or 'Release/',
# and rewrite pre-release markers (-rc, -beta, -alpha, -pre) to ~ so they
# sort correctly (older) against the final release.
normalize_version() {
    printf '%s' "$1" | sed -e 's/^[Rr][Ee][Ll][Ee][Aa][Ss][Ee]\///' \
                           -e 's/^v//' \
                           -e 's/^V//' \
                           -e 's/-\(rc\|beta\|alpha\|pre\)/~\1/g'
}

# Compare two versions. Prints the result on stdout:
#   equal if both versions are equal
#   newer if $1 > $2
#   older if $1 < $2
vercomp() {
    local v1 v2
    v1=$(normalize_version "$1")
    v2=$(normalize_version "$2")

    if [ -z "$v1" ] || [ -z "$v2" ]; then
        echo "equal"
        return 0
    fi

    # Prefer dpkg's version comparison when available; it handles ~ and pre.
    if command -v dpkg >/dev/null 2>&1; then
        if dpkg --compare-versions "$v1" gt "$v2"; then
            echo "newer"
        elif dpkg --compare-versions "$v1" lt "$v2"; then
            echo "older"
        else
            echo "equal"
        fi
        return 0
    fi

    # Fallback: pure numeric dot comparison.
    if [ "$v1" = "$v2" ]; then
        echo "equal"
        return 0
    fi

    local IFS=.
    local a1 a2 i
    read -r -a a1 <<< "$v1"
    read -r -a a2 <<< "$v2"

    local result=equal
    for ((i=${#a1[@]}; i<${#a2[@]}; i++)); do
        a1[i]=0
    done
    for ((i=0; i<${#a1[@]}; i++)); do
        if [ -z "${a2[i]:-}" ]; then
            a2[i]=0
        fi
        local n1="${a1[i]%%[^0-9]*}"
        local n2="${a2[i]%%[^0-9]*}"
        [ -z "$n1" ] && n1=0
        [ -z "$n2" ] && n2=0
        if ((10#${n1} > 10#${n2})); then
            result=newer
            break
        fi
        if ((10#${n1} < 10#${n2})); then
            result=older
            break
        fi
    done
    echo "$result"
    return 0
}

# Fetch the latest release tag of a GitHub repository.
# Usage: get_latest_tag <repo> <allow_not_found>
# Prints the tag on stdout. When allow_not_found is "true" and the repository
# has no releases at all (HTTP 404), prints nothing and returns success so the
# caller can treat it as the first release. Any other failure is an error.
get_latest_tag() {
    local repo="$1" allow_not_found="$2"
    local url="https://api.github.com/repos/${repo}/releases/latest"
    local -a curl_args=(-sS -L --max-time 30 -w '\n%{http_code}')

    local token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
    if [ -n "$token" ]; then
        curl_args+=(-H "Authorization: Bearer ${token}")
    fi
    curl_args+=(-H "Accept: application/vnd.github+json")

    local response status body
    if ! response=$(curl "${curl_args[@]}" "$url" 2>/dev/null); then
        echo "::error::Failed to query GitHub API for ${repo} (network error)" >&2
        return 1
    fi

    status="${response##*$'\n'}"
    body="${response%$'\n'*}"

    if [ "$status" = "404" ] && [ "$allow_not_found" = "true" ]; then
        return 0
    fi
    if [ "$status" != "200" ]; then
        echo "::error::GitHub API request for ${repo} failed with HTTP status ${status}" >&2
        return 1
    fi

    local tag
    if ! tag=$(printf '%s' "$body" | jq -er '.tag_name // empty' 2>/dev/null); then
        echo "::error::GitHub API response for ${repo} did not contain a valid tag_name" >&2
        return 1
    fi
    if [ -z "$tag" ] || [ "$tag" = "null" ]; then
        echo "::error::GitHub API response for ${repo} returned an empty tag_name" >&2
        return 1
    fi
    printf '%s' "$tag"
}

if [ -z "$1" ]; then
    echo "::error::Required parameter missing!"
    echo "Usage: $0 <remote_repo> [local_repo]"
    echo "Example: $0 HandBrake/HandBrake"
    exit 1
fi

echo "Checking for updates for repository: $1"

echo "Fetching latest release from GitHub for $1..."
remote_current_release=$(get_latest_tag "$1" false)
echo "Raw tag name from remote: ${remote_current_release}"
echo "remote_current_release=${remote_current_release}" >> "$GITHUB_OUTPUT"

remote_current_release=$(normalize_version "$remote_current_release")
echo "remote_current_release=${remote_current_release}" >> "$GITHUB_OUTPUT"
if [ -z "$remote_current_release" ]; then
    echo "::error::Failed to get remote current release!"
    exit 1
fi

local_repo="${2:-${GITHUB_REPOSITORY:-}}"
if [ -z "$local_repo" ]; then
    echo "::error::Local repository not specified and GITHUB_REPOSITORY not set!"
    exit 1
fi

echo "Fetching latest release from GitHub for ${local_repo}..."
# A missing local release (HTTP 404) is expected before the first release and
# yields an empty version instead of an error.
own_current_release=$(get_latest_tag "$local_repo" true)
echo "Raw tag name from local: ${own_current_release}"
echo "own_current_release=${own_current_release}" >> "$GITHUB_OUTPUT"

own_current_release=$(normalize_version "$own_current_release")
echo "own_current_release=${own_current_release}" >> "$GITHUB_OUTPUT"
if [ -z "$own_current_release" ]; then
    echo "::warning::Could not determine current local release!"
    echo "This might be the first release or the local package is not yet published"
fi

echo "Comparing versions:"
echo "- Remote version: ${remote_current_release}"
echo "- Local version:  ${own_current_release:-None (first release)}"

if [ -z "$own_current_release" ]; then
    echo "No local version found, treating as new release"
    op='newer'
else
    op=$(vercomp "$remote_current_release" "$own_current_release")
fi

echo "Version comparison result: ${op}"
echo "vercomp=${op}" >> "$GITHUB_OUTPUT"
echo "::endgroup::"
