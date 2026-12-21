#!/usr/bin/env bash
# SPDX-FileCopyrightText: Cadasto B.V.
# SPDX-License-Identifier: Apache-2.0
#
# Downloads the example files of Martin Koch's "A Total Beginner's Guide to
# openEHR Clinical Knowledge Modelling" from their original location, at a
# pinned commit, and checks every file against a pinned sha256.
#
# The files are Apache-2.0 (see PROVENANCE.md) and a copy is committed under
# guide-files/, so you only need this script to confirm that the committed
# copies match the originals, or to restore them.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${REPO_ROOT}/guide-files"

GUIDE_COMMIT="17f968b0604cc6eadc5f0b79d6882110823aea2e"
RAW="https://raw.githubusercontent.com/martinkochdesign/a-total-beginners-guide-to-openehr-clinical-knowledge-modelling/${GUIDE_COMMIT}/docs"

EXAMPLES_ZIP_SHA256="4feebbc0c41f5fe418a6d0bcc6fa3d21bcc2ac14584bc2f5cac608dbd3b1d4d0"
AQL_ZIP_SHA256="b0b27cf44936fb6b8bd88f9862716ef47136c682c9fd43f5bb03209788508129"

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

fetch() {
  local url="$1" out="$2" want="${3:-}"
  echo "fetch ${url}"
  curl -fsSL --proto '=https' "${url}" -o "${out}"
  if [[ -n "${want}" ]]; then
    local got
    got="$(sha256 "${out}")"
    if [[ "${got}" != "${want}" ]]; then
      echo "sha256 mismatch for ${url}: expected ${want}, got ${got}" >&2
      exit 1
    fi
  fi
}

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

mkdir -p "${DEST}/example-files" "${DEST}/aql-compositions" "${DEST}/postman"

fetch "${RAW}/A_total_beginners_guide_Example_files.zip" "${WORK}/examples.zip" "${EXAMPLES_ZIP_SHA256}"
fetch "${RAW}/A_beginners_guide_compositions_for_AQL.zip" "${WORK}/aql.zip" "${AQL_ZIP_SHA256}"

unzip -q -j -o "${WORK}/examples.zip" '*.opt' -d "${DEST}/example-files"
unzip -q -j -o "${WORK}/aql.zip" '*.json' -d "${DEST}/aql-compositions"

for name in Customer_Review_v0 Online_Customer_Order_v0 Kitchen_And_Delivery_Tracker_v0; do
  fetch "${RAW}/${name}_COMPOSITION_EXAMPLE.json" "${DEST}/example-files/${name}_COMPOSITION_EXAMPLE.json"
done
fetch "${RAW}/Beginner_Postman_examples.postman_collection.json" \
  "${DEST}/postman/Beginner_Postman_examples.postman_collection.json"

echo "check every file against guide-files/SHA256SUMS"
failed=0
while read -r want file; do
  got="$(sha256 "${DEST}/${file}")"
  if [[ "${got}" == "${want}" ]]; then
    echo "  ok      ${file}"
  else
    echo "  FAILED  ${file}" >&2
    failed=1
  fi
done <"${DEST}/SHA256SUMS"
exit "${failed}"
