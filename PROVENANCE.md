<!--
SPDX-FileCopyrightText: Cadasto B.V.
SPDX-License-Identifier: Apache-2.0
-->

# Provenance of third-party files

## The guide's files: `guide-files/`

- **Work:** A Total Beginner's Guide to openEHR Clinical Knowledge Modelling,
  by Martin Koch. Published at
  <https://martinkochdesign.github.io/a-total-beginners-guide-to-openehr-clinical-knowledge-modelling/>
  and announced on
  <https://discourse.openehr.org/t/a-total-beginners-guide-to-openehr-clinical-knowledge-modelling-now-on-openehr-campus/17608>.
- **Source repository:**
  <https://github.com/martinkochdesign/a-total-beginners-guide-to-openehr-clinical-knowledge-modelling>,
  commit `17f968b0604cc6eadc5f0b79d6882110823aea2e` (2026-11-27).
- **Licence as stated:** the repository's `LICENSE` file is the Apache License,
  Version 2.0. The guide's introduction (`parts/part0_en.html`) states
  "License: Apache 2.0" and "Copyright: 2026, CatSalut. Servei Català de la
  Salut". The guide repository has no `NOTICE` file.
- **Changes:** none. The files are byte-identical to the originals; their
  sha256 sums are in `guide-files/SHA256SUMS`, and
  `scripts/fetch-guide-files.sh` downloads them again and checks them. The
  corrections described in `README.md` are applied by the scripts to copies
  under `build/`, which is not committed.

| File in this repository | Original location in the source repository |
|---|---|
| `guide-files/example-files/*.opt` | `docs/A_total_beginners_guide_Example_files.zip` (the three `.opt` members) |
| `guide-files/example-files/*_COMPOSITION_EXAMPLE.json` | `docs/<name>_COMPOSITION_EXAMPLE.json` |
| `guide-files/aql-compositions/ORDER*.json` | `docs/A_beginners_guide_compositions_for_AQL.zip` (`Order 1/`, `Order 2/`, `Order 3/`) |
| `guide-files/postman/Beginner_Postman_examples.postman_collection.json` | `docs/Beginner_Postman_examples.postman_collection.json` |

## The AQL queries: `queries/`

The four request bodies are transcribed from chapter 10.2 of the guide
(`parts/part3_en.html` at the same commit): AQL 1, AQL 2, and Query 1 and
Query 2 of AQL 3. AQL 1 is given in the guide as a query string, and is
wrapped here in the same `{"q": ...}` envelope the guide's Postman collection
uses. Copyright 2026 CatSalut. Servei Català de la Salut, Apache License 2.0.
