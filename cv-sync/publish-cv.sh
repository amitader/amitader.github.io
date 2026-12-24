#!/usr/bin/env bash
# Publish the synced CV PDF to the website repo if it differs from the one there.
# Commits through the GitHub API, so it never touches a local checkout.
set -euo pipefail

SRC="${CV_SRC:-$HOME/resumes/Threat Detection Engineer/Amit Adler CV.pdf}"
API="repos/amitader/amitader.github.io/contents/files/Amit%20Adler%20CV.pdf"
BRANCH=master
GH="${GH:-$HOME/.local/bin/gh}"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Work on a snapshot, so a sync landing mid-run can't change the file under us.
cp -- "$SRC" "$tmp/cv.pdf"

# Never replace the live CV with a broken or unrelated file.
if ! pdftotext "$tmp/cv.pdf" - | grep -i "amit adler" >/dev/null; then
  echo "Refusing to publish: not a readable CV PDF: $SRC" >&2
  exit 1
fi

local_sha=$(git hash-object --no-filters "$tmp/cv.pdf")
remote_sha=$("$GH" api "$API?ref=$BRANCH" --jq .sha)
if [[ "$local_sha" == "$remote_sha" ]]; then
  echo "CV already up to date"
  exit 0
fi

base64 -w0 "$tmp/cv.pdf" > "$tmp/cv.b64"
jq -n --rawfile content "$tmp/cv.b64" --arg sha "$remote_sha" --arg branch "$BRANCH" \
  '{message: "Update CV", content: $content, sha: $sha, branch: $branch}' > "$tmp/body.json"
"$GH" api -X PUT "$API" --input "$tmp/body.json" --jq '"Published CV: " + .commit.sha'
