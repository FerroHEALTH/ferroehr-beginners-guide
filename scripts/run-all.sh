#!/usr/bin/env bash
# SPDX-FileCopyrightText: Cadasto B.V.
# SPDX-License-Identifier: Apache-2.0
#
# Runs Part 3 (chapters 7 to 10) of Martin Koch's "A Total Beginner's Guide to
# openEHR Clinical Knowledge Modelling" against FerroEHR with curl:
# status, templates, EHR, compositions, and the four AQL queries of 10.2.
#
#   BASE_URL   server root            (default http://localhost:8080)
#   REST_PATH  path of the REST API   (default /ferroehr/rest)
#   CDR_USER   Basic auth user        (default ferroehr)
#   CDR_PASS   Basic auth password    (default ferroehr)
#
# Requires bash, curl, jq (1.6 or later) and perl.

set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
REST_PATH="${REST_PATH:-/ferroehr/rest}"
CDR_USER="${CDR_USER:-ferroehr}"
CDR_PASS="${CDR_PASS:-ferroehr}"

REST="${BASE_URL%/}${REST_PATH}"
API="${REST}/openehr/v1"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GUIDE="${REPO_ROOT}/guide-files"
QUERIES="${REPO_ROOT}/queries"
BUILD="${REPO_ROOT}/build"

# The ehr_id the guide uses in its AQL examples.
GUIDE_EHR_ID="7fab0168-e79f-456f-b271-02050dabaa43"

TEMPLATES=(Online_Customer_Order_v0 Kitchen_And_Delivery_Tracker_v0 Customer_Review_v0)

rm -rf "${BUILD}"
mkdir -p "${BUILD}/opt" "${BUILD}/compositions" "${BUILD}/queries" "${BUILD}/responses"

BODY="${BUILD}/responses/last-body"
HEADERS="${BUILD}/responses/last-headers"

step() {
  printf '\n==> %s\n' "$*"
}

# call <expected statuses, comma separated> <curl arguments...>
# Prints the status, keeps the body in $BODY and the headers in $HEADERS.
call() {
  local expected="$1"
  shift
  local status
  status="$(curl -sS -u "${CDR_USER}:${CDR_PASS}" -D "${HEADERS}" -o "${BODY}" -w '%{http_code}' "$@")"
  echo "    HTTP ${status}"
  if [[ ",${expected}," != *",${status},"* ]]; then
    echo "    expected HTTP ${expected}; response body:" >&2
    cat "${BODY}" >&2
    echo >&2
    exit 1
  fi
  LAST_STATUS="${status}"
}

header() {
  grep -i "^$1:" "${HEADERS}" | head -n 1 | cut -d' ' -f2- | tr -d '\r'
}

# The version id in an ETag, without the weak marker and the quotes.
etag_version() {
  header etag | sed -e 's/^W\///' -e 's/"//g'
}

# Fix 1: the OPT 1.4 schema requires <value> on an ordinal <symbol>
# (OpenehrProfile.xsd, C_DV_ORDINAL.list is a DV_ORDINAL whose symbol is a
# DV_CODED_TEXT with a mandatory value). The guide's OPTs omit it.
fix_opt() {
  perl -0pe 's/<symbol>(\s*)<defining_code>/<symbol>$1<value\/>$1<defining_code>/g' "$1" >"$2"
}

# Fix 2: an ordinal symbol is a code phrase from the template's local
# terminology (local::at0003); the guide's compositions write external::at0003.
fix_composition() {
  jq 'walk(if type == "object" and ._type == "DV_ORDINAL"
             and .symbol.defining_code.terminology_id.value == "external"
           then .symbol.defining_code.terminology_id.value = "local"
           else . end)' "$1" >"$2"
}

commit_composition() {
  local ehr_id="$1" file="$2"
  call 201 -X POST "${API}/ehr/${ehr_id}/composition" \
    -H 'Content-Type: application/json' \
    -H 'Prefer: return=minimal' \
    --data-binary @"${file}"
  COMMITTED_VERSION="$(etag_version)"
  echo "    version ${COMMITTED_VERSION}"
}

echo "FerroEHR at ${REST}"

step "7. Server status: GET ${REST}/status"
call 200 "${REST}/status"
jq -c . "${BODY}" | sed 's/^/    /'

step "8.1 List the templates: GET ${API}/definition/template/adl1.4"
call 200 "${API}/definition/template/adl1.4"
echo "    $(jq 'length' "${BODY}") templates on the server"

step "8.2 Upload the three operational templates"
for t in "${TEMPLATES[@]}"; do
  fix_opt "${GUIDE}/example-files/${t}.opt" "${BUILD}/opt/${t}.opt"
  echo "  ${t}"
  call 201,409 -X POST "${API}/definition/template/adl1.4" \
    -H 'Content-Type: application/xml' \
    -H 'Prefer: return=minimal' \
    --data-binary @"${BUILD}/opt/${t}.opt"
  if [[ "${LAST_STATUS}" == 409 ]]; then
    echo "    already on the server"
  fi
done

step "8.3 Read one template back as XML"
call 200 -H 'Accept: application/xml' "${API}/definition/template/adl1.4/Customer_Review_v0"
echo "    $(wc -c <"${BODY}" | tr -d ' ') bytes of OPT XML"

