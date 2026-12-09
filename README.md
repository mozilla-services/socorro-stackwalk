# README

This is the repository for building
[minidump-stackwalk](https://github.com/rust-minidump/rust-minidump) and
[symbolicate-stacks](https://github.com/mozilla/symbolicate-stacks) tools for
[Socorro](https://github.com/mozilla-services/socorro).


# Building

## With docker:

1. `make build` builds the Docker container for building
2. `make shell` gets you into a shell in the Docker container
3. `bin/build_release.sh` builds the tools and puts a release in `releases/`

Note: The release script targets the same architecture as the machine the Socorro processor runs on
(`x86_64-unknown-linux-gnu`, which Docker refers to as `linux/amd64`). If your development machine
has a different architecture and default platform (for example, Apple Silicon), you need to prepend
`DOCKER_DEFAULT_PLATFORM=linux/amd64` to `make clean`, `make build` and `make shell`, so the
container runs as `x86_64` and can build for that target.

## Without docker:

1. `bin/build_release.sh` builds the tools and puts a release in `releases/`


# Using

Once you've built the tools, you can use them. They'll be in `build/bin/`.

There are wrapper scripts that run the binaries (and require [API access](#API)):
- run the stackwalker with `bin/run_mdsw.sh CRASHID`
- run the symbolicator with `bin/run_symbolicate.sh CRASHID`
- run the stackwalker piped into the symbolicator with `bin/run_mdsw_and_symbolicate.sh CRASHID`


## API
Running the wrapper scripts and the regression tests both require that you have
[crashstats-tools](https://pypi.org/project/crashstats-tools/) installed and a
`CRASHSTATS_API_TOKEN` env variable set to a token that has the "View Raw Dumps" and "View Personal
Identifiable Information" permissions.


# Submitting bugs

Submit bugs for the socorro-stackwalker build and test scripts in
[bugzilla](https://bugzilla.mozilla.org/enter_bug.cgi?format=__standard__&product=Socorro&component=General).

Submit bugs for the stackwalker in the [rust-minidump
repo](https://github.com/rust-minidump/rust-minidump/issues).

Submit bugs for the symbolicator in the [symbolicate-stacks
repo](https://github.com/mozilla/symbolicate-stacks/issues).


# Submitting patches

All changes must be approved by a code owner.

Patches are manually verified and tested. At some point, we will change this.


# Regression testing

Regression testing requires [API access](#API).

Create a Python virtual environment and install the requirements from
`requirements-dev.txt`.

To regression test changes:

1. Build the tools with the main branch.

2. Build a file consisting of crash ids from Crash Stats. Run `supersearch --num=20 >
   crashids.txt` with the following additional flags to `supersearch`:

   - For testing reports with a minidump but no `StackTraces` (always able to be processed by the
     stackwalker): `--crash_report_keys=upload_file_minidump`
   - For testing reports with potentially no minidump and `StackTraces` (always able to be processed
     by the symbolicator): `--crash_report_keys=StackTraces`
   - For a mix, include both of the above flags (they combine as a binary OR). This set of crashes
     will be able to be meaningfully processed by the stackwalker, the symbolicator, or both.
   
   You can also get a larger set of crashes and filter them locally to get subsets of crashes which
   can be processed by one binary or both (bash example):
   ```
   # Example time range of 1 hour, which generates enough crash documents to get 10 crash IDs at least in the first two cases (see Note on third case).
   RANGE=(--date='>=2026-11-30T12:00:00' --date='<2026-11-30T13:00:00')
   COLS=(--_columns=uuid --_columns=crash_report_keys --format=tab --num=all)
   
   # Legacy crash reports with a minidump but no `StackTraces` (for `minidump-stackwalk` binary)
   supersearch --crash_report_keys=upload_file_minidump "${RANGE[@]}" "${COLS[@]}" \
     | grep -v "'StackTraces'" | cut -f1 | grep -v '^uuid$' | head -10 > minidump_and_no_stacktraces.txt
   
   # Crash reports with a minidump and `StackTraces` (for both binaries)
   supersearch --crash_report_keys=StackTraces "${RANGE[@]}" "${COLS[@]}" \
     | grep "'upload_file_minidump'" | cut -f1 | head -10 > minidump_and_stacktraces.txt
   
   # Crash pings and crash reports with no minidump but with `StackTraces` (for `symbolicate-stacks` binary)
   # Note: This search will likely be empty until crash pings are in Socorro.
   # See https://mozilla-hub.atlassian.net/browse/CRINGE-368
   supersearch --crash_report_keys=StackTraces "${RANGE[@]}" "${COLS[@]}" \
     | grep -v "'upload_file_minidump'" | cut -f1 | grep -v '^uuid$' | head -10 > no_minidump_and_stacktraces.txt
   ```

3. Run regression tests on it:

   ```
   $ ./bin/generate_regression_data.py crashids.txt
   ```

   This takes 30-40 minutes to run. You can optionally pass `--binary minidump-stackwalk` or
   `--binary symbolicate-stacks` to limit the tests to those related to the given binary.

4. Make the changes to the tools (version updates, patches, etc).

5. Run regression tests on it again. Again, it takes 30-40 minutes to run.

6. Compare timings and sizes.

   ```
   $ ./bin/regression_stats.py regr/<FIRSTDIR> regr/<SECONDDIR>
   ```


# Release

1. Tag main tip:
   ```
   $ git tag -s vYYYYMMDD.N
   ```
   For example:
   ```
   $ git tag -s v20220803.0
   ```
   In tag comment include link to rust-minidump sha or tag.

   For example:
   ```
   v20220830.0

   This is the initial packaging for rust-minidump for Socorro. It's
   f9933c36 which corresponds with the v0.14.0 release.

   https://github.com/rust-minidump/rust-minidump/releases/tag/0.14.0
   ```
2. Build release:
   ```
   $ make clean
   $ make build
   $ make shell
   (in container)$ ./bin/build_release.sh
   ```
   The .tar.gz file is now in `releases/` directory.
3. Push tag to github:
   ```
   $ git push --tags REMOTE main
   ```
4. Make a release on github and upload the release .tar.gz file.
