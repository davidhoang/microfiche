# Testing Microfiche

Microfiche is a stateful macOS application. Verification must cover transitions between states, not only a static result after launch.

## Definition of done

A change is complete when:

1. The app builds successfully.
2. Relevant automated tests pass.
3. Every affected state and transition has been exercised.
4. Repeated use works; perform each changed interaction at least twice without relaunching.
5. Any unverified state is documented in the handoff.

“Build succeeded” must never be used as a synonym for “behavior verified.”

## Affected-state matrix

Create a small matrix for the feature being changed before implementation. Remove irrelevant rows, add feature-specific rows, and test every remaining combination that can change the outcome.

| Dimension | States to consider |
| --- | --- |
| Selection | none, first item, different item, same item, multiple items, selection removed |
| Repetition | first use, second use, rapid repeated use, use after cancellation |
| Pointer input | click, double-click, Command-click, Shift-click, drag, context menu |
| Keyboard input | focus entry, arrows, Space, Escape, Delete, shortcuts |
| Inspector | collapsed, expanding, expanded, collapsing, selected item removed |
| Content | loading, loaded, empty, missing, failed, retrying |
| Storage | local, iCloud downloaded, iCloud placeholder, external volume unavailable |
| View | grid, list, resized grid, scrolled/lazily created cell |
| Motion | standard motion, Reduce Motion |

Focus on all **affected** states rather than the full Cartesian product of the application. A state is affected when the changed code branches on it, renders it, enters or exits it, or competes with another gesture/task while it is active.

## Interaction regression checklist

For any click, selection, gesture, or navigation change:

- Start with no selection and select an item.
- Select a different item immediately afterward.
- Select several more items without relaunching.
- Click the selected item again.
- Double-click both an unselected and selected item.
- Exercise Command-click and Shift-click selection.
- Confirm keyboard navigation still follows pointer selection.
- Begin a drag and confirm it neither gets mistaken for a click nor disables later clicks.
- Open the context menu and confirm later clicks still work.
- Dismiss or collapse any presented panel, then repeat the interaction.
- Repeat with a cell that has just appeared after scrolling.

The second and later interaction is mandatory. This catches gesture state, focus, cancellation, and stale-state bugs that a first-click smoke test misses.

## Commands

Build the macOS app:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Microfiche.xcodeproj \
  -scheme Microfiche \
  -configuration Debug \
  -destination 'generic/platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Run the test suite on the local Mac:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Microfiche.xcodeproj \
  -scheme Microfiche \
  -configuration Debug \
  -destination 'platform=macOS' \
  test