step "9.1 Ask the server for an example composition"
call 200 "${API}/definition/template/adl1.4/Customer_Review_v0/example?format=JSON"
echo "    $(jq -r '._type + " " + .name.value' "${BODY}")"

step "9.2 Create an EHR"
call 201 -X POST "${API}/ehr" -H 'Prefer: return=representation'
EHR_ID="$(jq -r '.ehr_id.value' "${BODY}")"
echo "    ehr_id ${EHR_ID}"

step "9.4 Commit the three example compositions"
for t in Customer_Review_v0 Online_Customer_Order_v0 Kitchen_And_Delivery_Tracker_v0; do
  fix_composition "${GUIDE}/example-files/${t}_COMPOSITION_EXAMPLE.json" "${BUILD}/compositions/${t}.json"
  echo "  ${t}"
  commit_composition "${EHR_ID}" "${BUILD}/compositions/${t}.json"
  if [[ "${t}" == Customer_Review_v0 ]]; then
    REVIEW_VERSION="${COMMITTED_VERSION}"
  fi
done
REVIEW_UID="${REVIEW_VERSION%%::*}"

step "9.5 Read the review back by its id"
call 200 "${API}/ehr/${EHR_ID}/composition/${REVIEW_UID}"
echo "    uid $(jq -r '.uid.value' "${BODY}")"

step "9.6 Update the review (If-Match: ${REVIEW_VERSION})"
jq '(.. | objects | select(._type == "DV_COUNT") | .magnitude) |= 4' \
  "${BUILD}/compositions/Customer_Review_v0.json" >"${BUILD}/compositions/Customer_Review_v0.updated.json"
call 200 -X PUT "${API}/ehr/${EHR_ID}/composition/${REVIEW_UID}" \
  -H 'Content-Type: application/json' \
  -H 'Prefer: return=representation' \
  -H "If-Match: ${REVIEW_VERSION}" \
  --data-binary @"${BUILD}/compositions/Customer_Review_v0.updated.json"
echo "    uid $(jq -r '.uid.value' "${BODY}")"

step "10.2 Create the customer's EHR and commit the sample orders"
call 201 -X POST "${API}/ehr" -H 'Prefer: return=representation'
CUSTOMER_EHR_ID="$(jq -r '.ehr_id.value' "${BODY}")"
echo "    ehr_id ${CUSTOMER_EHR_ID}"

# The tracker and review files name each order by the uid the order received
# on the guide author's server. A server assigns its own uid on commit, so the
# order ids are replaced with the uids this server returned.
declare -a ORDER_LINKS=()
for n in 1 2 3; do
  original_order_id="$(grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' \
    "${GUIDE}/aql-compositions/ORDER${n}_Kitchen_And_Delivery_Tracker_v0.json" | head -n 1)"
  for t in Online_Customer_Order_v0 Kitchen_And_Delivery_Tracker_v0 Customer_Review_v0; do
    src="${GUIDE}/aql-compositions/ORDER${n}_${t}.json"
    [[ -f "${src}" ]] || continue
    out="${BUILD}/compositions/ORDER${n}_${t}.json"
    fix_composition "${src}" "${out}.tmp"
    if [[ "${t}" == Online_Customer_Order_v0 ]]; then
      mv "${out}.tmp" "${out}"
    else
      sed "s/${original_order_id}/${ORDER_UID}/g" "${out}.tmp" >"${out}"
      rm "${out}.tmp"
    fi
    echo "  order ${n}: ${t}"
    commit_composition "${CUSTOMER_EHR_ID}" "${out}"
    if [[ "${t}" == Online_Customer_Order_v0 ]]; then
      ORDER_UID="${COMMITTED_VERSION%%::*}"
      ORDER_LINKS+=("order ${n}: guide id ${original_order_id} is ${ORDER_UID} here")
    fi
  done
done
printf '    %s\n' "${ORDER_LINKS[@]}"

run_query() {
  local name="$1" file="${QUERIES}/$1.json"
  # The guide's queries name its own ehr_id; point them at the customer's EHR.
  jq --arg id "${CUSTOMER_EHR_ID}" --arg guide "${GUIDE_EHR_ID}" \
    '.q |= gsub($guide; $id)
     | if .query_parameters.ehr_id then .query_parameters.ehr_id = $id else . end' \
    "${file}" >"${BUILD}/queries/${name}.json"
  call 200 -X POST "${API}/query/aql" \
    -H 'Content-Type: application/json' \
    --data-binary @"${BUILD}/queries/${name}.json"
  jq -r '"    columns: " + ([.columns[].name] | join(", ")),
         (.rows[] | "    " + (map(tostring) | join(" | ")))' "${BODY}"
}

step "AQL 1: list all orders for the customer"
run_query aql1-list-orders

step "AQL 2: order preparation status"
run_query aql2-order-status

step "AQL 3, query 1: pizza name per order"
run_query aql3-query1-pizza-names

step "AQL 3, query 2: rating per order"
run_query aql3-query2-ratings

printf '\nDone. EHRs created: %s (examples) and %s (AQL sample orders).\n' "${EHR_ID}" "${CUSTOMER_EHR_ID}"
