# Release packaging guide

This project is not ready for a stable `1.0.0` release yet.
Until the checks below are routinely satisfied, publish only prereleases using `0.y.z` tags such as `v0.1.0` or `v0.1.0-rc.1`.

## Versioning strategy

- Use `v0.y.z` tags while APIs, packaging, and install behavior may still change.
- Use `-rc.N` suffixes when you want a testable release candidate before a wider prerelease.
- Reserve `v1.0.0` for the first release that meets the stable-release gates below.

## Prerelease checklist

Before creating a prerelease:

1. From `dcmtag2table-IsiX-Plugin/`, run `Tests/run-tests.sh` and `script/build.sh --configuration Release`.
2. Check `build/Products/Release/dcmtag2table-IsiX-Plugin.isixplugin` with `script/verify_bundle.py` for arm64 and x86_64.
3. Test `Plugins > Database > dcmtag2table-IsiX-Plugin` with synthetic data. Check both the default and custom columns at the chosen CSV destination.
4. Update `CHANGELOG.md`. Use the public build for the [IsiX catalog](https://github.com/ThalesMMS/isixplugins). Sign with Developer ID, notarize and staple the bundle before zipping it.
5. Publish a tagged prerelease with a single bundle at the ZIP root. Verify the catalog entry against the published download.

## Stable-release gates

Before publishing a stable version, document a successful install and export for each supported architecture, verify reproducible packaging, and document remaining limitations.