```

Keep the test host's Debug ad-hoc signing enabled. macOS UI automation injects
signed XCTest support frameworks into the app and the UI runner can exit before
launch when `CODE_SIGNING_ALLOWED=NO` is applied to the entire test action.
Use the unsigned override for standalone builds only.

Use a temporary `-derivedDataPath` when isolation from local Xcode state is useful.

## Deterministic library interaction coverage (PCD-26)

All UI entry points launch with `--ui-testing-fixtures` and a unique
`--ui-testing-defaults-suite`. The fixture seeds 24 local PNGs and two contact
sheets in a temporary directory. Relaunching the same configured application
keeps its defaults suite, but a new test gets a new suite and new files.
No developer library, personal folder, or iCloud account is required.

| Affected states and transitions | Executable coverage |
| --- | --- |
| No selection -> first -> different -> reselect; rapid repeat; Command add/remove/last-item removal; Shift range; arrows/Shift-arrow/Escape | `testFixtureLibraryAndRepeatedSelectionTransitions`, twice per grid/list view |
| Selected and unselected double-click -> correct detail -> Escape -> later selection | `testSelectedAndUnselectedDoubleClicksOpenTheCorrectImageTwice`, each initial state twice per view |
| Drag -> completed contact-sheet drop -> later click; context menu -> cancel -> later click | `testDragAndContextMenuDoNotDisableLaterClicksTwiceInBothViews`, twice per view; sheet count proves drag initiation |
| Selected image removed -> next image and current inspector filename | `testRemovingSelectedImageClearsInspectorWithoutStaleContent`, two removals |
| Sidebar and inspector expanded/collapsed -> relaunch -> persisted state in both directions | `testSidebarCollapseAndExpansionPersistAcrossRelaunchTwice` and `testInspectorCollapseAndExpansionPersistAcrossRelaunchTwice` |
| Lazy/scrolled cell; repeated view changes; empty/single/multiple selection | `testViewModeSwitchingPreservesSelectionAndKeyboardFocusRepeatedly` |
| Hosted display smaller than preferred window, including titlebar/menu bar | `testUITestWindowFitsVisibleScreenIncludingToolbarChrome`; `testAppLaunchesTwice` checks the actual window bounds on both launches |

Pointer tests wait for enabled, hittable targets. They must not silently replace
a failed click with a keyboard shortcut or click the coordinates of an offscreen
control. Window sizing fits the fixture window to the display's visible frame.
Fixture launches omit the normal 1100 x 700 minimum content constraint, which
otherwise overrides that fit on smaller hosted displays. Normal launches retain
their existing minimum size.

Native editable `NSTextView` reports `AXEnabled=false` even when `isEditable`
is true. For the comments editor, wait for a hittable target, perform a real
click, and assert that typed text appears in its value. Do not apply this
exception to buttons or replace a failed pointer action with keyboard input.
Use mouse `click(forDuration:thenDragTo:)`, not the touch `press` API, for
macOS drags. Scope context-menu queries to that menu so they cannot match
hidden items with the same title in the main menu bar.

Run the signed `xcodebuild ... test` command above to verify this matrix. A
merged PR or a green build is not sufficient to close PCD-26 until the cases
below pass locally and in CI.

### CI tiers

GitHub Actions runs three test jobs on `macos-26`:

| Job | Blocks merge? | Scope |
| --- | --- | --- |
| **Unit tests (`MicroficheTests`)** | Yes | Full unit suite |
| **UI tests (PCD-26 core)** | Yes | Listed in `.github/workflows/ci.yml` (`ui-tests-core` job); matches the PCD-26 interaction matrix above |
| **UI tests (full suite, advisory)** | No (`continue-on-error`) | Entire `MicroficheUITests` target, including zoom/detail, Quick Preview, metadata drafts, performance, and appearance sweeps |

Treat a green **core** UI job as the automated bar for PCD-26. Inspect the
**full suite** job when adding new UI tests or after macOS runner changes; fix
regressions there before promoting cases into the core list.

Two more jobs cover the iPad and iPhone apps. Both fail the CI run on error;
whether they block merge depends on the repository's required status checks.

| Job | Scope |
| --- | --- |
| **MicroficheCore package tests** | `swift test` for the shared package, including the photo viewport, inspector presentation, and library browsing state used by iPad and iPhone |
| **Build (MicrofichePad / MicrofichePhone)** | Compile-only build of each iOS scheme for a generic iOS device, unsigned |

The iOS build jobs prove compilation only. They do not launch the apps or
exercise any of the states in the iPad and iPhone matrix below.

## Detail photo zoom and pan

The detail view starts in Fit mode. Fit preserves aspect ratio without enlarging
small images; 100% maps one source pixel to one display pixel, including Retina
displays. Dragging pans only overflowing axes and stops at the image edges.
Selecting Fit or reopening detail resets the pan position. PDF and SVG viewers
and Quick Preview keep their existing behavior.

Affected-state coverage:

- `ImageViewportTests`: landscape/portrait/small images, zero-size viewport,
  standard/Retina scales, repeated Fit/100% transitions, repeated panning, every
  edge, resizing and display-scale reclamping.
- `OriginalImageLoaderTests`: original pixels beyond the 2,000-pixel preview
  limit, EXIF rotation, unreadable image -> replacement -> successful retry
  twice, and cancellation.
- `testDetailFitActualSizeAndPanningResetRepeatedly`: opt-in landscape/portrait
  checkerboards, repeated zoom/pan/Fit, inspector resizing, reopening and
  switching images in grid/list, and a small image that cannot pan.

Run `xcodebuild` with the project/scheme/Debug/macOS arguments above and
`-only-testing:MicroficheTests/ImageViewportTests`,
`-only-testing:MicroficheTests/OriginalImageLoaderTests`, and
`-only-testing:MicroficheUITests/MicroficheUITests/testDetailFitActualSizeAndPanningResetRepeatedly`.
Also rerun the existing detail double-click and accessibility regressions.

Manual Mac checks: repeated dragging after resize, moving between standard and
Retina displays, VoiceOver scroll actions, light/dark appearance, Reduce Motion,
real iCloud download/failure/retry/cancellation, and large camera originals.
These require native validation; a Linux geometry check does not verify SwiftUI,
ImageIO decoding, or rendered loading/recovery states.

## iPad and iPhone (MicroficheMobile)

`MicrofichePad` and `MicrofichePhone` share their sidebar, grid, detail,
inspector, and library model through `MicroficheMobile/`. Platform-neutral
state lives in `Packages/MicroficheCore` so it can be tested without a
simulator. The [Cross-Platform Consistency](design.md#cross-platform-consistency-mac-ipad-iphone)
table in `design.md` lists what must match the Mac app; check it before changing
copy, controls, or inspector behavior on any platform.

### Commands

Run the shared package tests (macOS, or any platform with a Swift 6 toolchain
for the Foundation-only state types):

```sh
swift test --package-path Packages/MicroficheCore
```

Build each iOS app:

```sh
for scheme in MicrofichePad MicrofichePhone; do
  DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
    xcodebuild -project Microfiche.xcodeproj \
    -scheme "$scheme" \
    -configuration Debug \
    -destination 'generic/platform=iOS' \
    CODE_SIGNING_ALLOWED=NO \
    build
