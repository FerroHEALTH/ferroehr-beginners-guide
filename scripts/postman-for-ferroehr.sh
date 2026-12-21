#!/usr/bin/env bash
# SPDX-FileCopyrightText: Cadasto B.V.
# SPDX-License-Identifier: Apache-2.0
#
# Writes a copy of the guide's Postman collection that targets FerroEHR:
# every URL starts with {{baseUrl}} (set by an environment under postman/),
# the collection uses Basic auth with {{username}} and {{password}}, and the
# "Send OPT template" body gets the <value/> on each ordinal symbol that the
# OPT 1.4 schema requires. The guide's own file stays unchanged.
#
# Output: build/postman/Beginner_Postman_examples.ferroehr.postman_collection.json
# Requires jq (1.6 or later) and perl.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${REPO_ROOT}/guide-files/postman/Beginner_Postman_examples.postman_collection.json"
OUT_DIR="${REPO_ROOT}/build/postman"
OUT="${OUT_DIR}/Beginner_Postman_examples.ferroehr.postman_collection.json"

mkdir -p "${OUT_DIR}"

jq '
  .info.name = "Beginner Postman examples (FerroEHR)"
  | del(.info._postman_id)
  | .auth = {
      type: "basic",
      basic: [
        {key: "username", value: "{{username}}", type: "string"},
        {key: "password", value: "{{password}}", type: "string"}
      ]
    }
  | .item |= map(
      .request.url |= (
        .raw |= sub("^https://sandkiste\\.ehrbase\\.org/ehrbase/rest"; "{{baseUrl}}")
        | .host = ["{{baseUrl}}"]
        | del(.protocol)
        | .path |= .[2:]
      )
    )
' "${SRC}" |
  perl -0pe 's/<symbol>((?:\\n|\\t|\\r|\s)*)<defining_code>/<symbol>$1<value\/>$1<defining_code>/g' >"${OUT}"

jq empty "${OUT}"
echo "wrote ${OUT}"
