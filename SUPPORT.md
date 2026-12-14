# Support & FAQ

## Installation Help

### "Plugin not appearing in the menu"

- Ensure the `.osirixplugin` file is placed in the correct folder:
  - **Horos:** `~/Library/Application Support/Horos/Plugins/`
  - **OsiriX:** `~/Library/Application Support/OsiriX/Plugins/`
- Restart Horos/OsiriX completely
- Confirm via `Plugins > Database` that `dcmtag2table` appears

### "Build fails with Xcode"

- Ensure you're using Xcode 15 or 16
- Check that `python3` is in your PATH
- Try the build script:
  ```bash
  cd dcmtag2table-Horos-Plugin
  ./build.sh both
  ```
- Clean previous artifacts if needed:
  ```bash
  xcodebuild clean -project dcmtag2tableHorosPlugin.xcodeproj
  ```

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

Open Horos/OsiriX Console (inside the app) to view plugin logs after running `dcmtag2table`.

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
