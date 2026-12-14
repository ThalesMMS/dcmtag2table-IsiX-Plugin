# Contributing

Thank you for your interest in contributing to dcmtag2table-IsiX-Plugin!

## Where to Start

This IsiX plugin exports DICOM metadata from the Database window to CSV.

**Good first contributions:**

- Bug reports (use the [Bug Report](.github/ISSUE_TEMPLATE/bug_report.yml) template)
- Clarifying documentation or README tweaks
- Simple fixes (typos, small UI labels, build script improvements)

**Before starting larger work:**

- Open an issue to discuss the change
- Check existing issues to avoid duplicates

## Building

See the main [`README.md`](README.md) under "Building from Source."

From the repository root on macOS 15 or later with Xcode 16 or later, run

```bash
cd dcmtag2table-IsiX-Plugin
Tests/run-tests.sh
script/build.sh --configuration Release
```

## Code of Conduct

Please follow the [Code of Conduct](CODE_OF_CONDUCT.md) in this repository.

## Reporting Issues

- **Bug reports:** Use the [Bug Report template](.github/ISSUE_TEMPLATE/bug_report.yml)
- **Feature requests:** Use the [Feature Request template](.github/ISSUE_TEMPLATE/feature_request.yml)
- **Security:** See [SECURITY.md](SECURITY.md)
- **Support:** See [SUPPORT.md](SUPPORT.md)

## Pull Requests

- Keep changes small and focused
- Follow the existing code style
- No PHI (Protected Health Information) in code or comments
- Add tests only if they are trivial and proportionate
- Describe how you tested changes in the PR description

We appreciate your help!
