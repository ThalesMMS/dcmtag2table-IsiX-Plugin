
# AGENTS.md

## 0. Project Focus: IsiX DICOM Viewer

**From now on this plugin targets IsiX DICOM Viewer only.**

- Horos is no longer maintained, and OsiriX is no longer of interest to this
  project. Do not spend effort on Horos or OsiriX builds, frameworks or
  compatibility; `dcmtag2table-Horos-Plugin/` and `Releases/Horos|OsiriX/` are
  legacy and frozen.
- New work goes into `dcmtag2table-IsiX-Plugin/`: a native `.isixplugin`
  bundle of plugin API version 1, written in Swift against **IsiXPluginKit**
  (no Horos/OsiriX headers, no bridging header, no `-undefined dynamic_lookup`).
- The project follows the IsiX plugin template (`IsiXPluginTemplate`): the SDK
  lives in `dcmtag2table-IsiX-Plugin/SDK/` and is checked by `script/sdk.py`;
  build with `script/build.sh`, check with `script/verify_bundle.py`, install
  with `script/install.py`. Read `SDK/README.md` for the API.
- Declare only the capabilities the plugin uses in `Config/Info.plist`
  (`IsiXPluginCapabilities`); today that is `database.read`.
- The export is Swift (`Dcmtag2table/Sources`: `DicomHeaderReader`,
  `TagTable`), with no Python and no `Process`; it writes only the file the
  user chooses. The CSV format stays the one the former Python pipeline wrote:
  `Tests/run-tests.sh` compares the two on synthetic files. The pipeline's CLI
  is kept as that reference in `Tests/reference/main.py`; it is not bundled.
- The line IsiX's plugin manager shows under the plugin's name
  (`CFBundleGetInfoString`) is in
  `Dcmtag2table/Sources/Resources/<language>.lproj/InfoPlist.strings`, in English
  and pt-BR; `Tests/run-tests.sh` checks both.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.
