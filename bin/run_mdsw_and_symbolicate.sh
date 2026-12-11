#!/bin/bash

# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at http://mozilla.org/MPL/2.0/.

# Usage: ./bin/run_mdsw_and_symbolicate.sh [CRASHID]...
#
# This runs minidump-stackwalk and passes its output file as the input file to
# symbolicate-stacks, the way the crash ingestion processor will process crash
# reports with a minidump once bug 2083855 is deployed. This will help debug
# symbolication problems. If no crash ids are provided, they are read from
# lines of stdin.

set -euo pipefail

DATADIR=./crashdata_tmp
STACKWALKER="./build/bin/minidump-stackwalk"
SYMBOLICATE="./build/bin/symbolicate-stacks"
SYMBOLSCACHE="./symbols_cache"

# This will pull symbols from the symbols server
SYMBOLS_URL="https://symbols.mozilla.org/try"

if [[ $# -eq 0 ]]; then
    # No arguments, so pull the args from stdin
    mapfile -t CRASH_IDS
    set -- "${CRASH_IDS[@]}"
fi

hash fetch-data 2>/dev/null || { echo >&2 "fetch-data is not installed. Run 'pip install crashstats-tools'. Exiting."; exit 1; }

mkdir "${DATADIR}" || true
mkdir -p "${SYMBOLSCACHE}/cache" || true
mkdir -p "${SYMBOLSCACHE}/tmp" || true

findcrash() {
    local CRASHID
    CRASHID=$1
    find "${DATADIR}/raw_crash/" -name "${CRASHID}" -type f
}

for CRASHID in "$@"
do
    # Pull down the data for the crash if we don't have it, yet
    if [ ! -f "${DATADIR}/upload_file_minidump/${CRASHID}" ]; then
        echo "Fetching crash data..."
        fetch-data --raw --dumps "${DATADIR}" "${CRASHID}"
    fi

    RAWCRASHFILE=$(findcrash ${CRASHID})

    "${STACKWALKER}" \
        --evil-json="${RAWCRASHFILE}" \
        --symbols-cache="${SYMBOLSCACHE}/cache" \
        --symbols-tmp="${SYMBOLSCACHE}/tmp" \
        --no-color \
        --symbols-url=${SYMBOLS_URL} \
        --output-file="${CRASHID}.mdsw_symbolicate.dump.json" \
        --log-file="${CRASHID}.mdsw_symbolicate.dump.log" \
        --json \
        --verbose=debug \
        --no-symbolication \
        "${DATADIR}/upload_file_minidump/${CRASHID}"
    "${SYMBOLICATE}" \
        --input-file="${CRASHID}.mdsw_symbolicate.dump.json" \
        --output-file="${CRASHID}.mdsw_symbolicate.json" \
        "symbol_servers.breakpad = [\"${SYMBOLS_URL}\"]" \
        "symbol_servers.windows = [\"${SYMBOLS_URL}\"]" \
        "cache.directory = \"${SYMBOLSCACHE}/cache\""
done
