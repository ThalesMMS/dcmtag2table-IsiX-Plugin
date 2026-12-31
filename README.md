# dcmtag2table-IsiX-Plugin

Plugin for **IsiX DICOM Viewer** that exports DICOM metadata (one row per series) to a CSV file.

The table is the one [kitamura-felipe](https://github.com/kitamura-felipe)'s [dcmtag2table](https://github.com/kitamura-felipe/dcmtag2table) project makes. Up to version 0.2.0 the plugin ran that Python library; the export is now written in Swift inside the plugin and writes the same CSV, column for column, so that the plugin runs without Python, also where the application is sandboxed.

> **Horos and OsiriX are no longer supported.** Horos is no longer maintained, and OsiriX is out of scope for this project. The former Horos/OsiriX plugin (`dcmtag2table-Horos-Plugin/`, `Releases/Horos|OsiriX/`) is kept only for reference and is not developed further.

---

## Release Status

The native plugin is pre-1.0. See the [public releases](https://github.com/ThalesMMS/dcmtag2table-IsiX-Plugin/releases) for distribution builds. The old Horos release is incompatible with the IsiX plugin API.

See [RELEASE.md](RELEASE.md) for the packaging checklist, versioning plan, and the gating criteria for the first stable release.

---

## Requirements

- IsiX DICOM Viewer with plugin API version 1 (the Mac App Store edition does not load plugins), on Apple silicon or Intel
- macOS 15+

---

## Installation

1. Build `dcmtag2table-IsiX-Plugin.isixplugin` from this checkout (see below)
2. Quit IsiX DICOM Viewer
3. Move any previous `Dcmtag2table.isixplugin` or other variant of this plugin out of the Plugins folder. Both builds use the same identifier. Copy `dcmtag2table-IsiX-Plugin.isixplugin` to `~/Library/Application Support/IsiX/Plugins/` (or run `script/install.py install`)
4. Start IsiX DICOM Viewer and confirm the entry under `Plugins > Database > dcmtag2table-IsiX-Plugin`

---

## Using the Plugin

1. In the database window, optionally select the studies/series you want to export (with nothing selected, the entire database is exported)
2. Choose `Plugins > Database > dcmtag2table-IsiX-Plugin`
3. Choose the tags and where to save the CSV. The proposed name is `dcmtag2table_<date>_<time>.csv`
4. The export runs in the background, listed with its progress in the application's Activity panel, where it can be cancelled; files it cannot read are logged with subsystem `io.github.thalesmms.dcmtag2table`
5. An alert appears with the CSV path and row count

**Output:** one CSV file, where you chose to save it; nothing else is written. By default it has a `Filename` column (the file of the series' first image) and the columns `StudyInstanceUID`, `StudyDescription`, `StudyDate`, `StudyTime`, `AccessionNumber`, `PatientID`, `PatientName`, `PatientSex`, `PatientAge`, `Modality`, `SeriesInstanceUID`, `SeriesDescription`, `SeriesNumber`, `ProtocolName`, `BodyPartExamined`, `Manufacturer`, `ManufacturerModelName` and `StationName`, rows sorted by `Filename`, values written as the former Python pipeline wrote them (`Not found` for an attribute the file lacks, several values as a bracketed list).

### Choosing columns

The save panel selects `~/dcmtag2table-output/tags.txt` automatically when available. Select **Default DICOM tags** to ignore it for one export. Select **Choose a tags file…** to pick a text file after confirming the CSV destination.

Use UTF-8 and one case-sensitive DICOM keyword per line. For example,

```text
# Geometry and acquisition
StudyInstanceUID
Modality
Rows
Columns
PixelSpacing
SliceThickness
```

The CSV starts with `Filename` and follows the file's order. Blank lines and lines beginning with `#` are ignored. An empty list restores the 18 defaults, including patient identifiers. An unknown or unsupported keyword stops the export and identifies the line. A supported tag absent from a series produces `Not found`.

The [keyword list](dcmtag2table-IsiX-Plugin/Dcmtag2table/Sources/Resources/DicomKeywords.tsv) covers top-level text, numeric and attribute-tag values, including file meta information. It excludes sequences, private tags, bulk binary data and pixels. The dictionary is a static subset of pydicom 3.0.2's public dictionary, distributed with its [MIT notice](dcmtag2table-IsiX-Plugin/Dcmtag2table/Sources/Resources/PydicomLicense.txt). The plugin uses Swift to read the list and export the CSV.

### Compressed datasets

The reader supports [Deflated Explicit VR Little Endian](https://dicom.nema.org/medical/dicom/current/output/chtml/part05/sect_A.5.html) (`1.2.840.10008.1.2.1.99`) through Apple's Compression framework. It decompresses in blocks and stops at pixel data. Files with corrupt compressed headers, inflated headers over 256 MiB or selected attributes over 16 MiB are logged as unreadable and skipped.

---

## Building from Source

Tests (no application needed): `dcmtag2table-IsiX-Plugin/Tests/run-tests.sh`. They write synthetic DICOM files to a temporary folder, check the header reader and the CSV, and, when a Python with pydicom, pandas and tqdm is found (`--python`), compare the CSV with the one the former Python pipeline (`Tests/reference/main.py`, with the `dcmtag2table/` package) writes for the same files.

Requirements: macOS 15+, Xcode 16+. The IsiXPluginKit SDK (from IsiX DICOM Viewer 6.0.8) is included in `dcmtag2table-IsiX-Plugin/SDK/`.

```bash
cd dcmtag2table-IsiX-Plugin

# Debug, this Mac's architecture
script/build.sh

# Release, arm64 and x86_64
script/build.sh --configuration Release

# Install into ~/Library/Application Support/IsiX/Plugins/ (quit IsiX first)
script/install.py install
```

The bundle is written to `build/Products/<configuration>/dcmtag2table-IsiX-Plugin.isixplugin`, signed ad hoc, and checked by `script/verify_bundle.py`. To give it to others, sign it with a Developer ID and notarize it.

To try it without touching your installed plugins or database, run the IsiX development application isolated: `script/run-isolated.sh --app <IsiX development app>`.

---

## Repository Layout

```
dcmtag2table-IsiX-Plugin/                       # IsiX plugin (plugin API 1)
├── Dcmtag2table/Sources/                       # Swift sources (IsiXPluginKit): plugin, header reader, CSV
├── Tests/                                      # run-tests.sh: reader and CSV on synthetic files
├── python_script/                              # Offline helper (not in the plugin)
├── Config/                                     # Build settings and Info.plist
├── Dcmtag2table.xcodeproj/
├── SDK/                                        # IsiXPluginKit SDK
└── script/                                     # Build, verify, install, run isolated
dcmtag2table/                                   # dcmtag2table Python library by kitamura-felipe, modified here (Apache 2.0)
dcmtag2table-Horos-Plugin/, Releases/           # Legacy Horos/OsiriX plugin (frozen)
```

---

## License

Copyright © 2025–2026 Thales Matheus Mendonça Santos.

The dcmtag2table plugin is free software: you can redistribute it and/or modify it under the terms of the GNU Lesser General
Public License as published by the Free Software Foundation, version 3 of the License (LGPL-3.0-only). It is
distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. The notice is in [`LICENSE`](LICENSE), the text of the licence
in [`COPYING.LESSER`](COPYING.LESSER) and the text of the GNU General Public License, which it incorporates, in
[`COPYING`](COPYING). Revisions published before 2026-12-07 were under the GNU General Public License, version 3 or
later, and those before 2026-11-25 under the Apache License 2.0.

The Python package in `dcmtag2table/` is [kitamura-felipe](https://github.com/kitamura-felipe)'s dcmtag2table, modified here, and stays under the
Apache License 2.0 (`dcmtag2table/LICENSE`). So do the reduced copies of it in the former plugin (`python_script/dcmtag2table/` in
`dcmtag2table-Horos-Plugin/` and in the bundles of `Releases/`), each with the text of the license in its folder.

---

## Versioning & Changelog

Until the project has repeatable packaging and install validation for IsiX DICOM Viewer, use `0.y.z` pre-1.0 versions such as `v0.1.0` or `v0.1.0-rc.1`.

Track user-facing changes in [CHANGELOG.md](CHANGELOG.md). GitHub auto-generated release notes are enabled via [`.github/release.yml`](.github/release.yml).

## Community & Support

- **[SUPPORT.md](SUPPORT.md)** — Installation, usage, and troubleshooting FAQs
- **[CONTRIBUTING.md](CONTRIBUTING.md)** — How to contribute and build from source
- **[SECURITY.md](SECURITY.md)** — How to report security issues privately
- **[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)** — Code of conduct for this project
- **Bug Reports**: [Bug Report Template](.github/ISSUE_TEMPLATE/bug_report.yml)
- **Feature Requests**: [Feature Request Template](.github/ISSUE_TEMPLATE/feature_request.yml)

> **PHI Note:** This plugin exports DICOM metadata only. Do not commit patient data
> or CSV exports to public repos. Ensure compliance with local regulations and
> institutional policies when using real patient data.

---

## Inverted Index Script (Post-processing)

This repo includes a helper script to build inverted indexes from a CSV exported
by the plugin. It is intended for offline analysis and is not bundled in the
plugin package.

Location: `dcmtag2table-IsiX-Plugin/python_script/build_inverted_index.py`

Inputs:
- `--csv`: plugin CSV export
- `--tags-file`: text file with one DICOM tag keyword per line (must match CSV header)
- `--output-dir`: directory for JSON output

Outputs:
- One JSON per tag, mapping `<tag value> -> [StudyInstanceUIDs...]`
- `index.json` mapping each JSON filename to the list of keys (unique tag values)

Example:

```bash
python3 dcmtag2table-IsiX-Plugin/python_script/build_inverted_index.py \
  --csv ~/Documents/dcmtag2table_YYYYMMDD_HHMMSS.csv \
  --tags-file ~/Documents/tags.txt \
  --output-dir ~/Documents/indexes
```

Notes:
- The only index key used is `StudyInstanceUID` (not `SeriesInstanceUID`).
- Missing values (empty, `Not found`, etc.) are skipped. Add more via `--missing-token`.
