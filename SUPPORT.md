# Support & FAQ

## Installation Help

### "Plugin not appearing in the menu"

- Use the GitHub edition of IsiX DICOM Viewer on macOS 15 or later.
- Quit IsiX and check that `dcmtag2table-IsiX-Plugin.isixplugin` is in `~/Library/Application Support/IsiX/Plugins/`. Keep only one variant of the plugin installed.
- Restart IsiX and look for `Plugins > Database > dcmtag2table-IsiX-Plugin`.

### "Build fails with Xcode"

Follow the [native build instructions](README.md#building-from-source). The SDK is included in the source repository.

## Usage Questions

### "Where does the CSV go?"

The IsiX plugin asks where to save it; the name proposed is `dcmtag2table_<date>_<time>.csv`.
(The former Horos/OsiriX plugin wrote to `~/dcmtag2table-output/`.)

### "How do I change the exported tags?"

Use **Choose a tags file…** in the save panel or put a UTF-8 file at
`~/dcmtag2table-output/tags.txt` for automatic selection. Use one DICOM keyword
per line. See [Choosing columns](README.md#choosing-columns) for the available
keywords and defaults. If a keyword is unsupported, correct the reported line
before exporting again.

### "How do I build the inverted index?"

See the README section "Inverted Index Script (Post-processing)" for details.

## Troubleshooting

### Console logs

In Console.app, filter by subsystem `io.github.thalesmms.dcmtag2table` while exporting.

### PHI and Privacy

This plugin exports DICOM metadata, which may contain sensitive information. Image pixels and PHI can
also be present depending on configuration, selected tags, source data, and downstream processing.
De-identify or remove PHI before sharing CSV exports or indexes.

If you use the inverted-index script on real patient data, ensure you comply with local regulations
and institutional policies. Never publish CSV exports or indexes without confirmed de-identification.

## Getting Help

- **Support & FAQs:** This file
- **Bug Reports:** Use the [Bug Report template](.github/ISSUE_TEMPLATE/bug_report.yml)
- **Feature Requests:** Use the [Feature Request template](.github/ISSUE_TEMPLATE/feature_request.yml)
- **Security:** See [SECURITY.md](SECURITY.md)

## License

This plugin is released under the GNU Lesser General Public License, version 3 (LGPL-3.0-only). See `LICENSE`, `COPYING.LESSER` and `COPYING`; the Python package in `dcmtag2table/` stays under the Apache License 2.0 (`dcmtag2table/LICENSE`).
