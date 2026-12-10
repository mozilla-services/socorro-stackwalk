#!/bin/bash

# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Usage: ./bin/run_mdsw.sh [CRASHID]...
#
# This runs minidump-stackwalk just like it runs in the crash ingestion
# processor. This will help debug stackwalk problems. If no crash ids are
# provided, they are read from lines of stdin.

set -euo pipefail

DATADIR=./crashdata_tmp
STACKWALKER="./build/bin/minidump-stackwalk"
SYMBOLSCACHE="./symbols_cache"

# This will pull symbols from the symbols server
SYMBOLS="--symbols-url=https://symbols.mozilla.org/try"

# This will pull symbols from disk
# SYMBOLS="--symbols-path=/app/symbols/

if [[ $# -eq 0 ]]; then
    # No arguments, so pull the args from stdin
    mapfile -t CRASH_IDS
    set -- "${CRASH_IDS[@]}"
fi

hash fetch-data 2>/dev/null || { echo >&2 "fetch-data is not installed. Run 'pip install crashstats-tools'. Exiting."; exit 1; }

mkdir "${DATADIR}" || true
mkdir -p "${SYMBOLSCACHE}/cache" || true
mkdir -p "${SYMBOLSCACHE}/tmp" || true

for CRASHID in "$@"
do
    # Pull down the data for the crash if we don't have it, yet
    if [ ! -f "${DATADIR}/upload_file_minidump/${CRASHID}" ]; then
        echo "Fetching crash data..."
        fetch-data --raw --dumps "${DATADIR}" "${CRASHID}"
    fi

    # Find the raw crash file
    RAWCRASHFILE=$(find "${DATADIR}/raw_crash/" -name "${CRASHID}" -type f)

    # NOTE: this should be removed once bug 2083855 is deployed, after which
    # point the stackwalker will always be run with `--no-symbolication`. The
    # regression scripts should also be updated at that time. For now, we keep
    # symbolication there to ease comparison between versions; when we remove
    # the flag in the future, we won't be changing versions, so the regression
    # comparison will be unnecessary.
    echo "Running stackwalker with symbolication..."
    "${STACKWALKER}" \
        --evil-json="${RAWCRASHFILE}" \
        --symbols-cache="${SYMBOLSCACHE}/cache" \
        --symbols-tmp="${SYMBOLSCACHE}/tmp" \
        --no-color \
        ${SYMBOLS} \
        --output-file="${CRASHID}.symbols.dump.json" \
        --log-file="${CRASHID}.symbols.dump.log" \
        --json \
        --verbose=debug \
        "${DATADIR}/upload_file_minidump/${CRASHID}"

    echo "Running stackwalker without symbolication..."
    "${STACKWALKER}" \
        --evil-json="${RAWCRASHFILE}" \
        --symbols-cache="${SYMBOLSCACHE}/cache" \
        --symbols-tmp="${SYMBOLSCACHE}/tmp" \
        --no-color \
        ${SYMBOLS} \
        --output-file="${CRASHID}.dump.json" \
        --log-file="${CRASHID}.dump.log" \
        --json \
        --verbose=debug \
        --no-symbolication \
        "${DATADIR}/upload_file_minidump/${CRASHID}"
done