done
```

### Automated coverage

- `PhotoViewportTests`: Fit never enlarges small images; 100% maps one image
  pixel to one display pixel; repeated Fit / 100% transitions; double tap from
  Fit and back; pinch clamping, snapping to Fit and 100%, and keeping the pan
  offset inside the image edges; resize reclamping.
- `InspectorPresentationStateTests`: column preference in regular width, sheet
  only on request in compact width, nothing without a selection, size-class
  changes in both directions, sheet dismissal, and repeated toggling.
- `LibraryBrowsingPhaseTests`: no folder, unavailable folder, indexing, empty,
  ready, and a rescan that keeps the grid visible.

### Affected-state matrix

| Dimension | States to consider |
| --- | --- |
| Width | iPad regular, iPad compact (Split View, Slide Over, narrow Stage Manager window), iPhone compact, iPhone Duo inner regular, regular <-> compact while an image is selected or open |
| Selection | none, first tap, different item, same item, double tap (regular iPad), tap opens detail (compact and Duo), context menu Open and Share |
| Inspector | column shown and hidden, preference after relaunch, sheet requested, sheet dismissed by swipe and by Done, selection cleared, width change while the sheet is up |
| Library | no folder, Link Folder, unavailable -> Try Again, unavailable -> Replace Folder, indexing, empty, ready, Remove Folder while browsing |
| Detail | Fit, 100%, pinch to custom scale, double tap in and out, drag to each edge, rotation and resize, load failure -> Try Again, Share |
| Accessibility | VoiceOver cell actions (activate, Open), canvas zoom and scroll actions, Dynamic Type, Reduce Motion, Reduce Transparency, Increase Contrast |

Repeat each interaction at least twice without relaunching, as for the Mac
app. There are no iPad or iPhone UI tests yet; until there are, every row above
needs manual verification on a simulator or device, and the handoff must list
the rows that were not exercised.

## Automated test expectations

- Put pure state-transition and navigation coverage in `MicroficheTests`.
- Put pointer, keyboard, focus, panel, and repeated-interaction coverage in `MicroficheUITests`.
- Give UI elements stable accessibility identifiers before relying on coordinate-based interaction.
- Seed deterministic fixtures for UI tests. Tests must not depend on a developer’s current linked folders or iCloud availability.
- A regression test should fail for the original bug and pass after the fix.
- Do not replace transition assertions with screenshots alone; screenshots supplement assertions.

## Handoff example

```text
Build: passed (Debug, generic macOS)
Tests: passed (MicroficheTests and relevant MicroficheUITests)
States: none -> selected; selected -> different selected; repeated click x5;
        selected/unselected double-click; Command-click; drag then click
Unverified: iCloud placeholder state (fixture unavailable)
```
