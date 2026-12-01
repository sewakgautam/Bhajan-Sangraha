# Bhajan corpus QA tools

Validate and normalize the `bhajans` Firestore collection
(project `bhajan-sangraha-pahadilabs`).

    export CLOUDSDK_PYTHON=/opt/homebrew/bin/python3.11   # gcloud needs 3.10+
    PY=/opt/homebrew/bin/python3.11

    # 1. pull the corpus into WORKDIR/bhajans.json + categories.json
    #    (see the curl/runQuery calls in the session, or export from the console)

    # 2. audit: summary | detail | full
    $PY audit2.py WORKDIR detail

    # 3. build the fixed corpus (dry run; writes WORKDIR/new_bhajans.json)
    $PY apply.py WORKDIR

    # 4. push only changed fields (omit --write for a dry run)
    $PY upload.py WORKDIR "$(gcloud auth print-access-token)" --write

`fixes.py` holds the curated spelling table and, importantly, `DO_NOT_MERGE` —
Nepali inflection pairs that look like misspellings but are grammatically
distinct and must be left alone.

`translit.py` is a rough Devanagari→Latin transliterator used only for FUZZY
comparison (consonant skeleton, nasal- and aspiration-aware). It is not a
correct transliterator and should not be used to generate romanization.

Backups of every pre-fix state: ../_backups/
