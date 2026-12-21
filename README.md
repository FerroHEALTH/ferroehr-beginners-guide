<!--
SPDX-FileCopyrightText: Cadasto B.V.
SPDX-License-Identifier: Apache-2.0
-->

# Run the Beginner's Guide on FerroEHR

This repository is a companion to Part 3 of
[A Total Beginner's Guide to openEHR Clinical Knowledge Modelling](https://martinkochdesign.github.io/a-total-beginners-guide-to-openehr-clinical-knowledge-modelling/)
by Martin Koch (CatSalut, Servei Català de la Salut), which is listed on
[openEHR Campus](https://openehr.org/openehr-campus/). Part 3 (chapters 7 to
10) stores and queries the guide's pizza-delivery example on a Clinical Data
Repository (CDR) over the openEHR REST API. The guide uses the EHRbase public
sandbox for this. Here you run the same steps, with the guide's own templates,
compositions and AQL queries, on [FerroEHR](https://ferroehr.eu).

FerroEHR is an independent openEHR CDR written in Rust by Cadasto B.V. It is
not affiliated with or endorsed by EHRbase, vitagroup or the openEHR
Foundation.

Read the guide first. This repository does not repeat its explanations; it
gives you the files and the commands to follow chapters 7 to 10 on FerroEHR.

## What you need

- Docker with Docker Compose 2.23.1 or later, to run FerroEHR on your machine.
- `curl`, `jq` 1.6 or later, `perl` and `bash`, for the scripts.
- Optional: Postman, if you want to follow the guide's Postman collection.

## Start FerroEHR

The examples are tested on FerroEHR 6.0.0-rc11. Download the quickstart
attached to that release and start it:

```sh
curl -fsSLO https://github.com/FerroHEALTH/FerroEHR/releases/download/v6.0.0-rc11/docker-compose.yml
docker compose up --wait
```

The REST API is then at `http://localhost:8080/ferroehr/rest/openehr/v1`, with
Basic auth user `ferroehr` and password `ferroehr`. These are development
credentials for your own machine only.

### No install: the public sandbox

You can also use the public sandbox at `https://sandbox.ferroehr.eu`, with the
same user and password. It runs FerroEHR 6.0.0-rc11. Everyone shares it and it
is wiped every night. Use synthetic data only and never real patient data.

## Run the whole flow

```sh
git clone https://github.com/FerroHEALTH/ferroehr-beginners-guide.git
cd ferroehr-beginners-guide
./scripts/run-all.sh
```

Against the sandbox:

```sh
BASE_URL=https://sandbox.ferroehr.eu ./scripts/run-all.sh
```

| Variable    | Default                 |
|-------------|-------------------------|
| `BASE_URL`  | `http://localhost:8080` |
| `REST_PATH` | `/ferroehr/rest`        |
| `CDR_USER`  | `ferroehr`              |
| `CDR_PASS`  | `ferroehr`              |

The script prints every step with its HTTP status and stops at the first
unexpected answer. The steps follow the guide:

| Guide section | Request                                                        | Expected |
|---------------|----------------------------------------------------------------|----------|
| 7             | `GET /ferroehr/rest/status`                                    | 200      |
| 8.1           | `GET /definition/template/adl1.4`                              | 200      |
| 8.2           | `POST /definition/template/adl1.4`, once per OPT               | 201 (409 when it is already there) |
| 8.3           | `GET /definition/template/adl1.4/Customer_Review_v0`           | 200      |
| 9.1           | `GET /definition/template/adl1.4/Customer_Review_v0/example?format=JSON` | 200 |
| 9.2           | `POST /ehr`                                                    | 201      |
| 9.4           | `POST /ehr/{ehr_id}/composition`, the three example compositions | 201    |
| 9.5           | `GET /ehr/{ehr_id}/composition/{uid}`                          | 200      |
| 9.6           | `PUT /ehr/{ehr_id}/composition/{uid}` with `If-Match`          | 200      |
| 10.2          | `POST /ehr`, then the eight sample order compositions          | 201      |
| 10.2          | `POST /query/aql`, AQL 1, AQL 2 and the two queries of AQL 3   | 200      |

All paths except the status endpoint are under `/ferroehr/rest/openehr/v1`.
The files the script sends are written to `build/` so you can look at them.

## What differs from the guide

The guide's files are in `guide-files/`, unchanged. The script sends them as
they are, with three exceptions. Each one is printed or commented in
`scripts/run-all.sh`.

1. **Two OPTs need `<value/>` on each ordinal symbol.**
   `Online_Customer_Order_v0.opt` and `Kitchen_And_Delivery_Tracker_v0.opt`
   each have three `<symbol>` elements without a `<value>` child. The openEHR
   OPT 1.4 XML schema (`OpenehrProfile.xsd`) types an ordinal in
   `C_DV_ORDINAL.list` as `DV_ORDINAL`, whose `symbol` is a `DV_CODED_TEXT`
   with a mandatory `value`. FerroEHR follows the schema and answers
   `400 Bad Request`, naming the element and the fix. An empty `<value/>` is
   enough: the text comes from the template's term definitions. The script
   adds it before the upload.
2. **Ordinal symbols use the `local` terminology.** In the example
   compositions and in the AQL sample orders, the topping amount is a
   `DV_ORDINAL` whose symbol is `external::at0003` or `external::at0004`. The
   template constrains that ordinal to `local::at0003` and `local::at0004`. A
   code phrase is the terminology and the code together, so FerroEHR answers
   `422` with `ordinal symbol 'external::at0003' is not in the constrained
   value set`. The script changes `external` to `local` in those symbols.
3. **Order ids are linked to the uids this server assigns.** The tracker and
   review compositions of the AQL sample data carry the uid each order got on
   the guide author's server (for example
   `3b463d4c-1613-410f-b271-3e81a7743549`). A CDR assigns its own uid when you
   commit, so after a fresh upload those ids point at nothing. The script
   commits each order first and puts the uid FerroEHR returned into that
   order's tracker and review, so the join of AQL 3 works as in the guide.

The four AQL queries in `queries/` are the guide's request bodies, unchanged.
They name the guide's `ehr_id` (`7fab0168-e79f-456f-b271-02050dabaa43`); the
script replaces it with the EHR it created. If you want to use the guide's
id itself, create the EHR with that id first, as the openEHR REST API allows:

```sh
curl -u ferroehr:ferroehr -X PUT \
  http://localhost:8080/ferroehr/rest/openehr/v1/ehr/7fab0168-e79f-456f-b271-02050dabaa43
```

A few more things you will see:

- The status endpoint of FerroEHR answers JSON, for example
  `{"status":"UP","server_version":"6.0.0-rc11","openehr_rest_api_version":"1.1.0",...}`.
  The XML in the guide is the EHRbase status document. The status endpoint is
  not part of the openEHR REST API, so each server has its own.
- Version ids end in the FerroEHR system id, for example
  `...::sandbox.ferroehr.eu::1`, where the guide shows `...::local.ehrbase.org::1`.
  Use the `ETag` of the last answer as `If-Match` when you update.
- AQL columns without an alias are named `#0`, `#1` and so on.
- Every request needs Basic auth, reads included.

## Postman

To use the guide's Postman collection with FerroEHR:

1. Run `./scripts/postman-for-ferroehr.sh`. It writes
   `build/postman/Beginner_Postman_examples.ferroehr.postman_collection.json`,
   a copy of the guide's collection whose URLs start with `{{baseUrl}}`, with
   Basic auth set on the collection, and with the `<value/>` fix in the
   "Send OPT template" body.
2. Import that collection and one of the environments in `postman/`:
   `ferroehr-local.postman_environment.json` for `http://localhost:8080` or
   `ferroehr-sandbox.postman_environment.json` for the sandbox.
3. Select the environment and send the requests in order.

Two requests need your own values. "Send composition" and "Update existing
composition" carry a small `Vital signs` composition from the guide author's
setup. Paste one of the pizza compositions from `build/compositions/` (written
by `run-all.sh`) into the body, and set `ehr_id`, `composition_id` and the
`If-Match` header from your own answers.

## Check the guide's files

`guide-files/` holds a copy of the guide's files at commit
`17f968b0604cc6eadc5f0b79d6882110823aea2e` of the guide's repository. To
download them again from there and check each against its pinned sha256:

```sh
./scripts/fetch-guide-files.sh
```

`PROVENANCE.md` lists where each file comes from.

## Licence

The scripts, Postman environments and documentation of this
repository are licensed under the Apache License 2.0 (`LICENSE`, `NOTICE`).

The guide's files in `guide-files/` and the AQL queries in `queries/` come from
Martin Koch's guide, Copyright 2026 CatSalut, Servei Català de la Salut, under
the Apache License 2.0. See `PROVENANCE.md`.

FerroEHR, the server these examples run against, is source-available under
the Business Source License 1.1 (BUSL-1.1). It is free for learning,
development, testing and non-commercial use. Other production use needs a
commercial licence from Cadasto B.V. (<https://www.cadasto.com/contact/>).
Each FerroEHR version becomes Apache License 2.0 four years after its release.
