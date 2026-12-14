# Changelog

All notable user-facing changes to this project should be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project should use SemVer-style prerelease tags while it remains pre-1.0.

## [0.4.0] - 2026-12-14

### Changed
- The bundle and Database command are now named `dcmtag2table-IsiX-Plugin`. The plugin identifier is unchanged.

### Added
- Restored custom CSV columns in the native IsiX export. The save panel picks up `~/dcmtag2table-output/tags.txt` and offers the defaults or another UTF-8 keyword file.
- Added streaming support for Deflated Explicit VR Little Endian datasets using the macOS Compression framework.
- The line IsiX's plugin manager shows under the plugin's name, in English and Brazilian Portuguese (`InfoPlist.strings` in `Dcmtag2table/Sources/Resources/<language>.lproj`).

## [0.3.0] - 2026-12-07

### Changed
- The IsiX plugin's export is written in Swift: no Python, virtual environment or `pip`, and the CSV is saved where the user chooses in a save panel instead of `~/dcmtag2table-output/`. The CSV is the same as the Python pipeline wrote, column for column; `Tests/run-tests.sh` compares them on synthetic files.

### Removed
- The Python pipeline in the IsiX plugin's bundle, and the tag list override `~/dcmtag2table-output/tags.txt`.

## [0.2.0] - 2026-11-25

### Added
- Native IsiX DICOM Viewer plugin (`Dcmtag2table.isixplugin`, plugin API 1, IsiXPluginKit) in `dcmtag2table-IsiX-Plugin/`, with the same Database menu command, selection rules and CSV output.
- Release-prep scaffolding: changelog, release configuration, and a packaging checklist for prereleases.

### Removed
- Horos and OsiriX are no longer supported; the former plugin is kept frozen for reference.

## [0.1.0] - 2026-04-10

### Added
- Initial Horos and OsiriX plugin wrapper for `dcmtag2table`.
- Bundled Python pipeline and build script for packaging `.osirixplugin` zip artifacts.
- Project documentation, contribution guidance, support notes, and security policy.
