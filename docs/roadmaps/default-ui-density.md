# Default UI Density and Layout Roadmap

## Current Checkpoint

**C3f narrow DENSE radio correction qualified on FreeBSD and Linux
(2026-11-05 UTC).** The actual 640x480/text200% resize gate exposed overlapping
Balanced/Efficiency controls in the fixed horizontal radio Row. This is a
real minimum-client-size defect, not a longer-duration qualification concern.
The original Linux image remains under
`build/tmp/dd03-reference-resize-20261105/dense-idiomatic/size0-top.xwd.gz`.

DENSE now composes the two complete radio controls with the existing Flow.
BASIC keeps its Row. Labels, selection ownership, control sizes, fonts and
idiomatic spacing are unchanged. The same focus-reveal depth and attachment
cleanup apply. Existing DENSE already uses whole-Window Legacy layout because
its two-cell Grid does not satisfy the bounded Prepared Grid grammar; this
change does not introduce a Prepared-to-Legacy switch or extend that grammar.

FreeBSD Debug/Release Demo builds and canonical `rake test` pass, each with
128 suites / 1,532 cases / 1,494,256 assertions. Current source and log hashes
were rechecked. Canonical receipt under `build/tmp/dd03-radio-wrap-20261105/`:
`canonical-receipt.json`, SHA-256
`8f7a950f729fec23bc7520c72adfe16cd94fae2bcc46a062793ec0902789aeee`.
The affected raw/idiomatic DENSE forms each completed 109 native actions and
16 new captures at actual 640x480 -> 1200x900 -> 800x600. Both radios are fully
visible on separate lines at the narrow size, selection works, larger widths
restore one line, and Enable/Diagnostics reachability, Name/Manual/checked
state, Apply/Cancel and natural exit pass. Input and owned-process cleanup
fences pass. `native-evidence.json` (479 artifacts), SHA-256
`ad565b3dea7397f3ded4092ca334407de56c98ddae6078ff022451d722e16cd1`.

Linux was safely synchronized to clean `c36fc8ff`; Debug and Release Demo
builds pass. The two corrected Release DENSE forms each completed 175 actual
native actions and 40 captures at Light/display1/native text96->192 and
640x480 -> 1200x900 -> 800x600. Both narrow radios are fully visible on separate
lines and each was selected by keyboard; larger widths restore one line.
Enable and Diagnostics focus reveal, retained Name/Manual/checked Diagnostics,
List navigation, independent Details/Notes, exact Apply/Cancel and natural exit0
are recorded. Current input hashes, capture hashes and owned-process absence
were rechecked. No product code or unrelated full54/failure/SDK gate was changed
or rerun; the unchanged library qualification remains the prior receipt.

Linux evidence: `build/tmp/dd03-radio-wrap-20261105/qualification.json`
(1,696 artifacts), SHA-256
`547e21c7a0cc16af5e4085633c9a455c971d839da57f6797c4797c98e6d59fd4`.
The first replay's focus click unchecked Diagnostics. Those successful execution
receipts remain preserved but do not prove checked-state retention. The separate
`dense-raw-confirmed` and `dense-idiomatic-confirmed` sessions explicitly restore
the checked state and verify both narrow radio selections. This was a test-sequence
coverage gap, not a product failure. Raw retains its unpadded styling and previously
documented client-edge button-focus clipping; no appearance redesign is claimed.

**Exact next:** this reproduced radio defect's correction and both-host
confirmation are complete. Do not repeat this bounded gate or expand the matrix
without a concrete deployment need or observed failure. Select only the relevant
remaining qualification when such a need arises; no whole-DD completion is claimed.

**Remaining work distinction:** broader Dark/fractional/platform coverage,
physical comfort/accessibility acceptance and long-run retention remain separate
unverified qualifications, not demonstrated defects. Reference Dark selection is
not exposed, and integer XSettings display scale is not fractional-scale evidence.
Nimf, Clair and Cim remain unchanged.

### Previous bounded qualification: publication resume and BASIC overflow

**Active: BASIC overflow corrected; publication-resume correction qualified on FreeBSD and Linux
(2026-11-05 UTC).** DD resumed at the user's request. The BASIC composition
correction is committed as `81226e93`. The original Release
BASIC idiomatic clipping was reproduced on unchanged implementation inputs
from `8ac4209f` at clean `5202c72f`; their intervening changes were docs-only.
A temporary bounded Demo-only scalar observation established 702 pixels of
root child minima plus spacing/padding in a 600-pixel client. The settings
Column needed 448 pixels but received 373; the Expander needed 140 but
received 115. Its 92-pixel content therefore had a 73-pixel visible extent.
This was documented parent-forced compression, not an Expander clipping bug.

BASIC now uses the same existing vertically scrollable, horizontally constrained
Scroll_Area and bounded focus reveal as DENSE. Root headings, status and actions
remain outside the settings viewport. No per-control size/font/spacing change,
Box compression change, clip expansion, new owner or library API is introduced.
DENSE composition is unchanged. Temporary observation code was removed.

FreeBSD Debug and Release full54 pass, each with 128 suites / 1,530 cases /
1,494,220 assertions; canonical tests, focused tests, 22 isolated failure lanes
per profile and SDK/consumer gates are included. All 55 logs, current source
hashes and binary hashes were rechecked. Receipt:
`build/tmp/dd03-basic-overflow-20261105/full/receipt.json`, SHA-256
`16b619cc9b73933743ce37a66c9358577e79751d1490c94268a2c405486fe400`.
The first temporary-observer build failed on an Ada reserved identifier;
the corrected observer build and final production build passed. No failed
build is counted as validation.

Release BASIC raw and idiomatic actual-input checks pass at Light/display1/
800x600 with receiver-observed native text96->192. Name editing, Manual,
Enable/Efficiency/Switch, checked Diagnostics across collapse/reopen, exact
keyboard Apply/Cancel and natural close are recorded. Idiomatic Diagnostics
is fully revealed by keyboard focus; reverse traversal reveals the top controls.
Independent image review confirms the corrected Diagnostics and action states.
Raw preserves its unpadded control styling; its narrow Name field shows the
trailing text, and its outer button focus outline remains clipped at the client
edge. Full Name storage and physical input are not inferred from still images.
The owned native processes are absent and source/binary fences passed.
Evidence with per-session artifact hashes:
`build/tmp/dd03-basic-overflow-20261105/evidence.json`, SHA-256
`7c776ad0b7fdf654636f6a761e1abf36a780cb4d8e9852bc78fc9c4144c0a554`.


FreeBSD Release DENSE raw and idiomatic also pass actual-input checks on the
same corrected implementation and native settings. Diagnostics focus reveal
and retained checks, reverse traversal, independent Details/Notes state,
List scrolling, exact Apply/Cancel and natural exit are recorded. The List
is clipped to its own viewport, without changing item text or row geometry.
Evidence: `build/tmp/dd03-basic-overflow-20261105/dense-evidence.json`,
SHA-256 `bf34e7d6f1da803dc2a9afb482cf7ea28e14e5b23d954ec1702d5341754c0d9c`.

The clean Linux counterpart was safely fast-forwarded to `81226e93`.
Its first full54 run failed one Causality assertion requiring exactly one
snapshot retry after native XCB capacity return. That failure is preserved in
`build/tmp/dd03-basic-overflow-20261105/full/receipt.json`, SHA-256
`f40e9355c2a7846149059d28b5fa3156579610dd9d085eacf53dfae003ed4020`.
The same-input recheck passes Debug and Release, each 128 suites / 1,530 cases /
1,495,913 assertions, including all 54 steps. Recheck receipt:
`full-recheck/receipt.json`, SHA-256
`d7579fc4c9730ea8c1e58be3be5224377e26538d69bc5fdd4b71f5c50fff32cb`.
A later pass does not establish that the first failure was harmless.

Linux Release BASIC/DENSE raw/idiomatic all pass their bounded input and
visual checks, including actual text96->192, checked Diagnostics retained
across collapse/reopen, independent Details/Notes values, List access through
item 10,000, exact Apply/Cancel and natural close. All 32/39/50/50 actions,
capture hashes, input fences and owned-process cleanup were checked.
BASIC idiomatic reverse traversal reached Balanced, not a proven return to
Enable. Aggregate evidence under the same Linux root:
`qualification.json`, SHA-256
`eaf62f32460f11c9bf5a2c7273ee83c8fcd290a38c7e456f093df64399dda490`.
These four-form results qualify `81226e93`, not later Channel source inputs.

### Publication-resume regression follow-through

Investigation found a concrete Command Channel ownership defect: ordinary
publication cleared the same resume-request bit used by a refused snapshot.
A deterministic standalone regression with the original consumer reproduces
this without a timing barrier: publish a ready command, refuse snapshot
publication, perform an empty ordinary publish, then consume the ready command.
The expected snapshot resume edge is absent. Test-only Debug is red at exactly
the new assertion (11 cases, 98 assertions, one failure). This proves the
ownership defect, not that the first Linux failure followed this exact schedule.

The correction separates ordinary and snapshot capacity requests while retaining
one coalesced resume edge. Failed notification is Consumer-local pending state;
a later real consumer opportunity retries only the notification for an existing
edge and cannot recreate an edge Session already consumed. No polling task,
unbounded queue, new manager or Session retry loop is introduced. Two regression
cases cover lost snapshot resume and failed notification/phantom-edge behavior.
The native assertion retains its condition and deadline and gains failure counters.
Debug and Release focused Command Transfer Failures each pass 12 cases /
132 assertions; Session_Event_Source each passes 18 cases / 132 assertions.
The notification regression also verifies outstanding-state finalize/reinitialize.
FreeBSD full54 now passes Debug and Release, each 128 suites / 1,532 cases /
1,494,256 assertions, including the focused, 22 isolated failure lanes per profile,
canonical and SDK/consumer gates. All 55 logs, 1,206 source inputs and binary
hashes were independently rechecked, with unchanged identity/dependency/shared
Demo fences. Receipt:
`build/tmp/dd03-capacity-resume-20261105/full/receipt.json`, SHA-256
`36f78189a212b13634cb77012a2053b37bfb90c5839872167636b7fe47f651de`.
The new tests add 36 assertions; the red scenario stops at its failed assertion,
so its partial count is not the baseline suite size. Prior receipts remain unchanged.

Linux `906ae267` full54 also passes both profiles, each 128 suites / 1,532 cases /
1,495,949 assertions. All 55 logs, 1,206 current sources and binary hashes were
rechecked. Receipt `build/tmp/dd03-capacity-resume-20261105/full/receipt.json`:
`1b6e01411eee9324eaf7c91f9b829a814f143d36e1de338c56150e8e2ec429ce`.

Both hosts rebuilt Release Demo and reran all four reference forms on the
corrected Channel inputs at Light/display1/800x600/native text96->192.
FreeBSD completed 37/28/42/52 actions; 38 new captures match the previously
reviewed RGBA pixels exactly. Linux completed 32/39/50/50 actions; 40 new
captures match the reviewed XWD originals exactly. Current input fences,
retained settings, DENSE independent state, exact Apply/Cancel, natural exit0
and owned-process absence pass. These are fresh executions, not promotion of
old input receipts. Linux BASIC idiomatic reverse traversal still proves
Balanced rather than Enable. FreeBSD's interrupted initial idiomatic session
recorded only the initial capture and timed out; that failed receipt remains
preserved and is not counted as a pass. Successful FreeBSD sessions use v2 names.
Aggregate evidence under each host's `build/tmp/dd03-capacity-resume-20261105/`:
- FreeBSD `native-v2-evidence.json` (422 artifacts), SHA-256
  `c070e9dfc344e91f216644bf1dbb9bba2f985dddb495127a73b2a6b688bb5b84`;
- Linux `qualification.json` (455 artifacts), SHA-256
  `92271205a76d889b9a963e91207d48542ffaf53f76469967ce723e3b877197af`.

**Previous next: C3f reference-form client-size acceptance (now exercised).** Use actual observed
native resize 800x600 -> 640x480 -> 1200x900 -> 800x600 at text200%, checking
keyboard reachability, retained edits, DENSE independent List/Details/Notes,
Apply/Cancel and restoration. The existing temporary controller's fixed-size
guard must admit only these explicit geometries; do not change product geometry
or create a general harness. Resize request success is not observed acceptance.

Dark reference-form selection is not currently exposed: reference flags are
single arguments, new Windows start Light, and XCB XSettings does not select
Theme. The general Demo Dark/text/client campaign is already qualified and
repeating it would not close this reference gate. Actual XSettings display scale
is integer1/2; DPI144 is text150%, not fractional display evidence.
Dark/fractional/physical acceptance and long-run retention remain independent
open gates. No whole-DD completion is claimed. Nimf, Clair and Cim remain unchanged.

### Previous pause checkpoint

**Previously paused for Input-Context Outside Dismissal (2026-11-05).**
The following evidence describes that earlier stop, not the current task.
The preceding scroll-work WIP commit is `8ac4209f`; it preserves the hidden
Field numerical Candidate correction and its detailed resume in
[Scroll Input Latency](scroll-input-latency.md#current-checkpoint).
The correction's FreeBSD full54 receipt is
`build/tmp/scroll-input-latency-v1/hidden-field-candidate-full-v1/receipt.json`
(`ebc4b69de752de7e1a7a68f57d01d80fba3c681f6c6889ab1365af90aaae5f58`),
with 128 suites / 1,530 cases / 1,494,220 assertions in each profile.
Linux full54 now also passes on `8ac4209f`, each profile with 128 suites /
1,530 cases / 1,495,913 assertions. Receipt:
`build/tmp/dd03-reference-release-linux-v1/full-v1/receipt.json`
(`0ef80b04debcd76807853225dcbc6692f63cf940ee4b0b580e58ba28749b822a`).
All 55 Linux logs, 1,204 current sources, 421 dependency artifacts, two unit
binaries, driver and clean identity were independently rechecked; both owned
supervisor/driver processes are absent.

FreeBSD Release BASIC raw and idiomatic input/cleanup witnesses completed at
800x600, Light, display scale 1 and real XSettings text 1->2. Captured states
show Name editing, Enable/Efficiency/Switch changes, Manual selection,
retained Diagnostics across collapse/reopen, exact Apply/Cancel reports,
Tab/Shift-Tab/Space operation and natural close. The raw narrow Text_Field
scrolls its entered text horizontally; Home exposes its beginning.
Receipts under `build/tmp/dd03-release-reference-v1/` are:
- `basic-raw-v1/receipt.json`:
  `a7107623115381f3b6cd645b4973c1b6a58ea20cf301d4425c3b8b0e1316cd71`;
- `basic-idiomatic-v1/receipt.json`:
  `a4917625511da64c9b206e0c68c3150ae8b9fde557f3efb65b0050033689f97e`.
Independent image review found an OPEN visual defect in the idiomatic form:
the expanded Enable diagnostics checkbox and text are clipped along an internal
horizontal boundary near y=480. This is visible in expanded and after-apply
captures, not the 600-pixel capture edge. The raw form does not show this cut.
No cause or correction is established; input success is not visual acceptance.
Both tool terminals exit zero; source/build fences, artifact hashes, native
cleanup and session-lease release were verified. Process receipt
`input_verified=false` is not itself a visual-pass claim; the named captured
states provide the separate semantic evidence.

The same current FreeBSD Release DENSE readiness witnesses pass through
`failure_case_passed`, not normal-input `passed`: close-before-192 exits
naturally with zero (`8b34a35f3afd020fbb45f39ba38568ed31a91bf8170dd7869704db5b760feee7`);
no-192-publish reaches the exact native timeout and exits with one
(`cac9522be7715422ced93f52e2774e79059213c4ce7b2dbeef511c634975cc09`).
Both helper terminals exit zero with unchanged fences and completed cleanup.
The immutable current build proof is `committed-native-input-v1.json`,
SHA-256 `b955f26fd03a35c991bf57b15fc76cc167eb293017ad0a4e75db135741bdbe10`.

**Resume only when DD is reactivated:** refresh clean HEAD and all proof inputs,
then reproduce and structurally diagnose the idiomatic Diagnostics clipping
before accepting that form. Finish the two FreeBSD Release DENSE actual-input
forms and the Linux Release four-form native campaign. Do not reuse a proof across changed source
or binaries without reconciling them. Dark/fractional/physical acceptance and
long-run retention remain separate open gates. Two BASIC forms and negative
readiness witnesses do not complete the four-form matrix or the DD roadmap.

**C3e Grid and reference-form correction qualified on FreeBSD and Linux
within the recorded scopes (2026-11-04).**
The continuing dense-form investigation exposed a separate Grid contract
mismatch: children were measured against the whole finite Grid width but
arranged into narrower tracks. A nested Column/Form could therefore select
a different wrapping or stacking height during arrangement and overlap
its following Expander. Clipping List ink does not correct this ancestor
measurement error or establish that every control remains reachable.

Grid now derives finite child measurement constraints from its weighted
tracks, spans, spacing and padding. Legacy preparation freezes the scalar
inputs needed across child callbacks; Prepared capture freezes all six
qualified cells before capturing their Button candidates at the same
input-track constraints. Initial, measurement and publication stages all
remain. A later allocation does not rewrite the captured measurement
input. Unbounded inputs, hidden-cell behavior and the existing Prepared
admission grammar remain bounded by their existing contracts.

Regressions retain an actual nested Form/Expander witness, finite-track
edge cases and independent native Button/Label measurement oracles. The
original Scroll quarantine resource and destruction-target assertions
remain unchanged after capture alignment. The obsolete whole-Grid-width
oracle was replaced with independently calculated input-cell measurement;
a separate 240-unit input / 720-unit allocation lane preserves the proof
that final allocation does not cause measurement reflow. The intervening
failed focused runs remain evidence, not passes; the earlier Linux List
paint RED and its correction history are retained below.

The DENSE left control group now has its own Scroll_Area and focus
reveal, independently of the List viewport. The raw DENSE form also
exposed a truncated essential synchronization label in its default Row at
200% text. It now uses ordinary default Column groups for Name/value and
synchronization Label/Combo, without shortening text or adding per-control
sizes. BASIC raw keeps its Row; idiomatic composition keeps its Form.
The original raw clipping observation remains a failure, not a pass.

The first focus-wrapper native attempt was cancelled after the shared
Demo binary changed externally (`dba4ef72` to `397be49c`), without source
drift. Its owned processes were confirmed absent and it establishes no
input pass. Subsequent validation uses the supported `GUIYOM_BUILD_ROOT`
private build root; the shared `397be49c` binary was not overwritten.
The earlier Grid full-v1 receipt `39bcdbd4` remains a distinct predecessor.

Final FreeBSD full regression passes all 54 steps in Debug and Release,
each with 128 suites / 1,530 cases / 1,216,487 assertions. Receipt:
`build/tmp/dd03-dense-isolated-v1/full-final-v1/receipt.json`, SHA-256
`0aefcfb6ed32d7a81f004167f5ad9b47535ecf0d431b9cc4cc97e4a7146e0329`.
The measured input contains 1,204 sources (map prefix `e3015d`), with final
Demo source prefix `5c03309e` at the working baseline `c333f73f`.
Source, private binaries, dependencies and shared-Demo fences are verified.

Actual FreeBSD Debug DENSE raw and idiomatic input/visual checks pass at
800×600, display scale 1 and text 200%, including retained Name/Details/
Notes edits, Manual Combo selection, Diagnostics collapse/reopen, keyboard
reveal of upper controls, independent List scrolling, Apply/Cancel and
normal close. The raw receipt SHA-256 is
`c395da4f47dc5943037aff82fd91eff3efc54e666a5cd4a51f2023f99b40e519`;
its assessment is
`ff05c1897ac9a204fad27af5f9d9e43a073fcdefa0a50659a591cd1fdc2b4754`
with 128 artifacts. The idiomatic receipt is
`7d8bee134c21c183c5477c0657a36d2ebeb42e4dc5f3c0e66d4e18387d8bc8b0`;
its assessment is
`eb797ecae1f3310fb76a239dd445f04491a56421381fc34995858e5b900de7a8`
with 147 artifacts. These observations do not imply Release native input
or physical-user acceptance.

Final FreeBSD Debug BASIC raw and idiomatic checks also pass at actual
200% text, with 74 artifacts each. Raw retains its original Rows;
idiomatic Form wraps the long label readably. Both verify Enable,
Efficiency, Switch, Name editing, Manual Combo selection, checked
Diagnostics state across collapse/reopen, Apply/Cancel and natural close.
Raw receipt/assessment SHA-256 values are
`0a708160ca7d33438ddf6b71f99cf89244ad8922b56621cf9d8fc5453a25aed2` /
`fc307df0b6073e8ac47a0995d2b2a9d3b2795f52f5db3cd5fb511955757a6877`;
idiomatic values are
`1102a60985c121e7ca5a76844e6760b96f007623d866becd30643e2b79783386` /
`a2a96d660fac17c0a1f9f0672ee65e815e255c06fd5c0f1f5f38f74f9dced6c1`.

Both current DENSE failure cases pass in Debug and Release (four
witnesses total):
close-before-192 exits naturally with zero; unpublished-192 reaches the
exact native timeout and exits with one. None publishes 192. The campaign
SHA-256 is
`2a2f2ac353a61105a35e651f9a50a21f28b6ba6362fec56138e8e8f396e027aa`.
All 52 artifacts and owned-process absence were verified. The initial
aggregation wrapper incorrectly required a normal visual-pass field;
that failure is preserved. Corrected aggregation verified the completed
witnesses through `failure_case_passed`, without rerunning them. Expected
failure evidence is not a normal native input pass.

The preceding FreeBSD qualification covers both-profile full regression,
four Debug actual-input forms and both-profile failure witnesses.

Linux qualification is complete on implementation commit
`d865c3995fec35d6d78a3e320bf113233a38c9cc`. Its isolated full regression
passes all 54 steps in Debug and Release, each with 128 suites / 1,530
cases / 1,218,157 assertions. Receipt:
`build/tmp/dd03-dense-isolated-linux-v1/full-final-v1/receipt.json`, SHA-256
`f3316905afc4decbba8f4f0923c45349847d469039f09dd69efd323d3197a008`.
Verification proof SHA-256:
`425cbe8e997c3a886120dcf41a1f87c12a39d6419f7fba8169cf38378dc420d3`.
The measured 1,204-source map is
`7dd490a0f84c6ad027dafbf94f189fc0b0b687465ec03aea10e036c572c81086`;
421 dependency inputs and current evidence were verified.

Linux Debug actual 200% text DENSE raw and idiomatic input/visual checks
pass, with 106 and 124 artifacts respectively. Raw exposes all left-side
controls without needing left scrolling; idiomatic keyboard focus reveals
controls in both directions. The recorded input, state-retention and
normal-close checks match the bounded FreeBSD campaign. Raw receipt and
assessment SHA-256 values are
`1cccf1a828e2f796b5cdfcc6391a97c3908169f7c365f29f07287b9b8b8c5d7b` /
`07da52d002e91e06d2fa858419bcdd134f625b3d47d6444ff159e879f0a03fef`;
idiomatic values are
`66d328a2f3462503437a5ce25d560f7060d868f9743ba563de5d143d6b4b46c9` /
`3b5c78d8bb9ce36cde36d1e82125c98f90f2efc4097ae29165ba6ba4dfbdad46`.
Terminal artifact hashes, action/image associations and absence of owned
processes were verified. These results do not establish cross-platform
pixel equality or Release actual-input coverage.

Linux Debug BASIC raw and idiomatic actual 200% text checks also pass,
with 72 artifacts each. Captured controls and labels are readable; Name
editing, Manual Combo selection, retained Diagnostics state through
collapse/reopen, Apply/Cancel and natural close are verified. Raw receipt
and captured-image assessment SHA-256 values are
`92716ae92b1f5c9775597aee649ce464471bdcb90078f8f3667e8ff95bb0190e` /
`b316897489724d646e4837f0bb3ad0987b7ae4370a316683ae7fe4b62fc67b6b`;
idiomatic values are
`25c473281c6bccee70773683881c2e503944a1855ea35736ef041c958db6a464` /
`791ff9568fad0878c688c66b120b522f8a5c2e2c43b081ac448412b67e4d7acb`.
Action/image hash binding and owned-process absence were verified. The
Linux captures were reviewed on FreeBSD; this is not a claim that the
native sessions ran there or that Release actual input was exercised.

Both DENSE failure cases pass in Debug and Release (four witnesses
total), campaign SHA-256
`f921b231dbe1d51afbfdb25f8cb85c7a73f12d974013a57cc753415cb0ffca4d`.
Close-before-192 exits naturally with zero (14 artifacts per profile);
unpublished-192 reaches the exact native timeout and exits with one
(12 artifacts per profile). All four report `failure_case_passed`, publish
no 192 and contain no campaign errors. These expected failures are not
normal native input passes. All artifact hashes, the current 1,204 sources,
421 dependencies and ten private artifacts were verified. The shared Demo
remained unchanged; all owned supervisor, Demo and Xvfb processes were
confirmed absent, and implementation HEAD was clean.

This closes the current bounded DD unit on FreeBSD and Linux: both-profile
full regression, four Debug actual-input forms and both-profile failure
witnesses. Historical failures and predecessor results remain preserved
above. Release actual-input coverage, physical acceptance and whole-DD
completion are not claimed. After the final documentation commit and
clean Git-status check, DD work stops and the next user-ordered task is
Session Lifecycle Observation implementation. Remaining DD matrix and
retention gates stay open.

### Previous C3e List correction qualification

**C3e bounded native 200% text List correction qualified on FreeBSD;
Linux correction pending (2026-11-04).**
The Linux continuation of the four reference forms exposed a genuine
DENSE idiomatic defect at Light/display-1/text-2/800×600. Its AUTO List
rows use the documented single-line default-font metric, while the Demo
adapter's Label used finite-width Word wrapping. The resulting paragraph
was taller than its row and painted into neighbouring rows. A second
settled capture was pixel-identical to the initial failure; widening the
List through Manual Combo selection removed wrapping but was diagnostic,
not a correction. The failed session and its assessment remain preserved:
`build/tmp/dd03-reference-text2-linux-v1/native-red-assessment.json`,
SHA-256 `b65ca17a79d1f3a8d8bed114a650f95bb25efbde408ecc629e2765604f41070a`.
The other three Linux forms passed actual input inspection. A process
receipt alone does not qualify the failed fourth form.

A test-only FreeBSD baseline then reproduced exactly one assertion
failure in `Uniform List rows isolate multiline paragraph paint`, with
127 other suites passing. Its actual Skia paragraph exceeded the fixed
row, and the failed assertion was the effective row/viewport clip, not
a fabricated geometry or missing paragraph. Receipt SHA-256 is
`dcbb97dd7500f673328b9ffb9054fd1bb734bafc4d5ce206daaa82f5d8e493ba`;
manual failed-record verification is
`build/tmp/dd03-reference-text2-v1/list-row-red-v1/run-v1/manual-verified.json`,
SHA-256 `fa942cf59a0b035fcf1f796148c21d01e093cddaf36ff7642cd8aa32fe86c10b`.

The correction retains Label wrap intent at construction and through
`set_wrap_mode`, with Word unchanged as the default. Ordinary and Prepared
paths consume the same intent and reject stale receipts after a change.
The shared Demo_Adapter, used by the reference forms and gallery, selects
the existing Text_Layout None policy: no soft wrapping, with explicit line
breaks preserved. It does not shorten item
strings, invent ellipsis or enlarge row height or application width.
Separately, List child ink is clipped to allocated row intersected with
viewport through the existing retained-child traversal. This adds no
model scan, per-item retained policy or variable-height index. Generic
List does not rewrite adapter-owned Label intent.

Three added regression scenarios cover effective clipping with real
paragraphs/partial rows/zero viewport, native Word/None/explicit-line-break
geometry, and ordinary/intrinsic Label receipts including no-op setters,
reentrant mutation, failed preparation and factory rebind. Independent
source review is complete. Frame/scrollbar geometry and the user's logo
remain unchanged.

The corrected FreeBSD Debug and Release builds pass all 54 full-regression
steps, each with 128 suites / 1,529 cases / 1,215,491 assertions. Label is
78 / 89,484 and Density is 49 / 1,006,822. The verified receipt SHA-256 is
`a9ad2b69d16c19f984fe456957d208b58a0aa65f7ff1830d250e064ba304396f`;
the final verification proof SHA-256 is
`22473d728c13cbbedd8230684307ff71e9d0c5a44c558dc11b0ee18d1c379112`.

All four corrected FreeBSD Debug reference forms pass actual 200% text
input and direct visual inspection at an 800×600 client, then close
naturally with exit zero. Common controls include Manual Combo selection,
Apply/Cancel, expansion, Space activation and Tab/Shift-Tab traversal.
Dense forms also retain independent Details/Notes edits through pointer
and Right-key tab switching, List selection/paging/rebinding, and readable
indices after returning to the narrower Automatic composition.
The corrected native receipt SHA-256 values are:
- BASIC raw: `8d68d5e1d9d3027d0a7a7560a95c1788ad1c596eed18964637f72f12c9d7607a`.
- BASIC idiomatic: `2d048b23fcaa62029dbd965447bfd13a92bed70242517d48ec7011fbe089b02c`.
- DENSE raw: `4fcd34d2953cd741eafa84c088799b2d237abf6effe8f6c3c7033b938aa081a7`.
- DENSE idiomatic: `e131c8e02ae21c0c72351605afad183f07a35574916089b4be4cf3f61bc9d126`.

Both profiles also pass the corrected close-before-192 and unpublished-192
failure cases: natural exit zero for early close and natural exit one for
the exact observation deadline, with no 192 publication. These expected
failure witnesses are not normal input passes. Artifact, binary, all 1,203
source inputs and owned-process checks are sealed in
`correction-native-process-verification.json`, SHA-256
`4c876903c9c4ea0299be4d1de7cf6ff855ae65d951ea2b67cc213ab00c7999c8`.
The measured source map remains unchanged across this verification.
FreeBSD correction qualification is complete within these recorded scopes;
Linux correction qualification remains pending. Both-profile regression
and failure checks do not establish Release native input coverage.

The observer-only b72d4a7b Linux baseline separately passed all 54 steps,
with 128 suites / 1,526 cases / 1,217,113 assertions in each profile.
Its receipt is `build/tmp/dd03-reference-text2-linux-v1/full-v1/receipt.json`,
SHA-256 `6de21d0599554000d0a4ca2e9d8f320825df31928cbdaa7c02d3fceb960249d2`.
All 1,203 sources, 421 dependencies, two test binaries and 55 logs were
rehash-verified. Both Linux profiles also passed close-before-192 and
unpublished-192 deadline cleanup. These baseline results do not establish
that the subsequently changed correction passes.

The existing retained-child snapshot allocation-failure ownership path
also remains a separate bounded follow-up; it is not changed by this
row-clip and Label-intent correction.

C3f client-size changes, remaining font/Theme/display/native conditions,
physical acceptance and retention stability remain separate open gates.
No whole-DD completion is claimed.

### Previous C3e observer qualification

**C3e native 200% text reference-form qualification on FreeBSD;
Linux pending (2026-11-03).**
The opt-in Demo observer `GUIYOM_DD03_REFERENCE_TEXT_PROBE=200` is
restricted to the four sole-flag BASIC/dense reference modes. Through the
native event loop it observes public Scale_Set values at text DPI 96 and
192, with display scale 1 and an observed 800×600 client. Publication of
XSettings alone is not the delivery oracle. Each observation phase has a
ten-second deadline. A new close flag on the existing application lifetime prevents
entering the main run again after a close received during observation.
Without the opt-in, default Demo behavior is unchanged. No Widget sizing,
style, font or layout policy changes are introduced.

FreeBSD Debug actual input and direct inspection pass in all four forms
at Light/display-1/800×600 with independent text scale 1→2. Sixteen images
per BASIC form and twenty-three per dense form cover name editing,
checkbox/switch and radio changes, Manual Combo selection, expanded
options, diagnostics, Apply/Cancel reports, collapse, Space activation and
Tab/Shift-Tab focus. Dense checks additionally cover List selection and
track paging, independent Details/Notes edits and pointer/Right-key tab
selection. All four windows close naturally with exit zero. Their owned
processes are absent and all recorded artifacts are rehashed. BASIC
baseline PNGs remain byte-identical to C3c. The visual assessment is
`build/tmp/dd03-reference-text2-v1/freebsd-visual-assessment.json`, SHA-256
`8696a6e420928e0c46fdb233b576bbfef444785d3758abb126566df9f5c21eae`.
It links each receipt and inspected image count separately from native
marker delivery; markers alone do not assert completed painting.

Both FreeBSD profiles also pass the two bounded failure cases. A native
close before publication of 192 exits naturally with status zero; leaving
192 unpublished reaches the explicit observation deadline and exits
naturally with status one and the expected diagnostic. Signals, outer
watchdog expiry or cleanup termination cannot qualify either result.
These are expected-failure witnesses, not normal input PASS receipts.
Under the same unit, receipt SHA-256 values are:
- `failure-debug-close-v1/receipt.json`:
  `d7da770f99d7d2bce93a5961e41fa3cf0bd0665a5beb58ad0558e5881db09617`.
- `failure-debug-timeout-v1/receipt.json`:
  `62710817a434f6a603e5716c3a4c49f045584e5d1aaa49aa8f9ef9940140d011`.
- `failure-release-close-v1/receipt.json`:
  `785af12d2fa49a1cba7ddb4fc91117d87ba831b4794e5554e534461861a6b0a6`.
- `failure-release-timeout-v1/receipt.json`:
  `7e855fdc7520f593e80a160ce3b0388a0e4b539e0f782aae0e5a5934ef73221b`.
All evidence and input fences are rechecked and owned processes are absent.

FreeBSD Debug and Release pass all 54 full-regression steps:
`build/tmp/dd03-reference-text2-v1/full-v1/receipt.json`, SHA-256
`37ac19f134f712db85b2fdade10a8511c469440477792253c484d03b83022b93`.
Each profile passes 128 suites / 1,526 cases /
1,215,443 assertions; Density is 49 / 1,006,822
and Label is 77 / 89,470. Independent verification rehashes
1,203 source inputs, four dependencies, both test binaries, 55 logs and
the driver. Repository identity and input fences remain unchanged.
The measured source map is
`6755387c17f2e718b998004cf668859bae09d354ea48e87cb781336f9e310402`.
Both-profile regression does not establish Release native input coverage.

Linux qualification remains pending. The next bounded native condition is
client-size change at 200% text, preserving state and essential-control
reachability with actually accepted geometry distinguished from requests.
These machine-driven observations do not establish physical acceptance,
Release native input, the remaining font/Theme/display/client-size matrix,
new cross-toolkit parity, retention stability or whole-DD completion.

### Previous C3d qualification

**C3d bounded dense native reference-form qualification on FreeBSD and
Linux (2026-11-03).**
The Demo adds `--dd03-reference-dense-raw` and
`--dd03-reference-dense-idiomatic`, each used as the sole argument.
A shared internal builder preserves BASIC and extends its complete
inventory with a simultaneous default-AUTO List backed by 10,000 items
and Details/Notes tabs, each containing a Label and Text_Field. Raw mode
adds no corrective sizing/style settings. Idiomatic mode retains BASIC's
semantic composition settings and adds body/dense-column gaps of 16 and
tab-page gaps of 8. No explicit grow, item height, control size, border,
color or corner-radius adjustment is introduced.

FreeBSD Debug native inspection and input checks pass for both dense forms
at an observed 800×600 client, display scale 1, text DPI 96 and default
Light. Twenty images per form record the BASIC interactions plus List
paging, retained Details/Notes text, and pointer/Right-key tab selection.
Both windows close naturally with exit zero. BASIC raw/idiomatic smoke
checks retain initial/Apply/Cancel images, and their initial root PNGs are
byte-identical to C3c. Owned processes from all four sessions are absent
and recorded artifacts are rehashed. Visual evidence is
`build/tmp/dd03-dense-reference-v1/freebsd-visual-assessment.json`, SHA-256
`9ba4e843248b4e9f3aeb4a4993ef2f4ea9eb10dfa77fa4958178921b4de62a3d`.
The raw receipt SHA-256 is
`04b62abae5e65f854b979ae2ed632bfdfe84b609700267782fad4d8b31da6f95`;
the idiomatic receipt SHA-256 is
`ba06b9734229985862aabf92876fd32a96ce03ba73c2b681b5e743a9e5b4e854`.
They are retained under `build/tmp/dd03-dense-reference-v1/` in
`dense-raw-input-v2/receipt.json` and
`dense-idiomatic-input-v1/receipt.json`, respectively.

FreeBSD Debug and Release pass all 54 full-regression steps:
`build/tmp/dd03-dense-reference-v1/full-v1/receipt.json`, SHA-256
`9515796628492f6e2f8a56589df36daf04ceef2eb4964b7620e33a7bb09aa009`.
Each profile passes 128 suites / 1,526 cases / 1,215,443 assertions;
Density is 49 / 1,006,822 and Label is 77 / 89,470. Independent rehash
verification passes against 1,203 source inputs and four unchanged
dependencies, with measured source map
`21da34cfdb7fb4424ac6833701917a20147569a52cf2e3e4849eccbe88da565d`.
The full-regression process exits zero. Both-profile regression does not
turn the Debug input witness into a Release input claim.

An initial build failed on a redundant Tab import warning; removing that
import did not alter behavior, and the failed run is preserved.

Linux qualifies the same two dense forms on commit
`1ff1f5b82cee8d55becfab64392a3059b97ec5ab`. Debug native input
and direct inspection of twenty images per form pass at an observed
800×600 client, Light, display scale 1 and text DPI 96. Both windows close
naturally with exit zero, with Demo/Xvfb cleanup zero and owned processes
absent. The raw receipt is
`build/tmp/dd03-dense-reference-linux-v1/raw-input-v1/receipt.json`, SHA-256
`0e96f0e7e7678440ad5f6291e02e6e443d4bc1e8610b21199685a0a9f1e4ddbf`;
the idiomatic receipt is
`build/tmp/dd03-dense-reference-linux-v1/idiomatic-input-v1/receipt.json`,
SHA-256 `932837f31265d57d8afa91cc662e3092a98861af72b1d5d0df46d07cc970ef39`.
Original XWD captures and lossless PNG inspection copies are linked by
hashes. The visual assessment SHA-256 is
`e76bb22896f4632adca607a400e74675887a81b1c7e4c1de4163ebd86f537a37`.
One raw controller command used an unadmitted key spelling and was
rejected before injection; the corrected key and separately named capture
pass. The failed command and missing-capture conversion attempt remain
preserved, without a production correction or weakened acceptance check.

All 54 Linux Debug/Release full-regression steps pass:
`build/tmp/dd03-dense-reference-linux-v1/full-v1/receipt.json`, SHA-256
`f89838e576bf15f177b72c9899205f88acd97762acba16ec46b6a535d46e59cc`.
Each profile passes 128 suites / 1,526 cases / 1,217,113 assertions;
Density is 49 / 1,008,499 and Label is 77 / 89,470. All 1,203 source inputs,
421 dependencies, both test binaries, 55 logs and the driver are rehashed.
Repository identity is unchanged and the owned job exits zero. The measured
source map is
`da4037139f0c3f3aff314ba861235cef2d9339e88f8c987abf2f614edb2d71f4`.
Both-profile regression does not imply Release native input coverage.

The next bounded native gate is actual 200% text reflow and essential-
control reachability in the four BASIC/dense reference forms. It must
observe receiver-delivered scales separately from XSettings publication;
existing shared-Form matrix evidence is not a substitute for native input.
These machine-driven observations do not
establish physical user acceptance, the remaining font/Theme/scale/client-
size matrix, a new cross-toolkit comparison, retention stability or
whole-DD completion.

### Previous C3c qualification

**C3c bounded BASIC native reference-form qualification on FreeBSD and
Linux (2026-11-03).**
Two explicit Demo modes construct the same BASIC inventory in separate
native windows. Raw mode uses ordinary defaults without corrective style
settings. Idiomatic mode uses Form composition and seven explicit semantic
composition setters. Apply and Cancel report their clicks through visible
status text; neither claims saved-settings semantics. The default gallery
is unchanged.

Run `guiyom-demo --dd03-reference-basic-raw` or
`guiyom-demo --dd03-reference-basic-idiomatic`. Each flag must be the sole
argument; combining either with other Demo modes is rejected. These are
reference-form entry points, not replacements for the normal Demo gallery.

FreeBSD Debug native input and visible-result checks pass for both forms
at an observed 800×600 client, display scale 1 and text DPI 96. The raw
input receipt is
`build/tmp/dd03-basic-reference-v1/raw-input-v1/receipt.json`, SHA-256
`846a9fe09543d7a9bcd6cd783a5acc36ba62349700ce4d0ef5afeac8703d0c1e`;
the idiomatic receipt is
`build/tmp/dd03-basic-reference-v1/idiomatic-input-v1/receipt.json`, SHA-256
`1ef4b81c694687cc582fc080d7e5d632e88af4a4843bf73aee0445a58729408d`.
Independent inspection of each initial image and thirteen resulting states
confirms visible name entry, toggles, mutually exclusive radio selection,
Combo selection of Manual, expansion/collapse, Space activation, Tab and
Shift-Tab focus movement, and Apply/Cancel status reports. Both windows
close naturally with process exit zero; owned Xvfb cleanup and source,
artifact and evidence hash checks pass. Earlier initial-only captures used
forced termination and do not qualify native input or natural WindowClose.

FreeBSD Debug and Release pass all 54 full-regression steps:
`build/tmp/dd03-basic-reference-v1/full-v1/receipt.json`, SHA-256
`ba7a8ba3c80b9ca53cb52d8aa28562eb3dba5024472adf09defcec6473b4e700`.
Each profile passes 128 suites / 1,526 cases / 1,215,443 assertions;
Density is 49 / 1,006,822 and Label is 77 / 89,470. All 1,203 source inputs,
four dependencies, current binaries, logs, driver and repository identity
pins are rehashed; the owned job exits zero and Xvfb cleanup passes.
The measured source map is
`883e81993e0ae60c6e3e9bd74f538a184442dd59cb9cb108353ad024771f9968`.
The separate visual-evidence verification links the Debug input observations
to the same source and current Demo binary, with the initial and thirteen
result images per form, tool/artifact pins and natural-close results rechecked. This does not
turn the Debug input witness into a Release input claim.

Linux qualifies the same bounded BASIC forms on commit
`36b65e3d8f11e2c05bce2d4d5be854e313c8eec2`. Debug native input
and direct inspection of the initial and thirteen result images per form
pass at an observed 800×600 client. The raw receipt is
`build/tmp/dd03-basic-reference-linux-v1/raw-input-v1/receipt.json`,
SHA-256
`6683d30cd6ccdf8c09a829b7a577685929e5ed95feee56c535f6d20c6d8d3d6b`;
the idiomatic receipt is
`build/tmp/dd03-basic-reference-linux-v1/idiomatic-input-v1/receipt.json`,
SHA-256
`e56a94ad02d426ea380affaaaa4a6625d926e84959ca4c013a948ad0a6caa09f`.
Both windows close naturally with process exit zero and owned Xvfb cleanup
zero. Original XWD captures, lossless PNG inspection copies and their hashes
remain separate from the visual assessment; no additional image tooling was
installed. The visual assessment SHA-256 is
`fccc7232185620659b4b72f046baac1ae602b2d73d1bc0bf1ef0a8c0edbc91a8`.

All 54 Linux Debug/Release full-regression steps pass:
`build/tmp/dd03-basic-reference-linux-v1/full-v1/receipt.json`, SHA-256
`f9898004dff93af0aef63696a5e40f64a41744954894216bafe99938816bcd9c`.
Each profile passes 128 suites / 1,526 cases / 1,217,113 assertions;
Density is 49 / 1,008,499 and Label is 77 / 89,470. All 1,203 source inputs,
421 dependencies, both current test binaries, all 55 logs and the driver
are rehashed. Repository identity is unchanged and the owned supervisor is
absent. The measured source map is
`15037891420b455cc82c06c7f8cbb6fa2ed55ce6e12ade1a719f09dd4ff5cd3a`.
Both-profile full regression does not turn the Debug input witness into a
Release input claim.

These machine-driven native observations do not establish physical
user acceptance, all-scale or representative typography coverage, a new
cross-toolkit comparison, retention stability or whole-DD completion.
The next reference composition adds a List viewport and tabs to the BASIC
inventory; remaining DD-03 conditions retain their existing scope.

### Previous C3b qualification

**C3b bounded control-constructor cleanup qualified on FreeBSD and Linux
(2026-11-03).**
The native reference-form prerequisite now covers Button, Check_Box,
Switch and grouped Radio_Button construction. The existing static-runtime
allocation ledger reproduces constructor cleanup failures on both FreeBSD
profiles before the four production exception-cleanup corrections:
`build/tmp/dd03-widget-constructors-v1/red-v1/receipt.json`, SHA-256
`ebbd7da33c8d2bfd9d861049ef195472ea32891ea1b772a1cbf47926841a6755`.
All 54 expected-outcome steps are verified; the RED receipt is not a passing
constructor qualification. Source, binary, log and dependency pins are
rechecked. The previously corrected Expander remains GREEN at all four
selected allocation faults.

Button, Check_Box and Switch each record four malloc allocations and six
mutex attempts. Their faults two and three retain one allocation and three
locks; fault four retains three allocations and six locks. Group creation
plus Radio_Button construction records five allocations and nine mutex
attempts: faults two/three retain one allocation and four locks, fault four
retains three allocations and seven locks, and fault five retains four
allocations and seven locks. Fault one is GREEN in each lane. These are
tracked obligations, not byte totals. Every observed allocation ordinal is
selected within the existing eight-ordinal bound; grouped Radio coverage
includes the Group lifetime rather than treating it as an unrelated object.

Four constructor-local cleanup corrections applied after this RED pass
both-profile native GREEN validation:
`build/tmp/dd03-widget-constructors-v1/green-v1/receipt.json`, SHA-256
`2542209e5e04d97abe9cb76bb280ad44729ac9a6ab7e8f73c910aa1f5698536f`.
All 58 steps pass: per profile, build, five constructor censuses, 21 selected
allocation-fault lanes (4 + 4 + 4 + 5 + 4), and existing control-25/factory-7
lanes. Every selected fault returns to the tracked baseline with recovery.
Current source, native evidence, both runtime archive pins and six static
link maps are verified; the measured 1,203-input source map is
`b1b6e7e78d8153d332e16af7b0c5024475a8676ce5953c2e355e087419a22bf3`.
The runtime proof is
`build/tmp/dd03-widget-constructors-v1/runtime-proof.json`, SHA-256
`8673f04e7da3805052ac04437802d5c7193611fa5c3aa4b98cbb86061178d5a6`.
FreeBSD Debug and Release also pass all 54 full-regression steps:
`build/tmp/dd03-widget-constructors-v1/full-v1/receipt.json`, SHA-256
`7f1f2e67f0a46f662818b511420b57aa456386fb01d1507bc0afaa3d49275f3f`.
Each profile passes 128 suites / 1,526 cases / 1,215,443 assertions;
Density is 49 / 1,006,822 and Label is 77 / 89,470. All 1,203 source inputs,
four dependencies, current binaries, logs and driver pins are rehashed
against the same measured input map; the owned job exits zero and Xvfb
cleanup passes.
The change is constructor cleanup only, without a UI policy, SDK surface or
general observation framework. The existing ledger's pre-fault baseline and
resumed-recovery scope remains bounded: it is not whole-process heap or
post-fault allocation coverage, mutex-failure injection, or proof of safe
release after destructive-cleanup uncertainty. Native reference-form and
remaining DD acceptance gates stay separate.

Linux Debug and Release also qualify the bounded correction on commit
`857f9a58b1c67a65d22eed27a1ce5e54ca879c34`. All 58 native steps pass,
including the same 21 selected allocation-fault lanes per profile;
the native receipt SHA-256 is
`e4d7950c04f705172188fb9caab5722fe8314a769023b77ac6433aa79300117f`.
The static-runtime proof SHA-256 is
`6ebd20ead85008cb0911ddea9ef95d4a883268a5c16f319f962a14d2efdaca41`;
it checks six link maps, six ELF binaries and both installed runtime archives.

All 54 Linux full-regression steps pass:
`build/tmp/dd03-widget-constructors-linux-v1/full-v1/receipt.json`, SHA-256
`3b2cf11c6c24892c3a56770127f7ce002016ee0da1525fd4b7e921dbec853552`.
Each profile passes 128 suites / 1,526 cases / 1,217,113 assertions;
Density is 49 / 1,008,499 and Label is 77 / 89,470. All 1,203 source inputs,
421 dependencies, current binaries, logs and driver pins are rehashed,
along with repository status and index checks. The worktree is clean and
the owned supervisor is absent. The measured source map is
`e904c2c065e0aaa55b2c9cb9d86fbb184dc705590a0939b1a0b15bc9b5d3b8fb`.
This closes bounded C3b cross-host constructor-cleanup qualification only.
The actual BASIC native reference forms remain the next separate work;
physical acceptance, retention and other remaining DD gates are not closed.

### Previous C3a qualification

**C3a bounded Expander constructor cleanup qualified on FreeBSD and Linux
(2026-11-03).**
Preparing the native reference form exposed a missing exception-cleanup path
in Expander.create. The native allocation-ledger regression reproduces the
failure on both FreeBSD profiles before the production correction:
`build/tmp/dd03-expander-constructor-v1/red-v2/receipt.json`, SHA-256
`bda921e78228a48c0d634ed903b07c90e41fcf22251e2502844e418151106848`.
Each constructor census records four selected malloc allocations and seven
mutex attempts. Allocation fault one returns to baseline; faults two and
three leave one allocation and four locks, and fault four leaves three
allocations and seven locks. Each fault is injected once with no ledger
errors. All input and evidence pins were rechecked. This is a reproduced
production defect, not a passing constructor qualification.

The earlier red-v1 attempt remains preserved: its harness classified the
ALLOC_FAIL marker using an overly broad FAIL substring. The corrected
harness uses exact guards and retains pure checks against actual logs;
that correction is separate from the constructor failure above. The existing
native allocation ledger is reused unchanged, without a new public API or
general observation framework.

The corrected constructor passes both-profile native GREEN validation:
`build/tmp/dd03-expander-constructor-v1/green-v1/receipt.json`, SHA-256
`8264bfe22e69eaf2d28243677c07ab0e69eb5e9b25160eca41638f12e59c2d66`.
All sixteen steps pass: per profile, build, constructor census, four
allocation faults, existing control-25 and factory-7 lanes. All four constructor faults
return to the exact tracked allocation/lock baseline and permit resumed
recovery. Source, binary, log and four dependency pins are rehashed against
the measured 1,203-input map
`740f05e6d6994c95de95f1f4c861ec5c9ea86a0ece62bd39d79af0d9f359b9c1`.
FreeBSD Debug and Release also pass all 54 full-regression steps:
`build/tmp/dd03-expander-constructor-v1/full-v1/receipt.json`, SHA-256
`39b4ae9263611a8a17f6b0556eb843846e14a95385a88c603823519572fa3f40`.
Each profile passes 128 suites / 1,526 cases / 1,215,443 assertions;
Density is 49 / 1,006,822 and Label is 77 / 89,470. Source, current binary,
log and four dependency pins are rehashed against the same measured input
map; Xvfb cleanup passes. Linux qualification was pending at that checkpoint.
The evidence scope is wrapped malloc/free and mutex accounting against the
pre-fault baseline, with resumed recovery checks. It is not whole-process
heap accounting, post-fault allocation coverage or mutex-failure injection.
Destructive cleanup uncertainty is not a leak-freedom guarantee. Native
reference-form acceptance and the remaining DD gates stay separate.

The initial Linux probe at
`build/tmp/dd03-expander-constructor-linux-v1/native-green-v1/receipt.json`
built successfully but its census
exited 87 before any fault lane, with all selected allocation/mutex counts
zero. Its preserved receipt SHA-256 is
`354d3230a3af5b132c58b9d49dff98b7d89f4e607a34132769797e29bbd2d34b`.
Dynamic GNAT/GNARL runtime libraries bypassed the executable's linker-wrap
instrumentation. This is a probe coverage failure, not a constructor failure
or a passing cleanup result. The correction changes only the native test
project's runtime link binding, using the installed static runtime; the
production constructor and existing allocation ledger are unchanged.

The revised probe passes all sixteen FreeBSD Debug/Release steps:
`build/tmp/dd03-expander-constructor-v1/static-green-v1/receipt.json`, SHA-256
`5638486a524171d7b32b5f6190760b8d35807a05684a3788977a2c4b25050019`.
Per profile, these are build, census, four allocation-fault lanes, existing
control-25 and factory-7 lanes. All four constructor faults return to the
tracked baseline with resumed recovery. Current source and all 31 evidence
files are rehashed against the measured 1,203-input source map
`a562b47b12f71bc2ff85bcc31628eef4a0e6f824302b8c9c27e20602501df458`.
The full-54 receipt above remains evidence for its recorded predecessor
input: only the test-project binding and documentation differ. It is not a
full-regression rerun on the revised input. Linux qualification was still
pending when that FreeBSD static-native checkpoint was recorded.

Linux Debug and Release pass the revised static-runtime native probe on
commit `e4b8631cf55b49959d1da33217e80b6c902a1139`:
`build/tmp/dd03-expander-constructor-static-linux-v1/native-green-v1/receipt.json`,
SHA-256 `040e28f462cf7d044c1677565503f7cda76fdb1fcd46332507a0bc9c64a2986c`.
All sixteen steps pass, including each four-allocation/seven-mutex census,
all four allocation-fault baseline/recovery checks and the existing
control-25/factory-7 lanes. Static runtime provenance and ELF dependencies
are verified separately in
`build/tmp/dd03-expander-constructor-static-linux-v1/runtime-proof.json`,
SHA-256 `e5326ad4f1c697917cfa26009f70f433c20c0a6cf996ab8baaece438797cf687`.
Six link maps and six ELF dependency checks establish the intended binding,
with no dynamic GNAT/GNARL dependency and both runtime archive pins checked.
A map LOAD entry alone was insufficient evidence of dynamic linkage; the
corrected read-only proof distinguishes it from actual ELF dependencies.

Linux also passes all 54 full-regression steps:
`build/tmp/dd03-expander-constructor-static-linux-v1/full-v1/receipt.json`,
SHA-256 `a022697cefcccadc53e1e15eb6e507c036ca329e83bc4844d9feb42ab0b62a5c`.
Each profile passes 128 suites / 1,526 cases / 1,217,113 assertions;
Density is 49 / 1,008,499 and Label is 77 / 89,470. All 1,203 source inputs,
421 dependencies, current binaries, logs and driver pins are rehashed;
Xvfb cleanup passes, the owned supervisor is absent and the worktree is clean.
The measured source map is
`dcf97034c85e2a5574b9198af6d1b18ca72b37fd109989537bcb86acc5302f0d`.
This closes bounded C3a cross-host constructor-cleanup qualification, with
the FreeBSD predecessor full-regression and revised static-native evidence
distinguished above. It does not close whole-heap, destructive-cleanup,
physical reference-form or other remaining DD gates. The next C3b
four-constructor prerequisite remains local and unqualified.

### Previous C2z qualification

**C2z bounded shared-Form requested-family regression qualified on FreeBSD and Linux
(2026-11-03).**
The test-only extension exercises each existing real shared-Form and
Window-attached shared-Form fixture with three requested font families:
DejaVu Sans, Noto Sans CJK KR and the original canonical Theme family.
Each fixture covers 120 combinations: three families, Dark/Light, fonts
14/28, text scales 1/2 and display scales 1/1.25/1.5/1.75/2. The canonical
family remains the Theme's original value at the end of the matrix;
existing measurement, wrapping and Legacy/Prepared parity checks remain.
No production layout, UI policy or public API change is introduced.

FreeBSD font availability records both explicit requested families in the
installed font listing:
`build/tmp/dd03-form-families-v1/font-availability.json`, SHA-256
`2c6d7242258544671ec35356c90337babe1c46c2e18376bb14c19a5381c42fb8`.
This establishes requested-family availability, not resolved glyph-face
identity or coverage. FreeBSD Debug and Release pass all 54 regression steps:
`build/tmp/dd03-form-families-v1/full-v1/receipt.json`, SHA-256
`d755c33a98d4bfe9cfd314c75b57feb41175bac8a0215d21689fc52f6d223adc`.
Each profile passes 128 suites / 1,526 cases / 1,215,443 assertions;
Density is 49 / 1,006,822 and Label is 77 / 89,470. All source, current binary,
log, four dependency and driver pins are rechecked; the owned job exits zero
and Xvfb cleanup passes. The measured 1,202-input source map is
`045868d9afaf82dbf4c5c5207421f49876d698941161c2e4bb7865ed23c4e049`.
Linux Debug and Release also pass all 54 steps on implementation commit
`7929024b17d6b01570a25eed70779f9d16418842`:
`build/tmp/dd03-form-families-linux-v1/full-v1/receipt.json`, SHA-256
`00db660d54f628694792f148867cf935cf4172d8234fa305b95e03cca6fb501c`.
Each profile passes 128 suites / 1,526 cases / 1,217,113 assertions;
Density is 49 / 1,008,499 and Label is 77 / 89,470. All source, current binary,
log and 421 dependency pins are rechecked; the worktree is clean and the
owned supervisor is absent. The measured 1,202-input source map is
`8b213afbe5cf6c237b1f353fa1950a4cd935272fdf570bc7e21cd44663d3df9f`.
This closes bounded C2z requested-family measurement/wrapping/parity
qualification, not actual glyph-face selection or physical appearance.
Physical clipping/appearance, native fractional capability and retention stability remain separate. No resolved-face
introspection or new Provider API is required to exercise this matrix.

Next is the bounded C3a Expander constructor-cleanup prerequisite found
while preparing the native reference form. Source inspection identified a
missing exception-cleanup path in Expander.create; the actual injected-fault
RED has not yet run, and no correction or runtime qualification is claimed.
Reuse the existing fixed native allocation ledger rather than adding an SDK
surface or general observer framework. Native reference-form work remains
separate from this prerequisite.

### Previous C2y qualification

**C2y bounded shared-Form Theme regression qualified on FreeBSD and Linux
(2026-11-03).**
The test-only extension runs each existing real shared-Form and Window-attached
shared-Form fixture through Dark then Light. Each now exercises forty
combinations: two canonical Themes, fonts 14/28, text scales 1/2 and display
scales 1/1.25/1.5/1.75/2. Existing finite-width remeasurement, seven-node
Legacy/Prepared parity and the later fixture inputs are preserved. There is
no production layout, UI policy or public API change.

FreeBSD Debug and Release pass all 54 full-regression steps:
`build/tmp/dd03-form-themes-v1/full-v1/receipt.json`, SHA-256
`8f7858fb20df80b85bf9ff8ebdb91f968fba898c0cbfc018458eaa00cfae9ed0`.
Each profile passes 128 suites / 1,526 cases / 1,205,603 assertions;
Density is 49 / 996,982 and Label is 77 / 89,470. All source, four dependency,
driver, binary and log pins are rechecked; the owned job exits zero and Xvfb
cleanup passes. The measured 1,202-input source map is
`2c6eb05c93a70670ae19b313cc6286c86907e6d0322c69bf0250cab1f0484b8d`.
Linux Debug and Release also pass all 54 steps on implementation commit
`6afd9872efa415f441e1d1f319b179e8c5846eda`:
`build/tmp/dd03-form-themes-linux-v1/full-v1/receipt.json`, SHA-256
`cce9a114ff3f2b8f74e61128aed8d3d1219e2b627bb2191f818df9cb055a1c06`.
Each profile passes 128 suites / 1,526 cases / 1,207,273 assertions;
Density is 49 / 998,659 and Label is 77 / 89,470. All source, 421 dependency,
current binary and log pins are rechecked; the worktree is clean and the
owned supervisor is absent. The measured 1,202-input source map is
`33359ef57949db5369ec2f11ef9919e05ec8cc4362643aff89559f54b5bb4fdf`.
This closes only the bounded C2y cross-host Theme regression gate.
No alternate-family extension is included in this qualification.
Representative alternate/fallback typography measurement, wrapping and
clipping coverage, actual native fractional delivery, physical reference-form
acceptance and retention stability remain separate open gates. Resolved-face
introspection or a new Provider API is not a required typography gate.

### Previous C2x qualification

**C2x bounded fractional shared-Form regression qualified on FreeBSD and Linux
(2026-11-03).**
The test-only extension reuses the existing real-typography shared Form and
Window-attached shared Form fixtures. Each expands from twelve to twenty
combinations: fonts 14/28, text scales 1/2 and display scales
1/1.25/1.5/1.75/2. The new cases are display scales 1.5 and 1.75; existing
finite-width remeasurement and the attached seven-node Legacy/Prepared
geometry and measurement parity checks remain intact. No production layout,
UI policy or public API changes are introduced.

FreeBSD Debug and Release pass all 54 full-regression steps:
`build/tmp/dd03-form-fractional-v1/full-v1/receipt.json`, SHA-256
`f046c10439423b34368451fe81e9e44815cbf52efb3c84381a4d59466f670768`.
Each profile passes 128 suites / 1,526 cases / 1,203,143 assertions;
Density is 49 / 994,522 and Label is 77 / 89,470. All source, four dependency,
driver, binary and log pins are rehashed; the owned job exits zero and Xvfb
cleanup passes. The measured 1,202-input source map is
`733cf830527b25396de9f7811bb9996159c3c01a200ecf4f2e79f12510237007`.
Linux Debug and Release also pass all 54 steps on implementation commit
`49ca41c31da2178492686d668decbc2699b99d6e`:
`build/tmp/dd03-form-fractional-linux-v1/full-v1/receipt.json`, SHA-256
`ea3418f2eab0e29206e9b95d4874352aa6c79b5c2f54d15c79ea7989dd48bfef`.
Each profile passes 128 suites / 1,526 cases / 1,204,813 assertions;
Density is 49 / 996,199 and Label is 77 / 89,470. All source, 421 dependency,
binary and log pins are rechecked; the owned supervisor is absent and the
worktree is clean. The measured 1,202-input source map is
`6fd63c790507e3c57ef59ca92ab94200a773d1cd06c6c5dc7b28d2dbfb7c5b6d`.
This closes the bounded C2x cross-host regression gate, not the whole DD
roadmap. The expanded fixtures use their existing Light theme; this checkpoint does not claim a Dark-theme extension.
This bounded fixture extension does not establish actual native fractional
scale delivery, representative alternate/fallback typography measurement,
wrapping and clipping coverage, physical reference-form acceptance or retention stability.
Resolved-face introspection or a new Provider API is not a required gate;
existing font configuration and public measurement/geometry oracles should
be reused for that typography coverage. Those existing gates remain open;
C2w observations and their attribution limits are preserved below.

### Previous C2w qualification and interpretation

**C2w bounded reused-Window cost observations qualified on FreeBSD and Linux
(2026-11-03); retention stability remains unresolved.**
The bounded campaign reuses one actual Demo Window for three complete cycles
of six native states and twelve pages. CPU and requested-live runs are
separate processes; the existing native setters, acknowledgment, restoration
and failure checks remain authoritative. It is not a new 300-second profiled
campaign or a production/UI change.

FreeBSD CPU observations pass on both profiles:
`build/tmp/dd08-reused-demo-cost-v1/cpu-v1/receipt.json`, SHA-256
`7a5fe1703e940094ddbae3f39ea05347657e8e9fa8a7d65f155f759e8382fe3a`.
All six fences pass and logs, nested receipts and binaries are rehashed.
Each profile completes three cycles / eighteen transitions / 216 admitted
page observations, zero refusals and at most 487 descendants. Each records
219 post-Legacy preparation calls and 219 unchanged-input warm128 batches,
covering 28,032 warm calls. No SETTLE call occurred: its timing is absent,
not a measured zero-cost settlement.

Min/median/max caller-thread CPU milliseconds per post-Legacy preparation
call are 32.418291 / 45.786812 / 110.328418 for Debug and
22.389482 / 35.670758 / 89.024992 for Release. Min/median/max warm batch-mean
milliseconds per call are 1.835302 / 2.267476 / 2.408290 for Debug and
1.276535 / 1.593087 / 1.646749 for Release. These are measured post-Legacy
invalidated preparations and settled warm calls, not first-ever native cold
layout or individual-call warm percentiles. Native waits, full census,
reporting and heap snapshots are outside these CPU intervals. Clock reads and
caller-loop/control overhead remain included; no overhead subtraction is
claimed. Other threads and input-to-paint latency are not represented. Native request-to-observed-
readiness wall ranges are separately 17,532,545–94,177,065 ns for Debug and
14,009,040–77,031,385 ns for Release, including IPC/dispatch/check overhead.
No historical speedup or universal cost bound is inferred.

FreeBSD Debug requested-live collection passes, outer receipt
`build/tmp/dd08-reused-demo-cost-v1/retained-debug-v1/receipt.json`, SHA-256
`243f63b0ee1a4f1e0c5960757ed02a7da9775bd0ad593041570c568a4bdd66f2`
and nested receipt
`build/tmp/dd08-reused-demo-cost-v1/retained-debug-v1/debug/receipt.json`,
SHA-256 `ce14dd9283ebd7c88fbadea8e1a0c985d45dc7094abfa03f9e61209aea868288`.
All six fences and rehashed nested evidence, binaries and logs pass. Three
cycles / eighteen transitions admit 216 page observations with zero refusals
and at most 487 descendants. Instrumented active time is 580,506,543,912 ns;
existing readiness and outer watchdog bounds were not relaxed.

Whole-process requested-live bytes at native-ready, restored cycles one,
two and three, and application-closed are respectively 13,189,101 /
27,827,681 / 27,970,413 / 26,917,245 / 4,617,616. Separately estimated
overhead bytes are 392,851 / 796,967 / 798,019 / 749,115 / 163,088.
The three restored endpoints have comparable observed state, 487 descendants,
21 materialized List rows and sixteen physical axes. Requested-live changes
are +142,732 then −1,053,168 bytes; estimated-overhead changes are +1,052
then −48,904 bytes. These nonzero, nonmonotonic observations are not a
zero-growth or stable-memory proof. The recorded lifetime sample maximum is
35,795,237 requested bytes, not an exact transient peak. No allocation owner
or leak cause is inferred from these aggregate endpoint differences.

FreeBSD Release requested-live collection also passes:
`build/tmp/dd08-reused-demo-cost-v1/retained-release-v1/receipt.json`, SHA-256
`0b95dcff16eadf3577dd159c335bb0f8e92394fb41d16d7d3578282b2e696c06`,
and nested
`build/tmp/dd08-reused-demo-cost-v1/retained-release-v1/release/receipt.json`,
SHA-256 `0640c51c4bf976260dca0e8e1b4dd2568d1b412fae0d5db812c0c0e95977c4f9`.
It completes three cycles / eighteen transitions / 216 admitted observations,
zero refusals and at most 487 descendants in 508,204,036,184 instrumented
active ns. All six fences, cleanup and rehashed logs/nested evidence pass.
Its five requested-live endpoints are 13,189,113 / 25,851,681 / 25,774,853 /
25,599,593 / 4,654,476 bytes; separately estimated overhead is 392,823 /
663,983 / 698,411 / 696,647 / 162,924 bytes. Comparable restored endpoints
change by −76,828 then −175,260 requested bytes, while overhead changes by
+34,428 then −1,764 bytes. The recorded requested-live sample maximum is
34,079,509 bytes, not an exact peak. These three restored observations do
not establish a general retention bound or owner-level leak attribution.

All 82 host DD Python pure tests pass, including 35 transition and 47 existing
tests. Final FreeBSD full regression passes all 54 steps:
`build/tmp/dd08-reused-demo-cost-v1/full-v1/receipt.json`, SHA-256
`a0634303b4a04900a37d88aef5f0f5634a9b2a4e6ce3531e097536950ca02f69`.
Each profile passes 128 suites / 1,526 cases / 1,202,159 assertions, with
all four fences, four dependency pins and Xvfb cleanup passing. Post-full
verification matches all four CPU/retained/full receipts' before/after inputs
to the measured 1,202-input source map
`a00cdb271876613f6304018707a03b995a03a578f9fecd0df10dce71e3a646ca`.
All earlier CPU/heap Demo binary pins still match the current binaries;
nested evidence, assets and logs are rehashed. All owned FreeBSD jobs are
terminal. This closes the bounded FreeBSD observation/identity gate, not a
general retention bound. Qualified Linux observations are recorded below. Requested-live mode
has exactly five snapshots: native-ready, the restored endpoint of cycles
one through three, and application-closed after successful cleanup. It does
not measure a same-input cold-to-warm heap delta. Repeated restored states
must be compared with their actual census/pool/state evidence; changed caches
or pools are not automatically leaks, and application-closed whole-process
residual is not owner attribution. Exact sampled roots and estimated overhead
remain separate from peak, RSS and allocator-retention claims. An in-progress
snapshot is not a qualified result. Existing physical/fractional and
DD-03/DD-04/DD-07 gates remain open.

Linux full regression passes all 54 steps:
`build/tmp/dd08-reused-demo-cost-linux-v1/full-v1/receipt.json`, SHA-256
`7bcbbb177611f6ecef6cae410db4b0a0048f0d936f3f9d4abcb6ff979b26086b`.
Each profile passes 128 suites / 1,526 cases / 1,203,829 assertions.
Linux CPU observations also pass:
`build/tmp/dd08-reused-demo-cost-linux-v1/cpu-v1/receipt.json`, SHA-256
`0c02ed37d39032320ee74454ef067b6a29f1cd99e3375f6543cb7458f2cb8d15`.
Each profile completes three cycles / eighteen transitions / 216 admitted
page observations with zero refusals and at most 488 descendants, distinct
from the recorded FreeBSD maximum of 487. Each records 219 post-Legacy
preparation calls and 219 warm128 batches / 28,032 warm calls. SETTLE timing
is absent because no settlement call occurred.

Linux min/median/max caller-thread CPU milliseconds per post-Legacy
preparation call are 28.961911 / 37.575716 / 86.786927 for Debug and
19.333285 / 27.552517 / 66.213847 for Release. Warm batch-mean milliseconds
per call are 1.628788 / 2.016859 / 2.162059 for Debug and
0.978491 / 1.232984 / 1.303514 for Release. Native request-to-observed-readiness
wall ranges are separately 31,172,402–196,574,143 ns and
31,038,155–99,198,919 ns respectively. The same caller/clock/control-overhead
and batch-mean limitations apply; no cross-OS speedup is inferred.
Source, 421 dependencies, three runtime assets, logs, nested receipts and
binaries were verified before retained collection began.

Linux requested-live measurement passes on both profiles:
`build/tmp/dd08-reused-demo-cost-linux-v1/retained-v1/receipt.json`, SHA-256
`b09a43844b4e5e9b82739b3d5d66ae157e5194fd8e61602a208a0de82d98aba7`.
Nested Debug and Release receipt hashes are respectively
`8eb441a578b7e1e044932f5fe31ab24bdb073af58dc48a9e3a85f2d424904e08` and
`2892d62e12529fd30c1a15b6a84a3dc34922a3c02305f7d50bddcbc91b2a6ea2`.
Both complete three cycles / eighteen transitions / 216 admitted observations,
zero refusals and at most 488 descendants. Restored endpoints have comparable
observed state, 488 descendants, 22 materialized List rows and sixteen
physical axes. Instrumented active times are 385,079,677,435 ns for Debug
and 300,564,569,385 ns for Release.

Debug requested-live bytes at the five endpoints are 13,480,374 / 26,309,266 /
29,078,970 / 27,324,494 / 4,950,203; separately estimated overhead bytes are
404,066 / 660,318 / 653,798 / 709,210 / 153,149. Restored requested-live
deltas are +2,769,704 then −1,754,476 bytes. Release requested-live bytes are
13,480,400 / 25,020,532 / 27,104,648 / 31,747,272 / 4,926,669; overhead is
403,592 / 648,788 / 702,232 / 663,120 / 152,715 bytes. Release restored
deltas are +2,084,116 then +4,642,624 bytes, totaling +6,726,740 from the
first to third restored endpoint. Recorded lifetime requested-live maxima
are 36,317,606 and 37,232,976 bytes respectively, not exact transient peaks.

The Release comparison identifies +6,182,400 bytes on the same detailed
allocation stack through SkMallocPixelRef raster allocation and Guiyom's
renderer begin_frame, rising from 6,777,600 to 12,960,000 bytes. This is a
specific allocation-stack observation, not proof of a leak or its lifetime
cause. Threshold-aggregated branches do not support equivalent fine-grained
attribution. Measurement qualification passes, but retention stability is
not established: renderer lifetime/quiescence and attribution follow-up
remain open. Native/layout-stable sampling does not prove renderer-task or
presentation quiescence: these restored heap snapshots occur before release_call,
without a render-retirement barrier. The next bounded gate is to establish
the concrete retained raster-slot extents/reservations, lifetime boundary and
bounded slot reuse at comparable restored states. The raster budget contract
permits completed slots to retain storage after logical shrink until successful
reuse proves retirement; quiescence alone need not restore requested bytes.
Accounting uses the sum of max(current target, actual slot bytes), so this
follow-up must not require zero endpoint growth. No product change is implied.

Final Linux verification passes on clean implementation commit
`9d60845dd3e205c3fdcdcb94b42dbbb2ee22a3d5`. The measured 1,202-input map is
`69d8b03933134ccf362f79eefb50145edd31c6e4f4de09b296359b8fbc53ff8e`.
All three full/CPU/retained receipts, nested evidence, logs, current binaries,
three runtime assets, profiler and 421 dependency hashes are rechecked;
all owned supervisors are absent. This closes C2w's bounded cross-host
measurement and identity qualification, not retention stability or the
remaining physical/fractional and DD-03/DD-04/DD-07 gates.

### Bounded interpretation of the C2w retained observations

Read-only attribution of the existing, hash-pinned five Linux snapshots
narrows the C2w finding without replacing its measurement limits. Release
requested-live bytes on the identified raster-allocation stack are
1,920,000 / 6,777,600 / 7,468,800 / 12,960,000 / 0 across native-ready,
restored cycles one through three, and application-closed. Subtracting this
exact disjoint contribution leaves 11,560,400 / 18,242,932 / 19,635,848 /
18,787,272 / 4,926,669 bytes. The remainder outside the matched raster stack rises then falls;
its first-to-third restored increase is 544,340 bytes, not monotonic growth.
Debug raster bytes are 1,920,000 / 7,468,800 / 10,560,000 / 7,468,800 / 0.
Neither application-closed snapshot records a matching detailed branch
containing both SkMallocPixelRef and Guiyom begin_frame. Below-threshold
aggregates or incomplete symbols can hide allocations, so this is not proof
that all raster allocations are zero. It does not establish that every
allocation was released,
that the residual is a leak, or that all process heap is leak-free.

The source contract uses four fixed raster slots and four bytes per pixel.
Existing `tests/tests-display_resource_pool.adb` coverage materializes all old
large slots, checks that logical shrink retains the reservation, checks the
exact delta returned by one reused slot, checks mixed-size growth, and then
checks convergence after all remaining slots are reused. This is existing
slot-accounting coverage, not a new live inventory of the Demo snapshots.
For this campaign's maximum native target of 1200 by 900 at physical display
scale 1 (text scale 2 is distinct),
four slots give 4 × 1200 × 900 × 4 = 17,280,000 bytes of per-renderer
raster pixel payload. The maximum of these Linux detailed observations,
12,960,000 matched raster bytes, is consistent with that envelope, but does not prove a particular
slot composition, live atomic inventory, or that the aggregate belongs to
exactly one renderer.
Logical shrink need not retire completed-slot storage; successful reuse
establishes retirement and accounting includes max(target, actual slot bytes)
per slot. Restored snapshots precede release_call without a render-retirement
barrier, so layout/native stability is not presentation quiescence.

This bounded source-and-evidence interpretation does not justify a new
observer, barrier or product change by itself. It also does not close a
general retention-stability or leak-freedom gate. Preserve C2w's measured
endpoints and limits; retain ownership/quiescence questions for evidence
that requires them rather than imposing zero growth on valid slot reuse.
The next small automated DD-03 slice can reuse the existing real shared and
Window-attached Form fixtures at display scales 1.5 and 1.75, preserving
finite-width remeasurement and Legacy/Prepared parity. Font-fallback face
qualification and physical reference-form evaluation remain separate.

### Previous C2v qualification

**C2v bounded native transitions qualified on FreeBSD and Linux
(2026-11-03).** C2u's
bounded observations below remain evidence for their recorded inputs; the
current user-approved logo and R8 UI are preserved.

The actual Demo campaign crosses six native theme, text-scale and client-size
states and checks all twelve pages in each state, including restoration.
It checks observed native state rather than treating a request as an
acknowledgment. The narrow-client fixture uses the Demo's real 640-by-480
minimum instead of the invalid initial 480-by-360 premise. A both-profile
correctness run has reached 72 admitted page observations per profile with
at most 487 descendants. That intermediate result does not qualify the later
fixture corrections, the final full regression or the duration campaign.

The Light-to-Dark campaign exposed a production Menu_Bar Prepared ownership
gap: directly preparing its Label bypassed the Menu_Item_View owner. Header
preparation now delegates through that owner rather than weakening the
measurement, theme or publication checks. A separate XCB equal-size request
could remain pending because no ConfigureNotify was required. The correction
uses an ordered actual-geometry query to acknowledge only a matching pending
request with the current snapshot revision. A WM-adjusted, differing extent
remains pending. A bounded per-surface sequence floor rejects older queued
native events until authoritative newer input or an actual queue read-through;
retirement, deferred per-resource delivery and failure remain explicit.
See [window size control](../architecture/window-size-control.md) for the
normative acknowledgment contract.

Failures are preserved separately from passing reruns. The production owner
and pending-observation defects are not classified as test-only failures.
The test infrastructure also required two ownership/protocol corrections:
direct-command native fixtures select the existing manual-ingress mode before
startup so an autonomous backend cannot race their command epoch, and the
XSettings publisher updates a setting's change serial when its value changes
and preserves that serial when the value is unchanged. These corrections retain strict native epoch, ordering and transition
assertions; they do not relax production guards or claim coverage of an
unexercised concurrent callback path.

FreeBSD full regression passes all 54 steps in the xcb-query-full-v2 run,
`build/tmp/dd08-native-demo-transitions-v1/xcb-query-full-v2/receipt.json`,
SHA-256 `69aaf4581a1104f65a3954f7013a9b02e9d72ed8a1883f9968e8c6f0a9b127ee`.
Each profile passes 128 suites / 1,526 cases / 1,202,159 assertions;
Label is 77 / 89,470 and Density is 49 / 993,538. All four fences,
four dependency pins, rehashed logs and Xvfb cleanup pass. The host's
70 DD Python pure tests also pass, including 23 C2v tests.

The final FreeBSD duration campaign passes on the corrected publisher and
manual-fixture inputs:
`build/tmp/dd08-native-demo-transitions-v1/final-duration-v1/receipt.json`,
SHA-256 `951f4f86b604e50ee25497bca04e45667b96d6cac36f6a70bff1f377b98951be`.
Debug completes 48 cycles / 288 transitions / 3,456 admitted page observations
in 301,064,121,060 active nanoseconds; Release completes 63 cycles /
378 transitions / 4,536 admitted observations in 303,304,142,687 active
nanoseconds. Both have zero admission refusals and at most 487 descendants.
The four-step outer run passes all six fences; logs and nested receipts are
rehashed. Nested Debug and Release receipt SHA-256 values are respectively
`7360b6eb02505d0285daf9b439658a76b5430e03a82d729fb862e7410ec8305c`
and `54bec802c16c913755a316f5a48d7d67ff5d1b3c8b35debcf26d749776188ec6`.
These are bounded sustained transition observations, not latency percentiles
or cross-profile speedup measurements. They supersede the earlier one-cycle
run for final-input transition qualification without erasing that history.

Existing managed-WM regressions also pass on both profiles:
`build/tmp/dd08-native-demo-transitions-v1/managed-wm-v1/receipt.json`, SHA-256
`f9febf1baa962daa9dd181443d23be2e3f58b8dd1628f81901d18785adb503f2`.
All six steps exit zero, all four fences pass, and six binaries, logs and
nested receipts are rehashed. All four native runs report empty cleanup
errors, settled processes and removed authentication files. This is existing
ordinary/standalone menu regression under owned xfwm4, not a specialized proof
of every same-size request under WM redirection. All owned FreeBSD jobs are
terminal. Linux qualification is recorded below.

Preserved receipts under `build/tmp/dd08-native-demo-transitions-v1/` separate
production REDs from fixture failures:
- `menu-red-v1/receipt.json`, SHA-256
  `7df18f0a3ffacf95976e6ac74b852f0190733fcf2a6fde2fd3cc07601d990a45`,
  records stale Menu_Bar Label ownership.
- `xcb-equal-red-v1/receipt.json`, SHA-256
  `650813dccbcac1ff513ad175ee21b06e354a8310dbdbd503035148a985982f11`,
  records the equal-size pending request.
- `xcb-query-full-v1/receipt.json`, SHA-256
  `9091344e81f888db82b2672761a95a45af6425dbecb12e8e2158dc807369c4a9`,
  records the native fixture's competing execution owners.
- `same-size-experiment-v1/receipt.json`, SHA-256
  `e5d924af800cd7b71352c6aa3c6f7380733244df9050c536a4def199c4c85639`,
  is causal diagnostic evidence only: skipped calls were exactly restored
  and that experimental bypass was not accepted.
The new floor adds fixed per-surface fields within the existing backend state;
there is no dynamic queue. Its exact compiled storage is unmeasured here.
Actual transition CPU/heap observations remain subsequent cost work.

This bounded campaign does not close physical desktop acceptance, the wider
fractional-scale/platform matrix, memory/retention qualification or the
separate DD-03, DD-04 and DD-07 gates. Bare-Xvfb transition evidence is not
managed-window-manager or physical-display evidence. No whole-DD completion,
latency percentile, general-performance or leak claim is made.

Linux qualification passes on synchronized implementation
`48ec352dfe93deb3e72f016a83e92ac428e6eccb`. The full receipt
`build/tmp/dd08-native-demo-transitions-linux-v1/full-v1/receipt.json`,
SHA-256 `ba73526db4676bfcf95e126d26f47a15d2d1559f751a913045ae3dcabbcfa489`,
passes 54 steps and 128 suites / 1,526 cases / 1,203,829 assertions per
profile, with all four fences, 421 dependency pins and Xvfb cleanup passing.
The correctness receipt
`build/tmp/dd08-native-demo-transitions-linux-v1/correctness-v1/receipt.json`,
SHA-256 `eea0a70868f4e9073aed65e09474b9649da581aa3fbbced245e7cd77d23b2257`,
passes all six fences. Each profile completes one cycle / six states /
72 admitted page observations with zero refusals and at most 488 descendants.
Active elapsed time is 5,039,835,225 ns in Debug and 3,713,417,752 ns in
Release. The Linux maximum is distinct from FreeBSD's 487; no cause or
cross-platform geometry equivalence is inferred.

The Linux sustained duration receipt
`build/tmp/dd08-native-demo-transitions-linux-v1/duration-v1/receipt.json`,
SHA-256 `dda86f2cf3635a8e4cf7a4dabea4953d3bf48e64fa2602211453aa8656e9ef27`,
passes all six fences with no errors. Debug completes 60 cycles / 360
transitions / 4,320 admitted observations in 304,600,671,315 active ns;
Release completes 82 / 492 / 5,904 in 302,199,786,508 active ns. Both have
zero refusals and at most 488 descendants. These are sustained functional
observations, not cross-platform speedup or latency-percentile evidence.

The Linux managed-WM receipt
`build/tmp/dd08-native-demo-transitions-linux-v1/managed-wm-v1/receipt.json`,
SHA-256 `0dab54cd3c55339b558125a47c6ddb67e32932935d9f50b63ecdefab5936e04d`,
passes all six steps and four fences. Six binaries and logs are rehashed;
all four native runs report settled processes, removed authentication files
and empty cleanup errors. As on FreeBSD, this is maintained managed-menu
regression, not an exhaustive WM-redirection acknowledgment proof.

Final verification rehashes all four phases' before/after source manifests
against the current 1,202 inputs, binaries, logs, nested receipts, all three
runtime assets and 421 dependencies. All four owned supervisors are absent
and the implementation worktree is clean. C2v's bounded functional/duration
and managed-WM qualification is closed on FreeBSD and Linux. The next bounded
work is actual reused-Window transition CPU and requested-live retention
observation. Physical, fractional/platform and DD-03/DD-04/DD-07 obligations
remain separate; this is not whole-DD completion.

### Previous C2u checkpoint

**C2u bounded current-assets observations qualified on FreeBSD and Linux
(2026-11-03).** The user's 08:08 UTC automatic-resumption condition
is fulfilled. The new wordmark changes workload inputs and Demo binary
identities. Prior FreeBSD cost observations below remain historical evidence
for their exact pre-logo inputs, not qualification of the current asset.

The bounded test-tool update validates the three canonical and staged Demo
assets in the retained collector and per-profile CPU driver. It changes no
production or UI behavior. Current-input FreeBSD Python/native tests, full
regression, CPU and requested-live observations pass as recorded below.
The current-input Linux gates recorded below also pass, closing the bounded asset-identity
bridge on both hosts without completing DD.

The maintained Python suite passes 32 tests, including two native tests:
`build/tmp/dd08-c2u-assets-v1/python-v1/receipt.json`, SHA-256
`72bc188454388d27f1e78054ca7d20e76eca1eb5a41038429627d630f8a8d8e6`.
The 54-step full run passes on both profiles with 128 suites / 1,526 cases /
1,202,023 assertions each, Label 77 / 89,470 and Density 49 / 993,417:
`build/tmp/dd08-c2u-assets-v1/full-v1/receipt.json`, SHA-256
`c1f18c295a18c09e7529194d5b5d6f7fcb77c421d942bbabf5be16bae1654866`.
Source, binary, identity, log and four-dependency fences pass.

CPU receipt `build/tmp/dd08-c2u-v1/native-cpu-logo-v1/receipt.json`, SHA-256
`184b53e12262a4a6de38f4a5ed4bf406957165cfdd503aaf6825363c28ef9f32`,
passes ten steps and six fresh sample processes. Each profile records 36
batches / 4,608 calls at 800 by 600, 481 descendants, fifteen List rows and
sixteen physical axes. Min/median/max batch-mean milliseconds per call are
2.096146 / 2.137920 / 2.222846 for Debug and
1.492089 / 1.511019 / 1.671407 for Release, with reported resolution 1 ns.
These are batch means, not individual-call percentiles; the timed caller
loop includes admission/pending checks, not other threads or input-to-paint
latency. No speedup comparison with pre-logo observations is claimed.
The measured Demo binaries are Debug
`c1d3fee9bbc66203d4b778e5f26b5263608b0ba735473a6b89ba835b08f72218`
and Release
`7d2561c3947f77e0162773a49aed8e62cda87695d69f0a51295fee69fcfeef38`.
All three assets are fenced in both profiles and CPU owned cleanup passes.
The measured 1,200-input source map is
`6c747313f8070bfad84bf148772bcd5d0d06296d6de2b722a1637b58d6f0ad7a`.
Current-asset requested-live receipts are
`build/tmp/dd08-c2u-assets-v1/heap-debug-v1/demo/receipt.json`, SHA-256
`316ec99b5bce07859f27e2dc1d5e198c39ad3e128f8600996af7dc78cad39d9b`,
and `build/tmp/dd08-c2u-assets-v1/heap-release-v1/demo/receipt.json`, SHA-256
`4003bc81d3f0396881af15f62a2d0dc94ac09874d3665b1c5e8e973740108ea5`.
Both profiles pass all 28 phases at the same frozen workload. Each of the
12 cold-to-warm128 comparisons has zero requested-live and estimated-overhead
delta. Native-ready / List-materialized / restored Overview / application-
closed whole-process requested bytes are 18,989,218 / 19,225,270 /
22,828,390 / 3,708,449 in Debug, and 18,989,268 / 19,225,320 /
22,828,440 / 3,708,491 in Release. Snapshot aggregate / lifetime output sizes
are 12,584,780 / 6,128,660 bytes and 15,059,102 / 2,851,841 bytes respectively;
these file sizes are not retained memory. Source, output, snapshot, binary
and all three asset fences pass; measured children and Xvfb exit zero with
no errors, and all owned FreeBSD jobs have ended.

The retained collector uses Demo-only 0.1% call-tree aggregation while
preserving exact requested-live roots and disjoint partition checks.
Endpoint stability is not a peak, RSS, allocator-retention, leak or general
performance claim. Application-closed residuals are not attributed to vendors
or individual owners. Duration and broader physical acceptance remain open;
no pre-logo/current-logo speedup comparison is implied.

Current-assets Linux verification at implementation `cdb0d256` also passes.
The full 54-step receipt
`build/tmp/dd08-c2u-assets-linux-v1/full-v1/receipt.json`, SHA-256
`c2745ea5922b98c574e626b8e23f0835a6f25c1682727765d3decff425e35ed2`:
each profile passes 128 suites / 1,526 cases / 1,203,693 assertions.
The Python/native suite passes 32 tests, receipt
`build/tmp/dd08-c2u-assets-linux-v1/python-v1/receipt.json`, SHA-256
`10ee097b2de1466dc1381d1806941274a2fa6f3ea6929f6b93ca687090015717`.

Linux CPU receipt
`build/tmp/dd08-c2u-assets-linux-v1/native-cpu-v2/receipt.json`, SHA-256
`1b56cbecd57df0d2757618d8e2def8abbee6d50637e9b29a619b4b72a607a3a1`,
passes ten steps with all ten child cleanups and Xvfb exiting zero. Each
profile records 36 page batches / 4,608 calls at 800 by 600, 481 descendants,
fifteen List rows and sixteen physical axes. Min/median/max batch-mean
caller warm-loop milliseconds per call are 1.827357 / 1.878861 / 1.996411
in Debug
and 1.127860 / 1.155983 / 1.214964 in Release, not individual-call percentiles.
The measured binaries are Debug
`e9cb2b3ea0681d4a57879dd2f2509ec93dfd898d60b8aa27a4e162c81237c4de`
and Release
`84d3791dc03e3222ef3de42fc2f010ea4db8f55d5aad4b6f26cf0651afb841c1`.
All three runtime assets, including the final wordmark, remain fenced.

The earlier Linux CPU-v1 receipt
`d2f2e05dd6bcfb1f36cf5d762eb2bec8abe5c775b4b670c77de031f7dfab3f98`
is preserved as failed identity verification, not qualification: Python `-E`
ignored environment bytecode suppression and generated two owned pyc files.
Those exact files were archived and the clean tree restored. The reviewed
launcher adds explicit `-B`; the complete CPU-v2 rerun passes without any
product or UI change.

Linux requested-live receipts are
`build/tmp/dd08-c2u-assets-linux-v1/heap-debug-v1/demo/receipt.json`, SHA-256
`d93c6dd108e0329cddcf96c2c467bddb394330b6743d39507ad8638f98e461e5`,
and `build/tmp/dd08-c2u-assets-linux-v1/heap-release-v1/demo/receipt.json`,
SHA-256 `742a29fcc7e5bb1e6a2143733944b1458752349d305910c3e50881d99bb5f787`.
Both profiles pass 28 phases; all twelve cold-to-warm128 requested-live and
estimated-overhead deltas are zero. Native-ready / List-materialized /
restored Overview / application-closed requested bytes are 19,290,793 /
19,530,013 / 23,145,317 / 3,808,774 in Debug and 19,290,811 / 19,530,031 /
23,145,335 / 3,808,784 in Release. Snapshot aggregate / lifetime file sizes
are 11,916,269 / 7,462,986 bytes and 13,515,502 / 5,974,243 bytes respectively,
not retained-memory sizes. Source, output, snapshot, binary and asset fences
were freshly verified; children and Xvfb exit zero, cleanup is empty and
both owned heap supervisors have exited.
The measured Linux 1,200-input source map is
`8b18a3f19e0759941c0c0ea76e29702d524c733beb926553636fa16f9c818ad8`;
its difference from the recorded FreeBSD map is the three documentation files.
Platform numbers remain distinct without a speedup or pixel-parity claim.

C2u's bounded current-assets CPU/requested-live work is closed on both
recorded hosts. Endpoint stability is not exact peak, RSS, allocator retention,
leak attribution or general performance. The next campaign is actual native
theme, text and client-size transition duration; DD-03, DD-04 and DD-07 remain
separate gates. This is not completion of the whole DD roadmap.

**Historical pre-logo Linux cancellation.** The earlier full run was safely
cancelled at the user's request, receipt
`build/tmp/dd08-c2u-linux-v1/full-v1/receipt.json`, SHA
`5197e655aee5ecad63888cbe8e23d2dd69f5e707d3d0da81b21f104778bbbe38`.
It contains 53 step records: 52 completed and the last incomplete. Debug
canonical passes 128 suites / 1,526 cases / 1,203,691 assertions and its
consumers pass; Release focused checks pass, but Release canonical was
interrupted and its consumers did not run. In that pre-logo attempt, Linux CPU and heap
observations never started. The sole recorded error is `RuntimeError('Cancelled')`, not a
product failure. Owned Xvfb exits zero, settlement errors are empty, source/log/
identity fences were freshly verified and the owned supervisor has exited.
The changed source, asset and Demo binary identities are bridged by the
current-assets evidence above. The cancelled historical run remains
incomplete; its partial results never qualified that full run.

**Historical pre-logo C2u observations: FreeBSD qualified; Linux incomplete.**
The frozen workload is the actual native Demo at 800 by 600, all twelve pages,
then restored Overview. Actual List materialization yields fifteen rows and
481 descendants; the sixteen physical axes include the manual axis outside
Prepared's fifteen-axis transaction. Each page has 128 warm Prepared calls.
This is a bounded warm-workload observation, not all resizes, cold latency,
input-to-paint latency or long-duration acceptance.

The non-installed diagnostic observer project gives Demo and tests one owner
for the existing native helpers; see the [build contract](../build-system.md).
The heap collector accepts only the canonical project-owned Demo executable
and fixed CLI, rejects explicit field counts, requires the exact workload
marker, ordered 28 phase records and filenames, and one final success marker.
Snapshots cover native readiness, actual List materialization, each page's cold
and warm boundaries, restored Overview and successful application cleanup.
Native readiness already includes normal startup work; it is not a before-all-
Prepared baseline. Closed census fields are unqueried sentinels, not zero heap.

Final FreeBSD caller-thread CPU passes in Debug and Release on the post-full-
suite Demo binaries, receipt `build/tmp/dd08-c2u-v1/native-cpu-v2/receipt.json`,
SHA `3f7a6e033a2c836c688714ecec519d1dc1470e1e1774ed8a3fa637544b01c30a`.
Each profile has 36 batches / 4,608 warm calls. The observed batch-mean CPU
milliseconds per call have minimum / median / maximum 2.106827 / 2.145425 /
2.246618 in Debug and 1.505144 / 1.529318 / 1.575164 in Release. Reported clock
resolution is one nanosecond. These summarize 128-call batch means, not
individual-call latency percentiles. The timed caller loop includes admission
flags and pending-layout checks; snapshots are outside that interval. Other
runtime threads, native event latency and profiler CPU are not included in
this caller-thread result. Wall durations remain separately recorded.

Historical `native-cpu-v1/receipt.json`, SHA
`0d6bd1916e3e5a57df99f298f12081b570747ffb68c68af98fab8d96ef15c3fd`,
used the pre-threshold-correction collector source (`b3f92fb0`). The two Python
corrections themselves did not change the measured Demo binaries, but the later
full-suite consumers relinked Debug. The earlier CPU and Debug heap receipts
remain preserved rather than relabelled as final-binary measurements; no speedup
or speculative explanation of timing differences is inferred.

The first actual Debug heap run failed the collector's existing output budget,
receipt SHA
`a1503bfcc8df8c962979934b4d1e39a792fe3102ba7756029ecadf6e55033515`.
Massif threshold zero retained extensive zero-byte allocation history: lifetime
output reached 661,577,728 bytes and individual snapshots exceeded 64 MiB.
This failed run is preserved, not qualified as successful retained evidence.
The correction uses threshold 0.1% only for the explicit Demo scope; the four
existing scopes retain threshold zero. Small call-tree branches are aggregated,
while requested-live root bytes and the disjoint leaf partition remain exact.
Fine per-allocation attribution is not claimed. No output budget was enlarged:
individual snapshots remain bounded at 64 MiB, lifetime output at 128 MiB and
logs at 8 MiB. Demo additionally checks its fixed 28 names and 256 MiB aggregate
snapshot limit during execution and before parsing. Uncertain process cleanup
still fails the receipt rather than being retried or silently accepted.

The final FreeBSD Debug actual heap run passes all 28 phases, receipt
`build/tmp/dd08-c2u-v1/heap-debug-v3/demo/receipt.json`, SHA
`d77c07a0047b641dbc010dd114c6559a9ebb665541cfef2ce1e729883d76b85a`.
Whole-process requested-live bytes are 18,952,915 at native readiness,
19,188,967 after List materialization, 22,792,087 after restored Overview and
3,708,414 after application cleanup. Each of the twelve cold-to-warm128 pairs
has zero requested-live delta and zero estimated-overhead delta. Snapshot files
total 12,435,556 bytes; lifetime output is 3,361,790 bytes. These quantities are
separate: requested-live allocation, profiler-estimated overhead and profiler
output size are not interchangeable. Application-closed residual allocations
may include process/vendor state and do not establish a per-Window leak or a
zero-residual teardown guarantee. Stable endpoint samples do not prove no
transient allocations, an exact peak, allocator arena retention or RSS.

The FreeBSD Release heap run also passes all 28 phases, receipt
`build/tmp/dd08-c2u-v1/heap-release-v1/demo/receipt.json`, SHA
`d08b276c74d11a65313de7fd8eea8e1b5b2f678340084d0dacb7c5e2349294f6`.
Its whole-process requested-live bytes are 18,952,981 at native readiness,
19,189,033 after List materialization, 22,792,153 after restored Overview and
3,708,472 after application cleanup. All twelve cold-to-warm128 pairs again
have zero requested-live and estimated-overhead delta. Snapshot files total
14,860,519 bytes; lifetime output is 4,679,843 bytes. Profile values are kept
distinct; no cause for their differences is inferred.

Final FreeBSD full regression and consumers pass all 54 steps, receipt SHA
`d5535e2d19035fdcfba930121c7c1a15514ff032c7e0b1b5b6cb1679cead5189`.
Each profile reports 128 suites / 1,526 cases / 1,202,021 assertions, Label
77 / 89,470 and Density 49 / 993,415. All 1,200 source inputs remain at map
`769327`; 55 logs, four dependencies and identity/hash fences were verified.
The full receipt's binary inventory identifies unit-test executables; final
Demo binaries are independently pinned by the cost receipts. Debug is
`f17e95bc598c2f8e0630f2d2b7ef0f346ded2679fd743ffb4420f9529193ee52`,
and Release is
`ae261ac4b4ed730b073ffaeb0df4be93930204de03425822b6b3330ad21edc09`.
CPU v2 and Debug heap v3 reconcile the final binaries after the Debug consumer
relink; Release heap v1 remains valid against its unchanged exact binary.
Earlier Debug heap v2, SHA
`9846c279d37c9ae13498c9bef1cb15b29d6f063cdf39e4c4be3de3e97a3eae26`,
is retained as historical evidence. Final source and executable fences were
freshly verified; no claim is made that the full receipt itself pins Demo.

Pending: exact-commit Linux qualification.
Duration and physical mixed-form/font/scale acceptance remain open. On
2026-11-03 the user gave positive aesthetic feedback on the current R8 screen;
this is not acceptance of all DD physical forms, fonts or scales. No whole-DD
completion or automatic R6/Nimf/Clair/Cim change is claimed.

### Previous qualified checkpoint: C2t

**2026-11-03 DD-08 C2t: assembled actual Demo capacity qualified on FreeBSD and Linux.**
The fresh actual Demo construction census is 466 descendants, excluding Window.
After native realization and actual List layout, fifteen pooled rows yield
481 descendants. Seven Views plus one List require eight Prepared external
owners and fifteen real guarded axes. The observed physical census has sixteen
axes, including a manual axis outside that Prepared transaction, and six Bars;
one horizontal Bar alias was not established by that census. This fresh result
is distinct from the historical construction-only 466 census.

The pre-change native RED passes in both profiles, receipt SHA
`c3a34d1237f86a55a54f4160bd0adb943ed4c86e0b427ab8f2f7d2927a219da9`.
The actual expanded realized graph refuses the old budget without pretending
that unmaterialized List rows are absent. The bounded production change raises
only shared whole-tree/qualified ancestry storage to 512 descendants, mixed
Window owner storage to eight and the real-axis batch to fifteen. Direct-root
arity, Box and Form local limits remain 256; List, Flow and Tab local 256 limits
are explicitly independent. Menu weighted row-node cost remains 253, pure
Viewport pair routes remain seven, and Stack remains at twelve pages.
The [layout contract](../architecture/layout-model.md) defines the independent
limits and unchanged ownership/guard rules.

Before the subsequent defensive local-arity correction, actual Demo GREEN
passes in FreeBSD Debug and Release, receipt
`build/tmp/dd08-c2t-v1/native-ready-green-v1/receipt.json`, SHA
`00dd5554e5373f4e7bee7dc22d4218c9241d25594ef823cac4d61eae8d00f705`.
All 1,199 source inputs, five logs and both binaries were freshly verified;
cleanup errors are empty and owned Xvfb exits zero. The run uses the observed
default client allocation after real native animation dispatches settle startup.
All twelve
actual pages preserve the preceding same-input Legacy Geometry, measurements
and axis values over the complete realized graph. Three exact warm checks per
page give 36 warm checks; no additional settle pass was needed. Restoring
Overview also passes. Temporary Window diagnostics were removed; no page grammar
was widened to bypass the initial startup-state refusal. This is neither an
all-resize qualification nor a claim that the current 481 descendants can never
grow beyond 512 as List pooling changes.

Preserved failures distinguish the initial static predicate compile correction,
Menu test assumptions that wrongly conflated the global bound with its independent
253 weighted row-node ceiling, and a shared Layouts fixture whose two routes
require different results: a direct generic Column with 241 children admits,
whereas the sole-Viewport route retains its closed eleven-child grammar and
refuses before Provider work. The intermediate unconditional refusal was also
incorrect for the direct route; the corrected test explicitly branches on its
actual attachment mode and retains both proofs. Other former
257-descendant fixtures use actual local arities at or below 256; direct-root
256/257 refusals remain distinct from global 512/513 checks. The startup diagnostic
refusal was a probe animation-state premise, not evidence for arbitrary
production grammar expansion.

Full regression also exposed a production preflight gap, not a test-premise
error: the former global 256-descendant ceiling had implicitly prevented a
Box with 257 immediate children. With a 512-descendant budget, Window must
explicitly apply the existing Box-local arity predicate before candidate
capture, including nested and manually traversed Stack paths. The defensive
correction preserves the 256-child limit and clean Legacy refusal. A separate
nested Column-to-Row fixture with 257 Labels totals only 259 descendants and
checks recursive refusal before Provider preparation. Final full regression
and the actual Demo GREEN rerun both pass with this correction.

The final native rerun passes in FreeBSD Debug and Release, receipt
`build/tmp/dd08-c2t-v1/native-final-green-v1/receipt.json`, SHA
`682d02dbb4fa6850fca985ca5960394169a29fc0c808842d2d19a64224b2758a`.
Both profiles retain the actual 481-descendant graph with fifteen List rows,
all twelve pages and restored Overview, 36 exact warm checks per profile and
zero additional settle passes. All 1,199 source inputs, five logs and both
binaries were rehashed; all fences pass, cleanup is empty and owned Xvfb exits
zero. This supersedes the earlier pre-defensive-fix GREEN for final qualification
at the observed default client allocation; it does not qualify all resizes.

Final compiled type observations are Window 9,128 to 9,296 bytes (+168),
unchanged Scroll_Owner_Slot 168 bytes, and Multi_Guard 248 to 264 bytes (+16).
The verified receipt is `build/tmp/dd08-c2t-v1/compiled-final-v1/sizes.json`, SHA
`3f2ae59520ab553759f147e78062fb0ac31af429aee8b719aafcc120a1173486`.
The corresponding `stack.json` receipt SHA is
`f216d1885ac98e06c9bb4f57b04ff044b396daf1a0844e03a003abdc4d720808`,
with current Window object SHA
`ee13ba203f93cc518a1b22c903233dd08ca307a4408cd0999991003b6a190137`.
The inspected Debug retained-census stack-subtraction instruction is 0x1040 versus 0x840 (+2,048 bytes),
and the authority instruction 0x20a8 versus 0x10a8 (+4,096 bytes). These individual
instruction operands exclude separate pushes and are not total call-stack
usage or stack high-water measurements. Neither those
frames nor fixed type sizes measure requested heap, actual vector capacity,
allocator overhead or process retained memory.

Final FreeBSD full regression and consumer gates pass in both profiles on
source map `fe46787e`, receipt
`build/tmp/dd08-c2t-v1/capacity-full-v6/receipt.json`, SHA
`25814aa72147754ea9e52603c435737cd2bb7ea101212cee2b1b7f26c7064aa8`.
All 54 steps pass. Each profile reports 128 suites, 1,526 cases and 1,202,021
assertions; Label reports 77 cases / 89,470 assertions and Density 49 cases /
993,415 assertions. All 1,199 source inputs, 55 logs and both binaries were
freshly rehashed, four dependency fences remain unchanged, errors are empty
and owned Xvfb exits zero.

Exact implementation commit `43ce52f32f963bbcb65ed3e3f43b1c879254c815`
passes Linux Debug and Release full regression, receipt
`build/tmp/dd08-c2t-linux-v1/full-v1/receipt.json`, SHA
`da8f07d5039cb3631d2f261547b9675940073a0a65f73d588d3bf5e553197e0b`.
All 54 steps pass. Each profile reports 128 suites / 1,526 cases / 1,203,691
assertions, Label 77 / 89,470 and Density 49 / 995,092. All 1,199 source inputs,
55 logs, both binaries and 421 dependency inputs were freshly checked; all
fences pass, errors are empty and owned Xvfb exits zero. The owned supervisor
has exited. Platform assertion totals are recorded independently, without
inferring their cause or claiming cross-platform pixel equality.

Linux actual Demo native qualification also passes in both profiles, receipt
`build/tmp/dd08-c2t-linux-v1/native-green-v1/receipt.json`, SHA
`208e1c95c14c7988cdd770b01c729db93b98e7d990bb98545a247576ef239034`.
Each profile visits all twelve actual pages and restores Overview with 481
descendants and fifteen List rows, 36 exact warm checks and zero additional
settle passes. All 1,199 source inputs, 421 dependency inputs, five logs and
both binaries were freshly rehashed; all fences pass, cleanup is empty and
owned Xvfb exits zero. All owned C2t jobs are terminal. FreeBSD's compiled-size
and individual Debug stack-instruction evidence remains platform-specific.

C2t's bounded functional work is qualified on the recorded FreeBSD and Linux
builds, with separate FreeBSD static-size evidence; whole-DD completion is not
implied. After final document reconciliation and synchronization, C2u is the
next bounded unit:
measure actual assembled Demo CPU and requested-live allocation on a frozen
workload. Duration remains a later cost gate. Those cost gates are still open; no C2t measurement is
relabelled as whole-Demo retained or CPU evidence.

No whole-Demo CPU, unsampled heap peak, allocator/RSS, physical mixed-form/font
acceptance or whole-DD completion is claimed. User aesthetic acceptance of the
separate R8 UI remains open; no automatic R6 or Nimf/Clair/Cim change is included.

### Previous qualified checkpoint: C2s

**2026-11-03 DD-08 C2s: actual Selection directed Drag_Surface ownership —
FreeBSD and exact-commit Linux functional and bounded retained verification
qualified.**
The original public-constructor Selection fixture measured 33 page Widgets and
38 complete Window-root Widgets, including both genuine Surface-owned Labels,
Combo content and hidden descendants. Native old-API admission refused at the
unique Selection assertion after positive Legacy allocation. The archived RED
under `build/tmp/dd08-c2s-v1/paused-before-ui-v1` was reapplied after the separate
R8 UI unit closed at `2bb82d33`; the rebase preserves every R8 Frame parity test.
Fresh `red-v2/receipt.json`, SHA
`e35c05e6887588148af8f417f9d363c71c9e2bad130d893fcd6a56f8a41fec8c`,
preserves the repeated 33/38 census and intended native admission refusal.

The new directed owner stages its original Label through the existing three
preparation phases and is admitted only through supported Box-owned paths.
Ordinary, hidden-page intrinsic, locally inactive and permanent-empty roles
remain distinct. Original-root/current-child proof precedes publication; child
cleanup precedes parent release, and uncertain cleanup retains quarantine.
The [layout contract](../architecture/layout-model.md) owns these rules.
No direct-Window generic grant, inner Button-only Stack widening, new Window
DnD session owner, Theme metric or UI geometry change is included.

Verified `focused-v4/receipt.json`, SHA
`2cfb3ba1eedb69ab9461b8c01e39ca1c107eb67af6ad5db5f3615227c07fd9fb`,
passes both profiles' 46 total steps with source/dependency/log/binary/identity
fences and owned-Xvfb cleanup. This receipt covers the initial public matrix,
not later direct-owner, typed-callback or Surface destructive-cleanup additions.
The public matrix uses distinct non-explicitly-Legacy-seeded and seeded Native
and Reference fixtures, exact warm Provider/revision/hold checks, same-input
Legacy parity, paint-only hover/equal-text behavior, hidden/local-inactive and
empty-target roles, Theme/text-scale changes and finite/tiny public resizes.
The empty target has the actual 32/37 graph after removing its one owned Label.

Preserved failures distinguish the private type/component name collision,
strict test declaration warnings, and the missing ordinary Stack-page nested
Row admission branch. The latter was repaired at its exact Box-owned path,
without widening generic Window controls. The later `focused-v5` isolated-test
enumeration visibility failure is compile-only. Expanded `focused-v6/receipt.json`, SHA
`9068b0598f0f8526bcbdf5be3f51a659d310652cd0ecb8c98b39e5bbfab0daa1`,
passes both profiles and all 50 steps: each reports Label 77 / 84,291 and
Density 49 / 846,484. All 51 logs were rehashed, source/dependency/binary/identity
fences hold, and owned Xvfb exits zero. This is an intermediate expanded gate,
not the final source qualification. Typed hooks are not pointer-event routing;
retained/consumed child cleanup probes are not a claim that arbitrary Legacy
Provider callback retirement is safe.

Final FreeBSD `full-v1/receipt.json`, SHA
`9685c9b4564427e17c72f9f3f17db25b96dc58089b01a9f580634d41cbe328f9`,
passes all 54 steps on the final expanded source, including the later once-only
and public-scope regressions and retained instrumentation. Each profile reports
Label 77 / 84,291, Density 49 / 853,578 and canonical 128 suites / 1,526 cases /
1,056,986 assertions. SDK, Theme, ABI, C/Ada and Demo consumer gates pass in both
profiles. All 55 logs and binaries were rehashed; source/dependency/identity
fences hold and owned Xvfb exits zero. The maintained parser/native C and Ada
suite separately passes all 18 tests, receipt SHA
`a2c6ccbbe7f7bdba20c1deeb51e6e7cd25d786f82f69a775b79dce5b0b0df55a`,
with log SHA
`1e5c535e9deb4469d08cec1f52d57f0c0d26821e0db74fa839512af6ed482e44`.
The exact-commit Linux functional result is recorded separately below.

Compiled FreeBSD Debug DWARF shows Surface Object storage increasing by 112
bytes and Box Child_Slot by 8 bytes per allocated capacity slot, with Window
storage unchanged. The slot delta is not limited to the two Surface children. These are
exact compiled type-size deltas, not requested heap, retained graph cost or a
whole-Demo performance result. Final object receipt SHA
`bffacbe0c8b913480d9a87c7d618f61cb0697e65fcd9b99567b7230a120c6f7e`
was rechecked against all six compiled objects after the full run. All 1,199
source inputs retain canonical map SHA
`ce6741eb2e76114037aeab3188f46d5e34ba8f8baae708b9e7715b34aca9e6fc`;
full-test binaries and both retained runs' inputs and snapshots were rehashed.

Actual Selection requested-live retained measurements pass in both profiles:
`heap-debug-v1/1/receipt.json`, SHA
`ad485a04b68b3a83739d4d0b4efd2b814b9a8dde47f4e1f7463db8e46ed234e5`,
and `heap-release-v1/1/receipt.json`, SHA
`1f1b7f5933a9a92302cbf17f1a29bdfddb01e4baf18aae24b864cb4f7a70f299`.
Each executes one case / 25,527 assertions, exits zero, has an empty cleanup-error
list and owned-Xvfb exit zero; output hashes were rechecked. Both profiles report
the same whole-process requested heap bytes: runtime-ready 355,407; attached
458,519; cold-inflight 488,687; cold-settled and visible-warm 463,535;
hidden-inflight 493,607; hidden-settled and hidden-warm 463,535; fixture-closed
77,047; scope-closed 75,935. These are process snapshots, not Surface-only bytes.
The recorded automatic-sample maximum is 498,347 bytes, not an exact transient
peak. Each mode executes 128 warm prepare calls without additional Provider work.

The actual 38-Widget fixture census has hold sums 2 attached, 63 inflight and
2 settled. Settled resource inventory is 17 layouts, 15 paragraph resources and
16 Provider references; teardown reports zero for all tracked resources. Hold
sums cover the fixture census, not every process owner. Hidden-phase callbacks
may belong to another page in the same whole-root transaction.

Exact disjoint allocation-leaf attribution, with each leaf matching at most one
category, reports the same values at both inflight phases: Surface Prepared
creation 1,184 bytes; Box Prepared creation 2,200; Box child-slot vector capacity
reservation 9,400; Stack Prepared creation 1,992; and Label Prepared creation
under Surface capture 1,504. Each named category is zero in the settled, warm
and closed samples. This is observed attribution, not a calculated slot count
or designated-payload estimate. Unknown-stack allocation remains 61,811 bytes
at every phase and is not attributed to this owner or used to claim zero leaks.

Exact implementation commit `1df3f225` passes Linux Debug and Release, receipt
`build/tmp/dd08-c2s-v1/linux-receipt.json`, SHA
`b3067343d5a490ec58ba6659f81e280cfcb82e8d1a563a7509b0000899c44093`.
All 54 steps pass; each canonical run reports 128 suites / 1,526 cases /
1,058,656 assertions, with Label 77 / 84,291 and Density 49 / 855,255.
All 55 logs, binaries, 1,199 source inputs and 421 dependency artifacts were
rehashed unchanged; owned Xvfb exits zero and the owned supervisor is absent.
The Linux maintained parser/native C and Ada suite also passes all 18 tests,
exit zero, with log SHA
`90ce32b153105a2a290d3b883b26e910a858921c74157540f072b1425d6ea797`.
FreeBSD and Linux assertion totals are recorded separately; no cause for their
difference or cross-platform pixel equality is inferred.

Linux actual Selection retained measurements also pass in Debug and Release,
under `build/tmp/dd08-c2s-linux-v1/heap-{profile}-v1/1/receipt.json`: Debug SHA
`a8f66629981d9004b85f2c409afa35cf48d40f12e5b2a02ee36710c198db0a7f`,
Release SHA
`42cd92344f069e9b1b7b6f078d00d0171fd619764b79cfadfeab4c5fad45ac40`.
Each executes one case / 25,527 assertions with test and owned-Xvfb exit zero
and an empty cleanup-error list. Both profiles report identical whole-process
requested heap bytes: runtime-ready 411,838; attached 524,150; cold-inflight
554,318; cold-settled and visible-warm 531,566; hidden-inflight 561,638;
hidden-settled and hidden-warm 531,566; fixture-closed 131,886; scope-closed
130,374. The automatic recorded-sample maximum is 572,926 bytes, not an exact
transient peak. Each mode's 128 warm prepare calls leave Provider work unchanged.
The same 38-Widget fixture has hold sums 2 / 63 / 2 across attached, inflight
and settled phases, with 17 layouts, 15 paragraph resources and 16 Provider
references settled and all tracked resources zero at teardown. All collector
inputs, ten snapshots per profile and logs were freshly rehashed, alongside
full-run source, dependency and binary fences; all owned jobs have ended.
No Linux named-stack attribution, RSS, allocator-footprint or general leak
claim is made. FreeBSD category observations above remain platform-specific.

After final documentation commit and synchronization, the next bounded DD step
is a fresh assembled actual Demo census and admission/budget assessment. The
historical 466-descendant construction census is not a current inventory; it
does not justify raising the existing 256-descendant admission cap or repeating
already-qualified component work. Whole-Demo CPU/cost is a separate
whole-DD gate; these bounded Selection snapshots do not qualify its assembled
admission, quantitative performance or physical acceptance. The completed shared
R8 contour unit and its pending user aesthetic decision are preserved; no
automatic R6 change or Nimf/Clair/Cim edit is authorized by this DD unit.

### Previous qualified checkpoint: C2r

**2026-11-03 DD-08 C2r: concrete Drag_Surface and Theme extraction —
FreeBSD and exact-commit Linux Debug/Release qualified.**
The [DnD contract](dnd.md#concrete-drag_surface-contract) owns the ordinary
text-bearing surface, at-most-one Label, six borrowed non-draining callbacks and
explicit paint intent. Theme owns nine semantic metrics and common inside-border
policy. The Selection demo replaces its two custom DnD boxes without adding a
Window session owner or Prepared admission. Logical dimensions, bounded Offer
and visible status remain; the old centered outline is intentionally normalized,
not claimed pixel-identical. Frame boundary 1 and endpoint buttons are untouched.

Five new component cases cover logical measurement and command-level inside-border
policy, six direct hook failure/recovery paths, self-clear/replacement and retained
retired-object refusal, sequential child removal/reparenting/destruction, and one
actual Window drop with unchanged-target motion. Explicit Reference paragraph
resources exercise cache/terminal-revision guards and two safe size-policy Compute
reentries with stale-result refusal and recovery. One new Theme case covers nine
metric defaults, coherence and equality. The existing unchecked raw-Metrics fixture
now mirrors all 28 fields, with a positive conversion witness and nine additional
negative-representation lanes; its case count is unchanged. The public SDK allowlist
and existing Ada shared-link smoke exercise the new exported package.

Preserved failed runs under `build/tmp/dd08-c2r-v1/` distinguish:
- `full-v1/receipt.json`: production compile-only base-view selector access and a
  redundant initial assignment; SHA
  `21beba48d18282111846b09c0eabe1bb880317214573ce9bcff6bf33dfe47f39`.
- `full-v2/receipt.json`: new-test compile-only class-wide Tag, access equality
  visibility and exhausted-case corrections; no oracle change or runtime. SHA
  `9c751c752f33d02ffda972780c901c4865fc7e7ee46153ff10742c2c900fa374`.
- `full-v3/receipt.json`: the old raw-Metrics representation still had 19 fields;
  its structural fixture correction restores the 28-field schema. SHA
  `bc8e17bc3116d564a69f232b48be0acef62443fbc7bf7c8e3e36fce16e922aeb`.
- `full-v4/receipt.json`: the first new runtime resource oracle exposed a test
  fixture binding mismatch. The Reference Window/runtime fixture did not select
  the instrumented text Provider. Explicit acquire, post-attachment factory binding
  and paragraph emission restore the intended fixture, with exact final Provider
  and resource inventory checks. The strict paragraph oracle was not weakened and
  no production correction was required for this failure. SHA
  `c9381fdd366e2ee1e631c9fed5609ee5db8f0c686528fed9ae0a25455a92f658`.

Final FreeBSD Debug/Release `full-v5/receipt.json`, SHA
`3c295d849abd747a6c44603959b7b74516575e88e9d0443b7766a5ba67076af2`,
passes all 50 steps: each profile has 128 suites / 1,523 cases / 977,684 assertions,
Label 77 / 84,289 and Density 47 / 774,541. SDK-interface, Theme-boundary, ABI,
C static/shared, Ada shared and Demo consumer gates pass. The 10 successful commands
and 40 expected exit-86 steps include existing isolated modes, not new Drag_Surface
destructive-fault modes. All 1,197 source inputs, 51 logs, four dependency archives,
two binaries, driver, identity/index and cleanup fences were verified; owned Xvfb
exited zero. The tested pre-document source map is
`22a4791c0789b39fdd0736b60580987ad73a058f82f905f4d5fecf8db8798f38`.

Exact implementation `9e476a83c22e045c274b688cab00d3208936f775` also passes
Linux Debug/Release's 50 steps and consumer gates. Each profile has 128 suites /
1,523 cases / 979,354 assertions, Label 77 / 84,289 and Density 47 / 776,218.
Receipt `build/tmp/dd08-c2r-linux-v1/full-v1/receipt.json` has SHA
`afd57c734087ced26948ce648cb8a6b1f0bb5eacdc9f2a1db8f9a37d0f39dfb9`.
All 1,197 source inputs, 51 logs, 421 dependency artifacts, two binaries, driver,
identity/index and source fences were independently verified; owned Xvfb exited
zero and the owned supervisor was absent after completion. The final implementation
source map is
`d40334ef9bc0a1e0b421a605337f00362673b546176168fb0b0d08aa62b5c613`.
Both worktrees were verified clean at that implementation commit before this
reconciliation. FreeBSD's pre-document evidence and Linux's final implementation
evidence remain distinct. Platform assertion counts are preserved without an
inferred cause or pixel-parity claim.

This is not pixel/physical acceptance, concurrent callback draining, arbitrary
destructive reentry into an active Legacy Label Provider, or exhaustive DnD stress.
The Demo App/status migration is source-reviewed and built, not executed by the
generic fixtures. New component/handler state and Theme fields are not storage-free;
no measured heap or whole-Demo performance conclusion follows from source review.
Selection Prepared ownership and whole-DD completion remain open.

C2r is closed at `834d9b03`; the Demo License visibility check is complete.
The separate [shared R8 contour unit](common-widget-border.md#current-checkpoint)
is implemented and automated-qualified on FreeBSD and Linux. C2s established
actual Selection page/root census 33/38
and the expected old-API admission refusal; its test-only RED is archived under
`build/tmp/dd08-c2s-v1/paused-before-ui-v1` and is absent from this UI unit.
The UI reconciliation is now closed at `2bb82d33`; the C2s checkpoint above
records the resumed implementation and its still-open qualification gates.
User aesthetic acceptance remains open
and does not authorize an automatic R6 change.
Whole-Demo CPU/retained costs, requested heap and physical acceptance remain open;
preserve the Nimf/Clair/Cim exclusions.

### Previous qualified checkpoint: C2q

**2026-11-02 DD-08 C2q: actual Tab directed Prepared ownership —
FreeBSD and exact-commit Linux Debug/Release qualified.**
The [Tab contract](tab-view.md#directed-prepared-ownership) owns the narrow route:
ordinary Stack page Column → concrete Tab → selected shallow Column. Genuine
header resources and selected-page Box obligations remain directed and separately
owned, with child-before-header cleanup. All hidden real pages stay in the
original-root census. Explicit Tab admission and existing full-root Field
authority are distinct; sibling/default scope is not broadened. No new Window
owner, axis, global framework or Stack page cap is added.

The actual Demo fixture retains twelve tabs, both interactive pages, four
controls with owned Labels, and the genuine status callback; App click execution
is omitted. Runtime census establishes 46 gallery Widgets / 51 shallow Window
Widgets, including the five-intermediate-ancestor Field route. Native and
Reference fixtures are Legacy-seeded, not cold-first materialization. Expanded
coverage includes the thirteenth interactive Dynamic Tail and empty state,
selected/outer-hidden/locally inactive modes, explicit grant/default-scope
refusals, exact header/Geometry/hold preservation, settled warm and same-envelope
Legacy comparison, title/equal-input/root-ABA/wheel witnesses, first/final title
create/compute failures and title/selection Provider reentry. Four isolated modes
cover first-title retained/consumed destruction in ordinary/intrinsic ownership,
independent sibling drain and terminal quarantine without retry.

Preserved failures distinguish protocol, fixture and production defects:
- The original native old-API admission RED, before Reference execution, is
  `build/tmp/dd08-c2q-v1/red-v1/receipt.json`, SHA
  `2541d10817e0fa6a6a47f189d3993870fa5418d82089dc38355061c521f2181a`.
- The first production build omitted required `allow_page_scroll` on a selected
  Column intrinsic-cache call. Explicit `False` preserves its narrow grammar;
  no runtime executed. `basic-green-v1/receipt.json` has SHA
  `8ea3d0b444eb2939a1b839dfbe86ee0a72121ee65c8ac99ad46b28bef8c1a621`.
  Corrected basic Debug admission passed 19 steps; `basic-green-v2/receipt.json`
  has SHA `e473e77798a75f41e8806384a160d38aa2b4ef64d15e6b11a381fd0d5f0ed98e`.
- Expanded tests initially omitted Stack's allocation phase before positive
  currentness. `expanded-v1/receipt.json` has SHA
  `e45f55bad145fc288e77d87618f20ecb1216b9db4b4798581871744793080b7f`.
  Tests now complete that phase. The older C2n stale-negative lane also gains
  allocation and a positive pre-mutation witness; its earlier negative alone
  was not a valid stale-proof witness. No production guard was weakened.
- The next exact strip-preservation failure, `expanded-v2/receipt.json` SHA
  `50caf726298e7328e5d0096689de203e1ced7b0249c6f35880c364f08f193fe2`,
  led to diagnostic SHA
  `1cbd7b296eb6682619d4276a1ed9eb4b603be98a6653795a12ff8918be5fb904`:
  lane 9 changed only offset 96 → 0. Label capture's required setter-deferral
  routing was incorrectly treated as intrinsic-receipt provenance. The minimal
  Label.Prepared fix removes only that flag rejection, retaining intrinsic/
  ordinary validity, dirty-state, revision, factory/theme and boundary checks.
  Targeted tests prove capture/prepare/certain discard preserves the intrinsic
  receipt, while real setters still invalidate it without Provider work under
  root. Ordinary drawing authority is unchanged.
- The Reference titles actually occupy width 412 and fit viewport 800. The
  overflow prerequisite failure is confirmed by `overflow-diagnostic-v1/receipt.json`,
  SHA `f9df4b43f5776f31ac03e34b7e613afa07c72df7def88034a53c9dbc4bea0c0e`.
  The wheel lane now uses a real Window resize to 300, then restores 800; actual
  titles and strict overflow/stale/warm checks remain unchanged.
Relative receipt paths above are under `build/tmp/dd08-c2q-v1/`.

Final FreeBSD Debug/Release qualification passes all 50 steps: each 127 suites /
1,517 cases / 977,545 assertions, Label 77 / 84,289 and Density 47 / 774,541.
This includes 40 expected exit-86 isolated steps, with all four new Tab modes
independently logged per profile, and ten successful build/test/consumer steps.
SDK interface, Theme boundaries, ABI, C static/shared, Ada shared and Demo gates
pass. All 1,193 inputs, 51 logs, four dependency archives, two binaries, driver,
index/source/identity fences and Xvfb exit 0 were independently verified.
Receipt `build/tmp/dd08-c2q-v1/full-v1/receipt.json` has SHA
`93a239d4c7be810f81c315fbb12d5a4047217241a397b8940a821b307920b681`;
the tested pre-document source-map hash is
`b312559c6c04cf2f68114b8d4eeedf93bc6cfe9a596bb4268813993614b8c875`.

Exact implementation `4e70ffaf2bb4d6fdaf4f9fa72845a84e7bafdf0c` also passes
Linux Debug/Release full qualification: each 127 suites / 1,517 cases / 979,215
assertions, Label 77 / 84,289 and Density 47 / 776,218. All 50 steps and consumer
gates pass. All 1,193 source inputs, 51 logs, 421 dependency pins, two binaries,
driver, index/source/identity fences and Xvfb exit 0 were independently verified;
the owned supervisor has terminated. Receipt
`build/tmp/dd08-c2q-linux-v1/full-v1/receipt.json` has SHA
`d2391c523f6aaa182f38aacc6b680d8ef6a92986eaea3646003fc8261c3a24e9`.
The implementation source-map hash is
`01f8dff52438ca25735a28ba6faa4d24bde22285356f99ada33460b7a7dcca45`.
Linux qualifies the exact implementation commit including its initial documents;
the FreeBSD receipt above remains pre-document evidence. Platform assertion
counts are recorded separately without inferring a cause or pixel parity. Both
worktrees were verified clean at that implementation commit before reconciliation.

Source adds two Box Child_Slot candidate pointers, Tab owner/cache state and an
actual-title-count candidate header array. FreeBSD Debug DWARF AFTER records
Tab.Object 2,336 bytes, Tab.Prepared.Candidate 440 bytes, Header_Slot 80 bytes,
Box.Child_Slot 512 bytes and Box.Candidate 408 bytes. Receipt
`build/tmp/dd08-c2q-v1/compiled-after-v1.json` has SHA
`450bda5e43e0b3b105e6ce5ca6e5cfe5a0f51731ad1ad0c7b7871552dd9ad1c3`;
exact object hashes/DIE evidence still match after the final build. These are
static sizes only, not requested heap, RSS or a fresh BEFORE/AFTER delta.

This does not qualify arbitrary Tab trees, 128-tab Prepared operation, null-
factory preparation, exhaustive callbacks, general width/scale matrices or
cold whole-Demo transitions. Earlier Legacy coverage remains separate. Actual
requested heap, whole-Demo CPU/retained costs, Selection custom DnD and physical
acceptance remain open. C2q's bounded directed-owner unit is qualified on both
hosts. Its final reconciliation is closed; C2r above owns the active ordinary
Drag_Surface extraction. Prepared ownership remains later work.
Preserve Frame boundary 1, endpoint-button
behavior and the Nimf/Clair/Cim exclusions; whole-DD completion is not claimed.

### Previous qualified checkpoint: C2p

**2026-11-02 DD-08 C2p: private Tab scalar extraction used by Legacy —
FreeBSD and exact-commit Linux qualified.**
Four private pure scalar helpers are immediately consumed by existing Legacy
header synchronization, measurement and arrangement. The
[Tab layout contract](tab-view.md#shared-private-scalar-equations) owns their
successful arithmetic and refusal semantics. No public API, record field, owner,
page cap or Tab Prepared admission is added. Selected-page-only content work,
all-title header measurement and the twelve-tab Demo plus thirteenth Dynamic
Tail remain intact. Source equivalence is not a compiled-size or heap result.

Two maintained cases extend Tab's earlier twenty-two cases. Literal scalar
oracles cover negative-extent rejection and extreme text extents, saturating
padding/minimums,
finite/unbounded original constraints, raw measurement composition and signed
allocation widths with zero/narrow/extreme heights. Four stateless Tester probes
forward to the production helpers. A separate Legacy fixture verifies empty
state, the actual factory-free minimum of 32, selected-child original-constraint
handoff with loosened minima, final narrow/zero allocation and untouched hidden
page measurement/geometry. Earlier resource/header and 128-tab regressions stay
unchanged; these new tests do not establish heterogeneous-title-height, new
Provider-failure, Prepared or dynamic-storage coverage.

The first Debug
canonical run exposed a test-oracle error: negative measured extents raise
Constraint_Error under the existing conversion contract rather than clamping to
zero. Its first 19 Debug steps passed, then canonical failed; Release did not
run. Receipt `build/tmp/dd08-c2p-v1/full-v1/receipt.json` has SHA
`3cbe7f6486e5f48370505ae5234642bf83b98f01513b649bce49ec9133e8dda8`;
21 logs and source/dependency/binary/identity fences were verified, with Xvfb
exit 0. Corrected tests independently require negative width, height and
allocation-height refusal while preserving raw signed allocation width. The
production extraction remains unchanged. For malformed measured height it
intentionally refuses before either header scalar write, unlike the old partial
width update; successful arithmetic and resource ownership remain unchanged.
This does not make all header work transactional.

Corrected FreeBSD Debug/Release full qualification passes all 42 steps: each
127 suites / 1,516 cases / 924,965 assertions, Label 77 / 83,767 and Density
46 / 722,483. Tab has 24 registered cases, retaining the earlier twenty-two.
Consumer SDK interface, Theme boundaries, ABI, C static/shared, Ada shared and
Demo gates pass. All 1,191 inputs, 43 logs, four dependency archives, two
binaries, driver, index and source/identity fences were independently verified;
Xvfb exits 0. Receipt `build/tmp/dd08-c2p-v1/full-v2/receipt.json` has SHA
`6e54b33aead3e015b45f319c12ebc4b94082db0956ccf19687b53270fcc622b8`.
The tested pre-document, pre-comment source-map hash is
`bd12bd5884973713c2e46e938f4eb7c1212329e603e6b944646b0feb80ce8321`.

After that run, the private spec comment changes only 'already physical metrics'
to 'resolved metric extents'. Exact complete-line replacement and reverse-byte
proof preserve every other byte and executable token. The reviewed comment-only
diff SHA is
`292afc94827620be9ce205551c47856261b4f9c42ae990f7dd4b8f5651792fee`.
The FreeBSD receipt qualifies the pre-comment source, not an identical final
source map. Exact final implementation `5239e54d`, including the comment
correction, passes Linux Debug/Release full qualification: each 127 suites /
1,516 cases / 926,635 assertions, Label 77 / 83,767 and Density 46 / 724,160.
All 42 steps and consumer gates pass. All 1,191 inputs, 43 logs, 421 dependency
pins, two binaries, driver, index and clean-source/cleanup fences were
independently verified; Xvfb exits 0 and the owned supervisor has terminated.
Receipt `build/tmp/dd08-c2p-linux-v1/full-v1/receipt.json` has SHA
`14a9a869cfb76e969a11d179d1fb37448be668220fc88905db4f097269c3eab1`.
The final implementation source-map hash is
`ae3eb9eb4016ed30c12cbf3d0621aa280f92efac6160ef7e48d224003a32d0bd`.
Platform assertion counts remain distinct; no cause or pixel parity is inferred.

C2p's bounded scalar prerequisite was reconciled and synchronized at
`f493c34d`. C2q above now owns actual Tab Prepared integration and its pending
gates. The C2p receipts retain their pre-comment FreeBSD versus final-source
Linux distinction. No old-API runtime RED is claimed for C2p. Whole-Demo census,
CPU/requested-versus-retained allocation and physical acceptance remain open;
Selection custom DnD stays Legacy.

### Previous qualified checkpoint: C2o

**2026-11-02 DD-08 C2o: concrete Tab selection callback prerequisite —
FreeBSD and exact-commit Linux qualified.**
The existing virtual selection hook gains an optional borrowed callback/context
pair for its default implementation. The actual twelve-tab Demo now constructs
the concrete Tab_View and registers its existing status callback rather than
using a derived Demo type. Existing selection, title, focus and dynamic-tail
actions remain in place. This is not Tab Prepared ownership/admission, Selection
custom-DnD admission or whole-DD completion.

The [Tab notification contract](tab-view.md#selection-notification-extension)
owns Alive checks, atomic pair snapshots, off-boundary invocation, borrowed
lifetime, no-drain clearing and explicit derived base chaining. Registration has
no layout or notification side effect. The single virtual notification and its
existing receiver lifetime protection remain unchanged. Two borrowed fields are
added per Tab; no Window owner, global registry or Prepared candidate is added.
Source field count is not a compiled-size, allocator or retained-heap result.

Two maintained test cases extend the existing twenty Tab cases: exact concrete
identity and semantic notification counts; passive registration/replacement/
clear; off-root reentry, self-clear, replacement, exception and root destruction;
retained-retired Alive refusals; and derived suppression/explicit base chaining.
Self-clear proves that the current call may finish, not exhaustive cross-task
race or callback-drain behavior. The earlier twenty cases passed the preceding
C2n full suite; this additive API has no old-API runtime RED claim.

FreeBSD Debug/Release full qualification passes all 42 steps on the first
attempt: each 127 suites / 1,514 cases / 924,931 assertions, Label 77 / 83,767
and Density 46 / 722,483. The canonical Tab suite passes with 22 registered
cases, retaining the earlier twenty and adding these two. SDK interface, Theme
boundaries, ABI, C static/shared, Ada shared and Demo gates pass. All 1,191
inputs, 43 logs, four dependency archives, two binaries, driver, index and
current-source fences were independently verified; Xvfb exits 0. Receipt
`build/tmp/dd08-c2o-v1/full-v1/receipt.json` has SHA
`7be80e3281b5af4b4580c5a551290baa05025d8eddf1116d9a93b040d653005c`.
The pre-document source-map hash is
`37a069071a27577b55a0c8b0e6a83bd3305e7c5b7946ace2b9a06bc48cf99f62`.
There is no failed C2o run or old-API runtime RED claim.

Exact implementation `6ae6fb0d50147d72f619a30ea06c76251b5d304a` passes Linux
Debug/Release full qualification: each 127 suites / 1,514 cases / 926,601
assertions, Label 77 / 83,767 and Density 46 / 724,160. All 42 steps and consumer
gates pass. All 1,191 inputs, 43 logs, 421 dependency pins, two binaries, driver
and index/provenance/cleanup fences were independently checked; Xvfb exits 0
and the owned supervisor has terminated. Receipt
`build/tmp/dd08-c2o-linux-v1/full-v1/receipt.json` has SHA
`da8149dd54b4c593130f9d2e502bd18c84a078c8d6e9d41e58dd60fa616fb618`.
The implementation source-map hash is
`50dc70df23f89595aed390260e47d344474122d670c405f29db1356d45054b2c`.
Platform assertion counts stay distinct; their difference establishes no cause
or cross-platform pixel-parity claim.

C2o's concrete callback prerequisite is qualified on both hosts; final
reconciliation is committed and synchronized at `226e4dc1`. C2p above owns the
private pure Tab scalar extraction used by Legacy, not a Tab Prepared owner.
Preserve selected-page-only work, header measurement over
all titles, the actual twelve-tab Demo and its thirteenth Dynamic Tail; do not
import Stack's page cap. Implementation follows fresh source analysis, not this
resume statement. Whole-Demo census, CPU/requested-versus-retained allocation
and physical acceptance gates remain open. Selection's custom DnD boxes stay
Legacy; future Tab Prepared ownership requires separate assessment. Preserve
Frame boundary 1 and the exclusions on endpoint-button and Nimf/Clair/Cim changes.

### Previous qualified checkpoint: C2n

**2026-11-02 DD-08 C2n: direct settled Expander in an ordinary Stack
Column page — FreeBSD and exact-commit Linux qualified.**
This bounded bridge forwards the existing Expander/Box owner at four ordinary
Stack delegation points and the corresponding Window grammar. Default Box
callers remain narrow; paired Rows and intrinsic Button-only Stacks receive no
new permission. No record field, owner, axis or capacity is added. This is a
source-shape observation, not a new compiled-size or requested-heap measurement.
The [layout contract](../architecture/layout-model.md) owns mode, original-title-
envelope, hidden descendant and cleanup obligations.

The public-constructor reproducer uses the actual Selection Expander title and
Label/Switch content only, not its custom DnD widgets or complete page. Runtime
metadata/factory/revision proof counted seven page Widgets and twelve shallow
Window-root Widgets, including owned Labels. Detached public construction reached
the expanded settled endpoint; Legacy gave positive Expander/content geometry.
The original Window API then produced the intended native-first admission RED.
The first attempt failed compilation on a redundant test-only exception reraise;
removing that no-op handler preserved the oracle and outer fail-stop behavior.
The compile-only receipt is `build/tmp/dd08-c2n-v1/red-v1/receipt.json`, SHA
`ebe2251aaa667510a964c680c0daa350fa3e29f62b441332681c16d32f352fd9`.
Actual RED is `build/tmp/dd08-c2n-v1/red-v2/receipt.json`, SHA
`51e7b9cb9af035c7d4d9e4cd5a069799d76df359d804e226ea790d0ccfb1873b`.
Reference admission is not inferred from that native-first failed run.

Subsequent basic Debug GREEN passes 19 steps, including native and Reference
admission: Label 77 cases / 83,767 assertions and Density 46 / 714,477. The
1,191 inputs, log hashes and provenance/cleanup fences are verified; Xvfb exits 0.
Receipt `build/tmp/dd08-c2n-v1/basic-green-v1/receipt.json` has SHA
`9825f88254c0506a231d4243db779992098a33b18900c37e1540a291db8b695f`.

Expanded Debug qualification passes all 19 steps with native and Reference
lanes: Label 77 / 83,767 and Density 46 / 722,483. Selected/hidden pages,
expanded/collapsed endpoints, local inactivity, same-mode scope refusal, exact
warm/Legacy values, deep content revision/reparent ABA and actual Provider-failure
cleanup are exercised. The 1,191 inputs and log/identity/dependency/driver fences
pass; Xvfb exits 0. Receipt `build/tmp/dd08-c2n-v1/expanded-v1/receipt.json` has SHA
`4c6187d133a5115d9e78174c0c495705149c970149f220c6f28878876aeb6df9`.
Variable width, Theme/text-scale or title mutations and new destructive fault
variants are not newly qualified by this bridge test. The 16 existing isolated
modes remain regressions, not new C2n failure evidence; no new isolated mode or
storage owner is introduced. CPU/requested-heap measurements remain separate.
Final FreeBSD Debug/Release qualification passes all 42 steps: each 127 suites /
1,512 cases / 924,888 assertions, Label 77 / 83,767 and Density 46 / 722,483.
SDK interface, Theme boundaries, ABI, C static/shared, Ada shared and Demo gates
pass. Ten steps exit 0 and 32 existing isolated steps exit the expected 86;
these are regression modes, not new C2n destructive-failure coverage. All 1,191
inputs, 43 logs, four dependency archives, two binaries, driver, index and source
fences are independently verified; Xvfb exits 0. Receipt
`build/tmp/dd08-c2n-v1/full-v1/receipt.json` has SHA
`14d4fd515b0966f36955a8369f87157606a999eb086606eba8683c21300a61a0`.
The pre-document source-map hash is
`51d08dc27fb1b4ed2983bb399cdd134cd010cc61147deec54bd8969876e4db84`.

Exact implementation `fedd666befb509173eecfab55c1bdc27bbbd0e5f` passes Linux
Debug/Release full qualification: each 127 suites / 1,512 cases / 926,558
assertions, Label 77 / 83,767 and Density 46 / 724,160. All 42 steps and consumer
gates pass. All 1,191 inputs, 43 logs, 421 dependency pins, two binaries, driver,
index and provenance/cleanup fences were independently verified; Xvfb exits 0
and the owned supervisor has terminated. Receipt
`build/tmp/dd08-c2n-linux-v1/full-v1/receipt.json` has SHA
`d7053d0b0afc5ebec0190b92473d00a320bfee39cf0a5bfa1b34b0b2d944a0a8`.
The implementation source-map hash is
`01f4a0f5e7bc61984eaac65099cde26b79302502c753d94fffd0da662b6bf927`.
Platform assertion counts remain distinct; no cause or cross-platform pixel
parity is inferred from their difference.

C2n's bounded bridge is qualified on both hosts, not broad Selection admission
or whole-DD completion. Its final reconciliation is committed and synchronized
at `b236b387`; C2o above owns the concrete Tab selection extension prerequisite,
not Tab Prepared implementation or admission. Selection's custom DnD boxes
remain Legacy. Existing whole-Demo census, CPU/requested-versus-retained
allocation and physical-scale gates remain open. Preserve Frame boundary 1 and exclude endpoint-button and Nimf/Clair/Cim
changes.

### Previous qualified checkpoint: C2m

**2026-11-02 DD-08 C2m: actual immutable-adapter List ownership —
FreeBSD and exact-commit Linux qualified.**
The actual Demo constructor uses a static 10,000-item model, row height 36,
and Frame/Row/List with its bound vertical Bar. Model count is not Widget count:
the seven-Widget page / twelve-Widget shallow Window fixture additionally
contains every realized pooled Label, including hidden surplus rows. Cold
Prepared admission and Legacy-seeded admission are separate test lanes.

An explicit immutable-Label adapter capability permits bounded List-owned
preflight. Count/create/bind operations are invoked outside all LCBS and axis guards;
resource-empty rows use the qualified C2l staging transition before adoption.
The original root is reproved after callbacks, successful bindings keep immediate
row stamps, and one certainly retired outer plan is replaced by one fresh
current-root capture. Fully retired ancillary descriptors prove only fresh
structural membership, not historical identity. The bound List retains its
independent identity and obligations. The [layout contract](../architecture/layout-model.md)
owns exact authority, failure and cleanup requirements.

Window owns the genuine List candidate and its one real vertical axis; Box
passes scalars through the existing Frame-owned Row rather than inventing a
View or owning a second List candidate. A nullable List candidate pointer is
added to each of the existing seven Window scroll-owner slots, not a new global
owner or increased owner budget. The 256-descendant and 14-real-axis ceilings
remain unchanged. Locally inactive List scalar zero and ancestor-hidden
intrinsic measurement stay distinct; hidden Frame/Row/Bar shapes refuse the
route. Existing Frame behavior, boundary 1 and endpoint-button borders remain
unchanged. Storage/requested-allocation and whole-page CPU/heap costs must not
be inferred from the source shape or the model's 10,000-item count.

The maintained normal test covers cold/seeded native and Reference paths, retained
pool census, actual axis values, same-input Legacy parity, scoped capture,
callback failures, binding freshness and settled warm reuse. Four isolated
modes cover malformed attached/custom/non-leaf create results and uncertain
row-resource destruction. These bounded lanes pass the FreeBSD gates below.
Coverage is the bounded immutable 10,000-item, explicit-height Demo lane,
not exhaustive List.Prepared or all-adapter qualification. Empty/zero/automatic
height, reparent/factory ABA, alternate hidden/wrong-Bar shapes, mutable-adapter
Prepared refusal, oversized old pools and consumed/retain-release/notification
fault variants are not newly runtime-qualified here. Unchanged Legacy suite
coverage remains Legacy evidence, not proof of those Prepared variants.

Preserved failures under `build/tmp/dd08-c2m-v1/` distinguish test/compiler
issues from production evidence. Focused v1–v3 and v5 compile-only failures
received narrowly scoped vector-prefix, visibility, unused-clause or name fixes;
they establish no runtime pass.
V6–v7 exposed an overstrict immediate-warm oracle after a real offset notification:
existing observers legitimately invalidate the root after coherent publication.
The correction explicitly services the known height-change invalidation once,
then requires strict settled warm reuse; it adds no production notification
filter or retry loop. V8–v9 exposed a malformed hidden-owner fixture: appending
a third Stack child did not hide it until the fixture explicitly reselected
page 1. The retirement oracle remains unchanged. Failed receipts are retained;
these fixture corrections are not production bug-fix claims.
V10–v11 showed that the callback observer also counted explicit Legacy fixture
construction and user-callback detach/destruction. Observation now excludes only
those scopes, restores itself on exceptions, and never resets accumulated
Prepared counters. V12–v13 corrected a retirement hold oracle: observed root
2→2, Row 0→0 and Bar 1→0, with adapter retains/releases 25/25, match List observer
closure releasing exactly the Bar's observer hold. The test now requires that
role-specific equation rather than unchanged Bar holds. Neither correction
changes production behavior; both failed and diagnostic receipts remain preserved.

Debug focused v14 passes all 19 steps: Label 77 cases / 83,767 assertions and
Density 45 / 714,327. All 1,191 inputs, 20 logs, four dependency archives,
binary, driver and index fences were independently verified; Xvfb exits 0.
Receipt `build/tmp/dd08-c2m-v1/focused-v14/receipt.json` has SHA
`c816d96bcfa3e24ec70c665654e1f830bba3e35474fc4493113df3d7370b1db5`.
Final FreeBSD Debug/Release qualification passes all 42 steps: each 127 suites /
1,511 cases / 916,732 assertions, Label 77 / 83,767 and Density 45 / 714,327.
SDK interface, Theme boundaries, ABI, C static/shared, Ada shared and Demo gates
pass. Ten steps exit 0 and 32 isolated steps exit the expected 86: the existing
12 modes plus four List modes in each profile. All 1,191 inputs, 43 logs, four
dependency archives, two binaries, driver and index fences are independently
verified; all fences pass and Xvfb exits 0. Receipt
`build/tmp/dd08-c2m-v1/full-v1/receipt.json` has SHA
`33a59bdf23716743ddc9626c294b59f45b9293ee8ca840784d1b996b57b3d34e`.
The pre-document source-map hash is
`bcadc3815c852ade932df69d4340d0f7a04b43ab6602d22c9a70be3cdedda3cb`.

AFTER-only FreeBSD Debug compiled storage is Window Object 9,128 bytes,
Scroll_Owner_Slot 168 bytes, List Object 2,352 bytes, List Candidate 464 bytes
and Row_Obligation 32 bytes. The unchanged fail-closed DWARF parser records
object hashes and exact type evidence in
`build/tmp/dd08-c2m-v1/reviewed-compiled-sizes-v1/after.json`, SHA
`6c342a036d80e352fe6bd3e4f83091dbde2d18ab6249fe3442aded592e37ca18`.
No fresh compiled BEFORE or allocator request was measured; neither a byte delta
nor vector-capacity/retained-heap cost is inferred from these static types.

Exact implementation `0109436ceb595ac0753445ecf0abade6a9b83442` passes Linux
Debug/Release full qualification: each 127 suites / 1,511 cases / 918,402
assertions, Label 77 / 83,767 and Density 45 / 716,004. All 42 steps and consumer
gates pass, with ten exits 0 and 32 expected exits 86. All 1,191 inputs, 43 logs,
421 dependency pins, two binaries, driver, index/HEAD and clean status were
independently verified; all fences pass, Xvfb exits 0 and the owned supervisor
has terminated. Linux receipt `build/tmp/dd08-c2m-linux-v1/full-v1/receipt.json`
has SHA
`2e61fb61809b580d42917495ce856edbc9b1a4b0b706820634af5f584b22454f`.
The post-document implementation source maps match on both hosts:
`0a78c23a1a3885786a7d76e718f586f23d2d9b22a76ab78ec96e04d5998e3a61`.
Both worktrees were verified clean at that implementation commit before this
reconciliation. Platform assertion
counts are recorded separately; their difference establishes no font, geometry
or pixel-parity explanation. Compiled storage above remains FreeBSD Debug only.

This bounded unit uses that static footprint plus actual pool, hold and resource
cleanup evidence; no fresh requested-List-allocation campaign is required for
its closure. List vector allocator requests and whole-Demo dynamic costs remain
unmeasured under the later quantitative gate. C2m's bounded actual List lane is
qualified on both hosts, not exhaustive List, whole-Demo or whole-DD coverage.
C2m reconciliation was committed and synchronized at `24c2df3b`. The current
C2n checkpoint above owns the direct settled Expander/Stack prerequisite.
Actual Selection's custom DnD boxes stay
Legacy, and Tab remains a separate owner assessment. Whole-page CPU/heap,
physical acceptance and broader quantitative gates remain open; no percentage,
time estimate or complete 466-node Demo coverage is inferred. Nimf/Clair/Cim
and unrelated repositories remain outside the edit scope.

### Previous qualified checkpoint: C2l

**2026-11-02 DD-08 C2l: Label binding-staging prerequisite —
FreeBSD and exact-commit Linux qualified.**
Two internal Label.Prepared helpers separate attached-row intent staging from
resource-empty detached factory-identity staging. Widget text/image binding now
returns on an equal pointer before identity callbacks, linearizing at the locked
read; changed bindings retain their Legacy transition. Complete original-root
proof, actual row holds and caller-retained factory/runtime lifetimes remain
separate obligations. [Layout](../architecture/layout-model.md) owns this
contract. No record fields, candidate fields, buffers or storage owners are added;
this source-level observation is not compiled-size or requested-heap evidence.

Two additional Label cases exercise trapped identity getters, resource-free
adoption, Provider-free attached intent setters, real off-root Label preparation,
exact holds, changed-factory Legacy behavior and cold Legacy recovery. Refusals
cover wrong parent, attached/resource-owning/derived/non-leaf/boundary rows,
revision saturation and actual uncertain destruction without a cleanup retry.
Initial focused compilation failed on three redundant test alias-null assignments;
the test-only deletion preserves the oracle and failed receipt under
`build/tmp/dd08-c2l-v1/focused-v1/receipt.json`, SHA
`fbb38118bf28ba41e533b96c8b0686c876cccdaf48106d48d798a08f27350654`.
No runtime test executed in that compile-only failure.

Debug focused qualification passes all 15 steps: Label 77 cases / 83,763
assertions and Density 44 / 654,946. The 1,189 inputs, 16 logs, binary, index and
helper fences were independently verified. Receipt
`79be36dbbea631b73ef98cf1c65d97b2e8a4f8e3552da5a1bae333e7180da208`
is at `build/tmp/dd08-c2l-v1/focused-v2/receipt.json`.
Final FreeBSD Debug/Release 34-step qualification passes: each 127 suites /
1,510 cases / 857,347 assertions, Label 77 / 83,763 and Density 44 / 654,946.
SDK interface, Theme boundaries, ABI, C static/shared, Ada shared and Demo gates
pass. Ten steps exit 0 and 24 existing cleanup steps exit the expected 86;
those isolated faults are not new Label staging failure modes. All 1,189 inputs,
35 logs, four dependency archives, two binaries, driver, index/HEAD and status
are independently verified; all fences pass, Xvfb exits 0 and the owned job
terminates successfully. Receipt
`d983bab758f3db7a3ff3edf1c94c34128edf3d1188202c13d2ed5af19af2c4a5`
is at `build/tmp/dd08-c2l-v1/full-v1/receipt.json`.

Exact implementation `ca190408fc61756037bbb15a2b3dd7775985f6db` passes Linux
Debug/Release 34-step qualification: each 127 suites / 1,510 cases / 857,340
assertions, Label 77 / 83,763 and Density 44 / 654,946. All consumer gates pass;
ten steps exit 0 and 24 existing cleanup steps exit the expected 86. All 1,189
inputs, 35 logs, 421 dependency pins, two binaries, helper, index/HEAD and status
are independently verified; all fences pass, Xvfb exits 0 and the owned
supervisor has terminated. Receipt
`e813e502ed971d5dd5fa0bc4dc6eae33a1c4708917fd4733864362868bdfd476`
is at `build/tmp/dd08-c2l-linux-v1/full-v1/receipt.json` on Linux, archived as
`build/tmp/dd08-c2l-v1/linux-full-receipt.json` on FreeBSD with the same hash.
Both worktrees were clean at that exact implementation commit. Their 1,189-input
source maps match (canonical hash
`25390fd57af53524caa426dff840c764a52076a0954b172d4bb61820834dcd57`).
This qualifies C2l's staging prerequisite, not actual List admission or heap cost.
C2l reconciliation was committed and synchronized at `7a4d8ff1`.
The current C2m checkpoint above owns actual List integration and qualification. No whole-DD, whole-page
CPU/heap or physical acceptance claim follows. Preserve boundary 1 and exclude
endpoint-button and Nimf/Clair/Cim changes.

### Previous qualified checkpoint: C2k

**2026-11-02 DD-08 C2k: normalized real-axis guard prerequisite —
FreeBSD and exact-commit Linux qualified; List admission remains open.**
The actual Demo
fixture has a static 10,000-item adapter, explicit row height 36 and Frame/Row/
List/bound Hidden-border Bar. The seven-Widget page / twelve-Widget shallow
Window fixture grows by
actual pooled Label children after Legacy; fresh root proof precedes old-API
RED. The test-only forward-primitive declaration compile failure is at
`build/tmp/dd08-c2k-v1/red-v1/receipt.json`,
SHA `585ddd416e605444532a025c50f8eddf4a23f704ba7cd7d7583aa5d80728067b`.
Its declaration-only repair did not change the oracle. Actual List RED is at
`build/tmp/dd08-c2k-v1/red-v2/receipt.json`, SHA
`22f6577c0ea1cbb5a6a0877967c54836425d0ed769e52e5947be44de2c5d0892`.

The selected prerequisite generalizes existing Scroll.Prepared.Multi_Guard to
1–14 distinct real axes, permitting a future single List axis alongside paired
View axes without a fabricated partner. Pair_Guard and existing
1–7 View pair wrappers retain their contracts; Window admission limits do not
increase. All locks share one canonical address order after root LCBS.
Combined viewport/content/offset/line-step updates preflight the whole batch,
clamp against new geometry and consume one revision per effective Snapshot.
Saturated normalized no-ops remain legal. Offset-only flags do not invoke
observers; notification requires release of axes and root with a retained lease.
[Layout](../architecture/layout-model.md) owns the normative contract.

Two Scroll cases cover counts 1, 3 and 14, extreme array bounds, whole-batch
refusal,
no-op/saturation, 1,000 A/B/A cycles, final revision, pair compatibility, task
affinity and explicit notification. Contention is smoke-only, not proof of
deterministic mutex arrival.
Local review corrected intermediate lower-bound overflow and test task-master /
single-attempt cleanup hazards before execution. Initial full compilation then
failed because the new `matches` overload made old aggregate calls ambiguous;
only the new API became `matches_axes`, with new-test strict-warning repairs.
No old consumer or oracle changed. Compile-only receipt
`737a70e247c9ce46e8652c0708fd27fd8f288053145ef11644248270f4fd6b7a`
is at `build/tmp/dd08-c2k-v1/full-v1/receipt.json`.

Fresh BEFORE FreeBSD Debug compiled storage is `Multi_Guard` 248 bytes and
`Pair_Guard` 48 bytes, receipt
`7efc034d8d6a321e294c125ba949fd46559daa3dbb0794ea17f0cd0cea75de25`
at `build/tmp/dd08-c2k-v1/compiled-before.json`.
AFTER FreeBSD Debug storage remains `Multi_Guard` 248 bytes / `Pair_Guard` 48 bytes,
receipt `df7f9af1b08516ada3a1edfaac9f14455a38df99d09076726e04c70902409c03`
at `build/tmp/dd08-c2k-v1/compiled-after.json`; exact object pins are captured.
This unchanged static storage is not requested heap or a Linux size measurement.

FreeBSD 34-step full qualification passes Debug and Release: each canonical
run reports 127 suites / 1,508 cases / 857,305 assertions, with Density
44 cases / 654,946 assertions and Label 75 cases / 83,721 assertions.
SDK/Theme/ABI, C static/shared, Ada shared and Demo gates pass. All 1,189 inputs, 35 logs and four dependency pins
are rehashed; source/index/HEAD/driver/binary fences pass, Xvfb exits 0.
Ten steps exit 0 and 24 existing Expander cleanup steps exit 86 (not new axis
faults). Receipt `8f374f746100d904e657114637bffa32559129da111b2ef66aa6edca8cdf9455`
is at `build/tmp/dd08-c2k-v1/full-v2/receipt.json`.

Exact implementation `a856a0fff03b402c112a8c88c237a446a03379b5` also passes
Linux Debug/Release 34-step qualification: each 127 suites / 1,508 cases /
857,298 assertions, Density 44 / 654,946 and Label 75 / 83,721. All consumer
gates pass. Ten steps exit 0 and 24 existing cleanup steps exit 86. All 1,189
inputs, 35 logs, 421 dependency pins, two binaries and driver are rehashed;
all fences pass, Xvfb exits 0 and the owned supervisor has terminated.
Receipt `4ad60f10889c57dafb5b0dfff74154d7cf82aa422f07f16c89b0172565b9f265`
is at `build/tmp/dd08-c2k-linux-v1/full-v1/receipt.json` on Linux, archived as
`build/tmp/dd08-c2k-v1/linux-full-receipt.json` on FreeBSD with the same hash.
The 1,189-input source map matches FreeBSD at this commit (canonical hash
`45d78e51664948934c3a950dd36135c146669124341d2f19929391f77cd3d0f5`);
both worktrees were clean at that exact implementation commit. Compiled size
evidence remains FreeBSD Debug only, not Linux storage or requested heap.

C2k's axis prerequisite and reconciliation are qualified and synchronized at
`a58ec7d7`. C2l above owns the next prerequisite; axis qualification alone does
not qualify List admission or the whole DD.

List_View remains unqualified: Legacy row binding/materialization and its
vertical Context retain existing partial-state semantics. Prepared admission
needs bounded owner preflight, stable adapter/model evidence, explicit row
ownership/root reproof, then callback-free real-axis publication. An
immutable-adapter
opt-in and its binding/staging semantics remain unimplemented. Neither
scalar-only Editor behavior nor guarded callbacks substitute for this work.
Whole-page costs, full-Demo/root-budget and physical acceptance remain open.
Preserve boundary 1; endpoint-button and Nimf/Clair/Cim changes stay excluded.

### Previous qualified checkpoint: C2j

**2026-11-02 DD-08 C2j: actual Text Editor page / scalar layout owner —
FreeBSD and exact-commit Linux Debug/Release qualified.**
The current unit connects only the existing
Stack-page Frame → Column → exact Text_Editor route. Default-narrow callers
and unrelated nested/external owner families do not receive a blanket Editor
grant. [Layout](../architecture/layout-model.md) owns the scalar integration
contract; Editor document/viewport staging remains separate.

The public-constructor fixture uses the actual Demo Text Editor page and the
tracked `demo/text-editor-sample.txt`, resolved from the repository working
directory rather than substituted text. The Editor retains its independent
Document Hold before the admitting Context closes. Actual old-API execution
proved seven page Widgets and twelve in the shallow Window fixture, then
refused at the unique native-first admission assertion (exit87), after build
and Label75 passed. The preserved RED receipt is
`cd00f74c397dc64c937c50cfd8ec614c7124a9eadf8733df853b385e57c815ca`
at `build/tmp/dd08-c2j-v1/red-v1/receipt.json`.
This is not a document viewport, input/IME, event-loop or physical acceptance
claim. Initial intrinsic Editor height zero is valid; positive grow allocation
alone is not evidence of a staged nonzero line-height lifecycle.

The candidate owns one Widget hold and scalar state only. Its existing
Initial/Measurement/Publication composition uses captured intrinsic input;
fresh currentness rechecks that input even without a Widget revision.
Ordinary publication mirrors Legacy viewport-size/caret effects; intrinsic
publication preserves Geometry and viewport state. Two scalar witnesses
require the enclosing Box's published mode/cache and complete-root proof,
not standalone zero-value authority. One nullable Editor candidate slot is
included in Box's existing passive live-child count; no new observer API or
completion protocol is introduced. Uncertain cleanup remains single-attempt
and quarantined, with independent sibling cleanup.

The initial FreeBSD Debug focused15 run passes, with Density44/640,602 and
Label75/83,721. Three steps exit0 and twelve expected cleanup steps exit86;
1,189 inputs and 16 logs are independently rehashed, all provenance/cleanup
fences pass and Xvfb exits0. Receipt
`1d2bf99291ba25d0db022204190439dd91b44fc4bac9b9c0c56767ec5e6db215`
is at `build/tmp/dd08-c2j-v1/focused-v1/receipt.json`. This initial admission
fixture does not replace the expanded staged-scalar lifecycle gates.

The expanded core exercises Native and Reference public viewport staging to
one genuinely published line height, then independently checks finite-height
Measurement1 → Publication0 composition. Selected/hidden/inactive roles,
exact default-scope refusal, real unsupported Editor relocation, wrong
parent/root rejection and actual one-child Box ownership (+1 Box hold,
+2 Editor holds) are observed. Root proof remains held across each private
operation; standalone leaf publication checks public scalars rather than
claiming a parent Box cache's authority.

The first expanded native run failed its strict Presented expectation.
A passive diagnostic preserved the assertion and observed NOT_READY with
Editor width782 / height0. The public relocation test had omitted restoring
its constructor's child grow weight1. Restoring that exact policy after
reattachment repaired the fixture, not production or the staging oracle.
Original failure
`75ddae911c275b8010a72ef0a3b17fde8c3b91e1f29e6ec7a02565724a88cea3`
is at `build/tmp/dd08-c2j-v1/focused-v2/receipt.json`; diagnostic
`d824e1ec3a4161ee0dfd8b952ef61d5a1d2768bad3007add07f06baaa0b4c038`
is at `build/tmp/dd08-c2j-v1/focused-v3-diagnostic/receipt.json`.
Both Debug attempts passed build/Label75 before Density87, with all fences
and Xvfb exit0; neither reached Release.

FreeBSD expanded-core focused30 passes both profiles: each Density44/648,030
and Label75/83,721, with six exit0 and 24 expected cleanup exit86 steps.
All 1,189 inputs, 31 logs and binaries are rehashed; all provenance/cleanup
fences pass and Xvfb exits0. Receipt
`3b1b9056247007cc86f81a1ab8f0ae54c8b1bddbdf39d867c501987aedd5595a`
is at `build/tmp/dd08-c2j-v1/focused-v4/receipt.json`. This earlier core snapshot did not yet include
the later private-Theme
invalidation/raw-zero/caret regressions qualified below.

FreeBSD core full34 also passes Debug and Release. Each canonical run reports
127 suites / 1,506 cases / 850,294 assertions, with Density44/648,030 and
Label75/83,721. SDK-interface, Theme-boundary, ABI, C static/shared, Ada shared
and Demo build gates pass. Ten steps exit0 and 24 expected cleanup steps exit86;
all 1,189 inputs, 35 logs and binaries are rehashed, all fences pass and Xvfb
exits0. Receipt
`241bcb1ec16386ac79408a9e61bcedf7ec1fe0ebcaff6dece5d55e02816ca807`
is at `build/tmp/dd08-c2j-v1/full-v1/receipt.json`. This qualified the earlier core snapshot,
not the later observer-expanded
final test snapshot.

AFTER-only FreeBSD Debug compiled storage is Editor.Object44,824 bytes,
Editor.Prepared.Candidate360, Box.Child_Slot496 and Box.Prepared.Candidate408.
Receipt `ce01cfd4c9331aae8c24d362b2b169bae55fcea7feef8eb948efb9a89e1bd1c1`
is at `build/tmp/dd08-c2j-v1/compiled-after.json`, with exact object hashes and
unchanged source fences. No Linux compiled type-size measurement is claimed.
This is compiled type storage, not requested allocator
bytes or vector stride. There is no fresh compiled BEFORE, measured delta or
absent-candidate-equals-zero comparison. The core's actual-arity hold/state
observations are separate from these type measurements.

The first observer-expanded test compilation failed before Label/Density ran:
the new `Observe` package alias collided with the existing callback, and two
Offset operators needed `Interfaces` qualification. The test-only repair
renames the alias and qualifies those operators, without production or oracle
changes. Debug build exit1 is preserved in receipt
`a901387afc0148540ddce18d8fa4279a2744745bbdc3798bea8cae81460f141a`
at `build/tmp/dd08-c2j-v1/focused-v5/receipt.json`; all fences and Xvfb exit0
hold.

The corrected final observer-expanded snapshot passes FreeBSD focused30 in
Debug and Release. Each reports Density44/654,946 and Label75/83,721;
six steps exit0 and 24 expected cleanup steps exit86. All 1,189 inputs and
31 logs are rehashed, all fences pass and Xvfb exits0. Receipt
`3a67dcf126dee1fb0fab71ddf440e3056e1a08c24cc6f174078671806fd90e0f`
is at `build/tmp/dd08-c2j-v1/focused-v6/receipt.json`.
Actual tests now prove private Editor Theme-generation invalidation changes
the raw scalar to zero without a Widget revision, vetoes both the old candidate
and matching parent cache, and recovers without forced Widget invalidation.
This does not revoke document provenance or release paragraph resources.
Genuine valid-caret and first-row observations establish intrinsic/inactive/
same-allocation preservation, ordinary width-change caret invalidation with
separately published viewport/row state preserved, and zero occupied or
quarantined staging owners. No new observer API is introduced.

The final observer-expanded snapshot also passes FreeBSD full34 in Debug
and Release. Each canonical run reports 127 suites / 1,506 cases / 857,210
assertions, with Density44/654,946 and Label75/83,721. SDK-interface,
Theme-boundary, ABI, C static/shared, Ada shared and Demo gates pass.
Ten steps exit0 and 24 expected cleanup steps exit86; all 1,189 inputs,
35 logs and binaries are rehashed, all fences pass, Xvfb exits0 and no campaign
job remains active. Receipt
`5b5db8d550f27ca3ffb8991d0d94972f0823b6fed24ee89d2a144d7ce45d930a`
is at `build/tmp/dd08-c2j-v1/full-v2/receipt.json`. The exact object pins in
AFTER receipt `ce01cfd4` were reverified against this final build; measured
sizes remain 44,824 / 360 / 496 / 408 bytes respectively.

Exact implementation commit `714ac28d3bfa1f5d6dd49b7036f2972b07e5160c`
also passes Linux full34 in Debug and Release. Each canonical run reports
127 suites / 1,506 cases / 857,203 assertions, with Density44/654,946 and
Label75/83,721. All SDK/Theme/ABI/consumer/Demo gates pass. Ten steps exit0
and 24 expected cleanup steps exit86; all 1,189 inputs, 35 logs, 421 dependency
pins and binaries are independently rehashed, all fences pass and Xvfb exits0.
The owned supervisor has terminated. Receipt
`63e3d005d816074676a1668c8e9615987ab7b267129ee4bf141cb3200525b7ec`
is at `build/tmp/dd08-c2j-linux-v1/full-v1/receipt.json` on Linux and archived
as `build/tmp/dd08-c2j-v1/linux-full-receipt.json` on FreeBSD with the same hash.
All 1,189 source inputs match FreeBSD at this commit; canonical source-manifest
hash is `fd811645c132c7d00d9e972b30badadae652db6ac24f29deb0cfb33cf9e3c332`.
Only the three reviewed precommit documentation files differ from the FreeBSD
qualification snapshot. This final reconciliation changes two roadmaps only.

C2j is qualified on both hosts; its documentation reconciliation is committed
and synchronized at `869c1e33`. C2k above owns the subsequent actual List
assessment and current resume; no other family's census or admission is implied.

Actual requested-allocation and whole-page CPU/heap costs remain unmeasured under the existing broader quantitative gate; no new
requested-allocation campaign is required to close this bounded unit.
No requested-allocation cost, heap saving, whole-page budget, capacity increase or full-DD completion is claimed. Preserve all
original failures and diagnostics. The final registry/runtime reports
Density44 and canonical1,506; any additional registration requires explicit
requalification.

Frame rounding/track-side boundary remain preserved; endpoint-button work and
Nimf/Clair/Cim changes remain outside this unit. Continuous DD work resumes
with a fresh actual-owner assessment only after this reconciliation is
committed and synchronized; full-root capacity and whole-DD closure remain open.

### Previous qualified checkpoint: C2i

**2026-11-02 DD-08 C2i: actual Theme page and qualified Field scope —
FreeBSD and exact-commit Linux Debug/Release qualified.** Three production
files forward the existing complete-root Field ancestry scope through the
already-owned generic View/Box route. Default callers still have four
intermediate ancestors. Complete current original-root proof, hidden-inclusive
membership and authority remain prerequisites. No root-cap increase, new
candidate owner, global state, provider contract or sibling-source change is
introduced. [Layout](../architecture/layout-model.md) owns the contract.

The public-constructor Theme fixture reproduces the actual Demo page's strings,
semantic fonts, control states, grouped Radio lifetime, three tooltip texts,
empty Field/placeholder, Combo options and settled Expander. Runtime census
proves 66 page Widgets and 71 for the complete shallow Window fixture. It omits
only App_Context/click-handler wiring and does not claim Demo event/tooltip
interaction, physical appearance or full-Demo acceptance. The old API compiled
and passed Label75, then refused at the unique actual-Theme admission assertion
(exit87), receipt `9110881200a24ef9b3fd4954fcd0b931998f7846e8acdf9e04c592f028e84d3a`.

Independent review caught an unexecuted first draft that reused intrinsic
capability as an inactive Field-scope query, incorrectly rejecting existing
no-Field Menu/sidebar grammar. The reviewed implementation uses a bounded
scope-only scan along already-proved owned paths instead. It never traverses
separate Flow/Form/Stack/View ownership. A real inactive Menu owner regression
checks both requested scopes with exact scalar/hold/axis and Provider parity.
An older five-ancestor generic-View negative then failed under the intentional
new scope. The test-only correction preserves actual default-four refusal and
eight-owner/vertical-policy negatives, and sends that same five-ancestor fixture
through its existing positive Legacy/warm/failure lane. Original failure
`a09d58ba2e5de5499fab964030c54958d3f2d7b479bccebf7031c0c637ef71df`
and logs are retained; no production relaxation followed that old expectation.

The expanded actual Theme test covers Native and Reference providers,
selected/hidden roles, actual width history, Legacy parity, warm reuse,
real revision and equal-value no-op, late selection/axis/reparent ABA and
calibrated first/last creation/Compute rollback. Moving the sole real Field
through inactive direct, nested Row, Frame-Box and collapsed/expanded Expander
paths avoids a second Field masking narrow-scope refusal. It restores the exact
original ordinal and rechecks the actual census. Hidden roles prove qualified
cache plus narrow topology/capture refusal; ordinary roles additionally check
the matching narrow cache. These are functional and exact resource-ownership
observations, not heap/RSS, latency or complete-page retained-memory evidence.

FreeBSD focused30 passes Debug and Release, each Label75/83,721 and
Density43/640,520. Six steps exit0 and 24 expected cleanup steps exit86;
1,187 inputs, 31 logs and four dependency pins remain verified, Xvfb exit0.
Receipt `6328886c380a0b32793ccc84080831a4f48c46e40b1899fdc603cb201e03528c`
is at `build/tmp/dd08-c2i-v1/expanded-v1/receipt.json`.

FreeBSD full34 also passes Debug and Release. Each canonical `rake test`
reports 127 suites, 1,505 cases and 842,784 assertions, with Label75/83,721
and Density43/640,520. SDK-interface, Theme-boundary, ABI, C static/shared,
Ada shared and Demo build gates pass. Ten steps exit0 and 24 expected
cleanup steps exit86; 1,187 inputs, 35 logs and four dependency pins are
verified, with Xvfb exit0 and the campaign terminated. Receipt
`9a9cfaa5e0b29eacccfc6bcb27e90cd3962483308ff0cf16ba4574ed3966eadf`
is at `build/tmp/dd08-c2i-v1/full-v1/receipt.json`.

Exact implementation commit `1fee616aa88e88b3274dc2004da0e21fa4825078`
also passes Linux full34. Debug and Release each report canonical
127 suites/1,505 cases/842,777 assertions, Label75/83,721 and
Density43/640,520, with all SDK/Theme/ABI/consumer/Demo gates passing.
Ten steps exit0 and 24 expected cleanup steps exit86. All 1,187 inputs,
35 logs and 421 dependency pins are rehashed, with Xvfb exit0 and the exact
recorded supervisor terminated. Receipt
`06e6da6152cb191116f3843ca1fe87c653a59104693953ced00a8773f40ba8e7`
is at `build/tmp/dd08-c2i-linux-v1/full-v1/receipt.json` on Linux and archived
as `build/tmp/dd08-c2i-v1/linux-full-receipt.json` on FreeBSD. All 1,187
Linux inputs match FreeBSD at this commit. Only the three reviewed documentation
files differ from the FreeBSD qualification snapshot; this final reconciliation
changes two roadmap documents only.

C2i is qualified. Commit and synchronize this documentation reconciliation,
then continue with a fresh actual Text Editor page census and old-API RED/owner
assessment, not an assumed seven-node admission from the historical table.
Its existing Frame/Column/editor ownership is the smallest remaining built-in
family investigation. Whole-page quantitative work remains a later explicit
gate before any full-root capacity decision; existing N-Field CPU/heap schemas
must not be relabeled as Theme measurements.
DD continues after this unit; full466 admission/budget, quantitative whole-page
costs, remaining owner families and physical acceptance are not closed here.
Frame rounding/track-side boundary remain preserved; endpoint-button work is
out of scope. DD as a whole remains open.

### Previous qualified checkpoint: C2h

**2026-11-02 DD-08 C2h: direct Stack paired Row shell — FreeBSD and
exact-commit Linux qualified; continuous DD work resumed.** The maintainer resumed continuous
DD work on 2026-11-02. Four production files connect the existing Stack/Box
scalar bridge to the original Window-owned View and paired-axis transaction.
Both the shallow Column/Stack root and the existing Menu/sidebar shell accept
an exact direct Row(View, bound vertical Bar) page. Only the page Row may be
hidden; its two local children stay visible. Default-narrow callers still
refuse. Existing durable holds, candidate slots, root-excluded 256-node,
direct-child 256, Stack 12 and seven-View limits remain unchanged. The owning
contract is [Layout](../architecture/layout-model.md); no provider or sibling
repository change is needed.

The initial real 10-Widget Window fixture compiled and passed Label75 before
Density refused at its unique admission assertion (exit87), receipt
`652a09d3373031b9994e3367e7fcc5fdedeea6feb87f1aa672670f45784ecb6a`.
The original failure and logs remain preserved. The reviewed implementation
passes that fixture and its selected/hidden/selected, width-history, Legacy,
matching/default scope, malformed binding/shape, revision/no-op, actual ABA
and calibrated first/last creation/Compute rollback tests. A second lane
reuses the real Menu shell and checks both View pairs against Legacy and warm
revision witnesses. Hidden page axes remain unchanged; a visible sidebar may
legitimately be reallocated when hidden-page intrinsic demand changes.
These are bounded functional/resource tests, not full Theme, heap/RSS or
latency qualification. The existing twelve asymmetric Expander cleanup modes
remain regression coverage, not newly claimed Row-specific fault injection.

The final 34-step FreeBSD campaign passes in Debug and Release. Each
profile passes canonical `rake test` with
127 suites, 1,504 cases and 782,246 assertions. Label75/83,721
and Density42/579,982 pass, as do SDK-interface, Theme-boundary,
ABI, C static/shared, Ada shared and Demo build gates. Ten steps exit0 and
24 isolated cleanup steps exit86; 1,187 source/input hashes, 35 logs and
four dependency pins are verified, with Xvfb exit0. Receipt:
`9e27ff988220f3d1859e8ebf04cfdfee49aae25181a26e1fc22757946fc96995` at `build/tmp/dd08-c2h-v1/full-v1/receipt.json`.

Exact implementation commit `d0c489b5260333244e2af30ab0fcf2699db5ae15`
also passes the 34-step Linux campaign. Debug and Release each report
127 suites/1,504 cases/782,239 assertions, Label75/83,721 and
Density42/579,982, with all SDK/Theme/ABI/consumer/Demo gates passing.
Ten steps exit0 and 24 isolated cleanup steps exit86. All 1,187 inputs,
35 logs and 421 dependency pins are verified, with Xvfb exit0 and the
recorded supervisor terminated. Receipt
`f50521fce789e86584c0480eb4839fddaac71199fa01eb2e82b66584512634e7`
is at `build/tmp/dd08-c2h-linux-v1/full-v1/receipt.json` on Linux and archived
as `build/tmp/dd08-c2h-v1/linux-full-receipt.json` on FreeBSD. All 1,187
Linux inputs match FreeBSD at that commit; only the three reviewed documentation
files differ from the FreeBSD qualification snapshot. This reconciliation
changes documentation only.

C2h is qualified. Continue DD after the documentation checkpoint is committed
and synchronized, rather than pause. The next measured admission target is
the actual Theme page. Source inspection identifies an existing qualified Text_Field ancestry
scope not forwarded by generic Box callers; verify this with the actual tree
before extending that scope, and retain default-narrow behavior. No whole
Theme/full-Demo census, allocation/performance or physical acceptance gate is
closed by this Row-shell unit. Frame rounding and the separately qualified
track-side boundary remain preserved; endpoint-button boundary work stays out
of scope. DD as a whole remains open.

### Previous qualified checkpoint: C2g

**2026-11-02 DD-08 C2g: generic View-owned settled Expander composition —
FreeBSD focused30/full34 and exact-commit Linux34 qualified; development paused.** Three
production files connect the existing Box/View route to C2f's Expander owner.
The explicit direct-child grant reuses existing candidates and nullable content
ownership; no owner representation, slot field, root-cap increase or provider
change is introduced. Nested/Frame/Flow callers remain narrow. Exact settled
endpoints and the existing one-to-eight-child shallow content grammar are
checked even when collapsed or locally inactive. Intrinsic content keeps its
three constraint stages and publishes measurement before the title/owner,
without Geometry, header-event or axis mutation. Default-scope capture/cache
refuse before inactive skipping; scalar guarded readiness adds no authority
acquisition. The owning contract is [Layout](../architecture/layout-model.md).

The maintained normal test uses an actual 15-Widget direct View fixture, not
Theme's Row shell. It covers selected/hidden, constrained/scrollable, collapsed/
expanded/inactive, finite and unbounded input, Legacy Geometry parity, intrinsic Geometry/header/
axis preservation, exact hold restoration, matching and default-narrow caches, real
revision and detach/reattach rejection, malformed hidden content, animation
refusal and calibrated first/last creation/Compute failures. Six new intrinsic
isolated modes reuse the existing measured asymmetric cleanup fixture; the
original six ordinary modes remain. Retained and consumed title/content
failures preserve unvisited dependents, settle later independent siblings and
refuse all uncertain retries. These are bounded lifecycle/resource observations,
not requested-allocation, peak/RSS, latency or complete-page measurements.

The existing-API RED compiled and passed the separate Label probe, then refused
the new generic content topology with Density exit87, receipt
`7817c2c29894c9ac317159d24608a64dad0bd94dafa0d9286227c653c5442b71`.
The first run with the new implementation failed a new stale-test premise, receipt
`0472cc705a626b3efa8476f1db321c0f093bb87117337393c4eb4e618ba0934a`.
Passive diagnostic `208d0685fdd2ec23ab0d94e23cf74c63aaa27664a175a3be01ce4ace61ba35d1`
confirmed that the ordinary trial repeated the text already assigned by the
intrinsic trial. Current Label.set_text correctly leaves equal text unchanged.
The diagnostic was exactly removed before the test-only repair: distinct
mutations now assert an actual revision change, while a separate equal-value
trial proves unchanged revision, warm cache and Provider resources. The strict
stale and all ownership oracles remain; no production correction followed this
false premise. All failed runs and original logs remain preserved.

Final focused30 receipt
`ed1a149ce5f3fa9e2e387e1fcbc36324de49d9a4841723e8ad55c5614dfda873`
passes both profiles: Label75 cases/83,721 assertions and Density41 cases/
569,509 assertions each; six zero exits and 24 expected cleanup exits86.
All 1,187 source/input hashes and 31 logs were checked, with four dependency
artifacts unchanged and Xvfb exit0.

Final FreeBSD full34 receipt
`23377c1aca7807a68837d84b086a3d68a009eb1abfd0e6378caca83fba5e31b5`
passes canonical Debug/Release rake test at 127 suites, 1,503 cases and
770,312 assertions each, plus explicit SDK-interface, Theme-boundary, C ABI,
C/Ada consumer and Demo build gates. Ten steps exit0 and 24 isolated cleanup
steps exit86. All 1,187 source/input hashes and 35 logs were verified, with
four dependency artifacts unchanged and Xvfb exit0. The sum of step durations
is 534.383901216439 seconds, not end-to-end wall time.

Exact implementation commit `a424856ff495030cfec7d9f8b9251519300fb4f7`
also passes Linux34, receipt
`9ef0e82d51cc9055ddc342d748c0106fdd4c3cb5d5e4f98e625e6fb453e071aa`.
Debug/Release each report 127 suites, 1,503 cases and 770,305 assertions;
Label75/83,721 and Density41/569,509 also pass. All SDK/Theme/ABI/consumer/
Demo gates pass, with ten zero exits and 24 expected cleanup exits86.
All 1,187 source/input hashes, 35 logs and 421 dependency pins were verified;
Xvfb exits0 and the exact recorded supervisor process has terminated. The sum
of step durations is 623.6539360065944 seconds, not end-to-end wall time.
The archived Linux receipt also matches all 1,187 FreeBSD inputs at that
commit. Documentation-only reconciliation records these results without a
new source or validation claim.

This C2g unit is qualified and reconciled. Development is paused at the
maintainer-requested one-unit boundary; no following unit was started.
Theme Row(Stack page) admission, fresh Theme/full-tree census, full-Demo and
remaining performance/allocation/physical gates are not completed here.
The next candidate is Theme's actual Row(Viewport, bound vertical Scroll_Bar)
shell under the original Window/Stack and paired-axis owners, only after a new
maintainer instruction. Do not treat historical Theme66/full466 counts as fresh
observations or raise the original root budget merely to fit them.

### Previous qualified checkpoint: C2f

**2026-11-01 DD-08 C2f: settled Expander owner and existing navigation —
FreeBSD focused138/full186 and exact-commit Linux186 qualified;
AFTER allocation origins qualified; development paused.** Six production files extend Expander (parent and
Prepared spec/body),
its existing ordinary Box caller and View navigation classifier. Two normal/
isolated test files were qualified by focused134; the subsequent retained CLI
addition also changes test_main; all nine files now pass final native
qualification.
No provider, generic intrinsic Box admission, page classifier, owner registry,
root-cap increase or full-Demo acceptance is introduced. DD-08/full466 remains
OPEN; the recorded Theme root correction does not qualify Theme66.

**Coherent owner and caller contract.** Exact settled expanded/full/visible-
content and collapsed/zero/hidden-content endpoints are supported. Running or
inconsistent animation state refuses. Existing navigation still requires a
locally visible Expander and exact title/content/visible-Button grammar, even
when collapsed content is not measured. Six existing Box caller sites now
conditionally use their already-nullable content candidate; the ordinary
expanded three-stage route and content-before-title cleanup order remain.
No persistent allow-collapsed flag or Box Child_Slot representation change is
needed. An uncertain content cleanup retains its unvisited title owner; a title
failure follows completed content cleanup. Later independent Box siblings still
settle, and uncertain enclosing ownership refuses all retries/disposal.

Direct owner intrinsic mode forces measurement but not title-shape relaxation.
Collapsed measurement is title/header-only; expanded content is supplied as an
immutable separately owned scalar result. Intrinsic publication changes no
Geometry/header event-routing scalar and grants no visible draw authority.
Ordinary inactive participation creates no title/content resource work. Fresh
receiver/child metadata authority precedes private reads; durable holds precede
fallible capture. Mode/participation/current/cache and once-only publication/
settlement fences remain separate from full-root and caller epoch obligations.
The direct visible intrinsic scalar handoff is not generic intrinsic content
publication or new View/Window admission.

**Preserved compile and runtime failures.** First focused134 attempt failed
compilation because the isolated content Box call omitted its required
ancestor_visible argument, receipt
`1c35d6abc8b57254807a23b8988fb47d6c43d5c3e33dff0110e10997e0aabc1f`.
The sole test-only repair supplies True, matching the actual visible expanded
content caller. A separately reviewed unexecuted draft had used an unsupported
both-Scrollable navigation policy; the final fixture uses Constrained/Scrollable
and shared Box.Planning to derive actual initial and later owner envelopes.
No production policy was widened to accommodate calibration.

The second attempt built and passed the separate Reference suite, then failed
the native Density mode-cache assertion, receipt
`cc4d9dfd58dd4d49cc386ef38028c79ed4b115839cdf2a8bd803591321420817`.
Passive diagnostic
`328e99352562d63629d10feced30179b69403fa1b8b8b54798a051e514ae1da7`
preserved that failure: ordinary stages had correct matching-mode cache, while
the first intrinsic collapsed stage had equal published measurement but both
cache queries false. This was a production defect, not a relaxed test premise:
intrinsic title publication used the Label measurement publisher, but warm
validation incorrectly used its presentation cache. The minimal correction
selects the matching existing Label cache query by owner mode; ordinary/inactive
and authority checks are unchanged. The print-only diagnostic was restored to
exact original Density d43bed05 before correction. Original six-file patch6f2
and failed receipts remain preserved; corrected patch456658a8 is the basis for
subsequent qualification.

**Actual focused134 evidence, before retained-probe insertion.** Receipt
`f62698bd640b2ef71b25a15e41a65d922e0821ee4ba1ba2e3213fd2682058467`
passed both profiles: separate prepared-Label/Reference 75 cases/83,715 assertions
and Density 40 cases/382,559 assertions. All 134 steps passed with 34 zero exits
and 100 expected isolated cleanup exits86; all 134 logs, current 1,179 source
stamps and four dependency artifacts were verified, with Xvfb0. The unchanged
normal oracle covers direct finite/unbounded and intrinsic modes, settled/
running state, actual content replacement, hidden-title refusal, cache/Legacy
repair and existing navigation. Six isolated modes exercise collapsed-title,
expanded-title and expanded-content retained/consumed failure chains using
actual resource calibration, not guessed release ordinals.

**Storage and maintained AFTER-only probe.** Baseline compiled receipt
`9a3f105f11db6f9f2149b0108fbdfdbe213fcdadbb1b6bfb19d9100a7676964f`
and after receipt
`bde5aa6188e1f0e99a398f13eb1da0448b503d98a8663c520b688ce9e5f7aec2`
report Expander Object2360 unchanged, Candidate488 to496 and Box Child_Slot488
unchanged. These are type-storage observations, not requested allocator bytes,
zero-before-owner claims or retained savings. The existing owner predates C2f.

The added maintained retained CLI has two exact count-one scopes: ordinary
collapsed and expanded, each with six actual Widgets and a genuinely settled
public endpoint. No new Tester is introduced. Its 13-phase assertions observe
caller pointers, known-live Widget holds and eager/staged/transferred resources;
the Expander completed checkpoint is passive, with real Box completion only
when expanded. Exact zero/unbounded constraints permit one title stage and one
optional reused content stage, not a guessed three-layout total. The strict
external parser validates the same emitted protocol independently. Local parser
checks pass two valid traces and 1,531 malformed traces; these are not native
execution or allocation-byte evidence.

The first nine-file focused138 attempt failed during test compilation because
the added retained scope repeated an already-visible Box Candidate access use
clause, receipt
`91f767d958954c63db596eb391d13637ed8ba4f297e6b9c773d4b35bcded8d75`.
No runtime step executed. The exact test-only correction removes that redundant
line; all maintained phase assertions and the original normal oracle remain.
This later instrumentation compile failure does not revoke the earlier
qualified eight-file focused134 result or establish nine-file qualification.

The subsequent focused138 run passed the existing 67 Debug steps, then failed
at the first collapsed retained probe's prepared-resource assertion, receipt
`bbf0b1075a6bec4bb1a0da92534763dd13e81e14790c4d58404b4dc07efe69b6`.
A passive diagnostic preserved that assertion and reported actual layouts,
paragraphs and Provider references `4/1/2` against expected `4/1/1`, receipt
`37c4dd5f2c0e102194b570361424d6ee3ed9b4f0e3a0abb51509674885c27c4b`.
The diagnostic was removed by exact restoration before correction. Fresh
Guiyom Reference/Render_Resources source proves each live paragraph control
acquires one Provider reference, released at final control destruction; copied
paragraph tokens retain that control rather than acquiring another Provider
reference. The maintained probe and strict parser incorrectly assumed a
constant root-baseline reference count. Their test-only correction uses the
baseline plus the live-paragraph delta, preserving every other resource,
phase, pointer and hold equation. This false probe oracle is distinct from the
earlier genuine Expander intrinsic child-cache mode defect; no production
source or normal behavioral oracle changes for this correction.

The corrected final nine-file focused138 passes both profiles, receipt
`9e4abab4a03455fe59b4156953fdd89deac6fce7eca255921a73684ff2a773e7`:
38 zero exits and 100 expected cleanup exits86. Both profiles report the separate
Reference suite at 75 cases/83,715 assertions and Density at 40 cases/382,559
assertions. All 138 log hashes and 1,179 current source hashes were verified;
Xvfb exited zero. The four endpoint traces each pass all13 ordered phases.
Collapsed prepared resources are layouts/paragraphs/Provider references
`4/1/2`, becoming `3/1/2` at settled; expanded is `5/2/3`, becoming `3/2/3`.
Disposal removes the caller candidates but published Widget resources survive
until root finalization, when all observed resource counts are zero. These are
protocol observations, not requested-allocation bytes.

The final FreeBSD full186 campaign passes both Debug and Release, receipt
`0d29917083e7a35e42413867c5b7dc1a154e7f5ee0fc2d91c2cb0c74a9dca471`.
Each profile reports 127 suites, 1,502 cases and 581,829 assertions, all passed;
76 steps exit zero and 110 isolated cleanup steps exit the expected86. All186
log hashes, 1,179 unchanged source hashes and four dependency artifacts were
verified, with Xvfb exit zero. The sum of step elapsed times is
638.2809949103976 seconds, not an end-to-end wall-time measurement.

A fresh final compiled observation, receipt
`a3efc8ce4dfa201d3169f3632ea338b4799e09416864f743c3e6ca1d9f2aec67`,
reconfirms Object2360, Candidate496 and Box Child_Slot488 against current object
hashes after the full run. The earlier compiled-after receipt remains preserved;
these values still describe type storage, not allocator requests.

Exact-commit Linux186 also passes on
`d8c32a9dbca2b11f504cf27f07adc3f6c00231fb`, receipt
`68ab662b2a7eb0a8fb8d5a12de612436ba375e1c3d8b994ad1844e44c5a1dd55`.
Both Debug and Release report 127 suites, 1,502 cases and 581,822 assertions,
all passed; 76 steps exit zero and 110 cleanup steps exit the expected86.
All186 log hashes, 1,179 unchanged source hashes and 421 dependency hashes were
verified, with Xvfb exit zero. The FreeBSD assertion total above remains distinct.

The same-commit AFTER-only allocation campaign passes all four endpoint/profile
processes, heap result
`0083c68d9390c9ae45b17870bf08cce5bdbfa9784dc299cbaa69005aa1815ebf`,
archive `aa70d55f1bba073e4340484c4bf320ac822d45091677bea310574dfe0e6a94a9`.
The independently reviewed immediate-origin classifier result is
`07815ed333558976d83295b12f236e1fc0664bbe479d835c324dc94a5a94d3b6`.
It reparses all48 detailed raw snapshots (12 sampled phases × four processes),
checks exact native/collector/configuration/binary provenance and unchanged
source/421 dependencies before and after. I/O warmup is explicitly unsampled.

Both profiles report these requested live bytes at captured through completed:

| Ordinary endpoint | Expander Candidate | Label Candidates, aggregate | Content Box Candidate | Content Box buffer |
| --- | ---: | ---: | ---: | ---: |
| Collapsed | 496 | 752 | 0 | 0 |
| Expanded | 496 | 1,504 | 440 | 496 |

The outer Expander request appears at candidate-created and survives through
settled. Optional content Box/buffer requests appear at capture and also survive
through settled. Aggregate Label Candidate requests become zero at settled;
all four classified Candidate/buffer origins are zero at disposed and both
final checkpoints. Label title/content roles are not assigned separate charges
from ancestor frames. Layout, paragraph and string allocations are excluded
from these four classes and survive candidate disposal as published Widget
resources until root finalization. Every sampled phase separately retains its
unresolved external ledger: 373 leaves (including zero-byte leaves), totaling
111,490 bytes. Neither those exclusions
nor zero classified owners imply whole-process heap absence.

These are observed immediate allocator origins, not Candidate496 or slot-size
arithmetic. The existing owner has no measured old requested-allocation baseline;
no old-owner delta, savings, arbitrary-arity scaling, finite-width allocation,
page heap, peak/RSS or full-Demo acceptance follows.

The current C2f unit is qualified and reconciled; development is paused at the
user-requested unit boundary.
DD-08/full466 remains open; no next owner, Theme page or roadmap implementation
is included in this unit.

### Previous qualified checkpoint: C2e

**2026-11-01 DD-08 C2e: closed layout-equivalent Menus28 composition —
FreeBSD, exact-commit Linux and matched allocation comparison qualified.** Three
production files extend Box.Prepared (spec/body) and generic View.Prepared body.
Stack, Window, Menu owners, shared planning and providers are unchanged. The
actual public-constructor fixture reproduces all 28 attached Widgets, texts,
order and layout policies, including the preview snapshot and owned Labels.
App_Context, Context_Menu attachment, dialog/click callbacks and popup execution
are expressly omitted; this is not whole-Demo application integration.
Whole DD-08/full466 and all other unqualified pages remain OPEN.

**Closed route and authority.** Only the exact View-owned ten-child Column and
its ordinal-four preview Row receive default-false Menu permission. Root direct
item5 and preview direct MenuView1 make default-scope warm refusal observable,
even when those local owners are inactive. Capture rejects these kinds inside
the existing proved child lease before skipping inactive work, not through a
preliminary unqualified descendant sweep. True-scope capture/current/cache
revalidate the closed topology under the caller's complete original-root proof.
No recursive permission reset, new owner registry or root-cap increase occurs.

The page and preview Row are nonstaged Initial-only. The preview keeps original
measurement constraints and defers allocation, while other nested Rows retain
ordinary staging. Direct Menu slots own existing child candidates and lifetime
holds; settled independent siblings release despite uncertain earlier cleanup.
Full currentness precedes guarded-axis scalar readiness and once-only publication.
Existing Menu positive Column provenance and no-retry fences remain unchanged.
Two additional pointers per every Box Child_Slot are material all-arity cost.

**Existing-API admission RED.** On old production with only the new Density
scenario, Debug build exited0 and native Density exited87 at the exact intended
`Actual layout-equivalent Menus28 View admits one original Window transaction`
assertion. Receipt
`586adf4d81f79e0a2ef94f6ba7c279ca958a939c08ab26c2a8760ba0e9622837`
preserves source/logs and Xvfb0; actual census/Legacy axis seed preceded refusal.
The subsequent Reference lane was not reached. The test uses the old Window
entry, not merely a new Boolean capability query.

**Preserved production compile failure.** First green attempt failed contracts
before runtime because GNAT diagnosed an unreachable others arm in the closed
1..10 case; receipt
`a7035fdbae049b40827587e128eb003e3b393cb65d04c8420c873176f12c47f3`.
The reviewed one-arm removal changes none of the ten explicit alternatives,
authority or tests. Previous patch0dac is preserved; corrected patch5cfaf8a3
passed the separate six-step Debug/Release contracts/build/admission attempt
receipt
`2223dc3fc45dba256bd27605ebb9ab140b514833798329c825ea7949e00174d9`. No speculative
context changes were made, and actual compilation resolves the direct Box/Menu
body-versus-spec dependency concern without an external ownership workaround.

**Preserved behavioral failure and diagnostic.** Initial focused122 built Debug
and passed the separate prepared-Label/Reference suite (75 cases/83,709
assertions), then native Density exited87 on a false premise:
root resize900->1800 while the page is hidden was assumed to reduce Label
wrapping immediately. The new native-first Density scenario failed before its
Reference branch was reached (receipt
`9a7097576a72472b4fe48875a60ce809e50dce479fbcc01ba8b902052ad2a876`). Passive
print-only diagnostic
`bd01aee5345c620538f83f7f30ae04b695f58de18f7fbbaeb60cb39dca2a98ad` retained the unchanged assertion and showed
selected900 and hidden1800 both had Label minimum/preferred458x190,
Item preferred482x202, Column preferred482x604, View Geometry482x1146,
Column482x604, Item482x202 and Label458x190; preparedTrue/deferredFalse.
The diagnostic was restored exactly to Density037c581f.

Fresh parent View source hash
`de4fb8bcc430e29bf70f01d430ad62a79be6afa9d90565626b3ba411e3317223`
confirms child_axis_constraints55–74 uses min(current finite parent maximum,
last arranged viewport) for an already-arranged constrained axis. Legacy arrange
and ordinary Prepared publication update that history; hidden publication does
not. Thus the test's strict hidden height decrease was not a production cache
failure. Test-only correction14f614bb requires the entire narrow Measure_Result
to remain equal while hidden, then requires a genuinely wider selected View,
Label Geometry equal to its new preferred measure, and strict native height
decrease after actual recapture before Legacy. Fixed900/1800 widths and original
Menu no-allocation-reflow semantics remain; no adaptive retries or production
change was introduced. Corrected focused122-v2 subsequently passed all122 steps, receipt
`c8fcfc783a225400ee092a02a970f994a24f4544f92223755eb22f3abba7422d`:
34 zero exits and 88 explicitly expected cleanup exits86. Both profiles passed
Reference75 cases/83,709 assertions and Density39 cases/373,490 assertions.
All122 log hashes and1,179 current source stamps matched; Xvfb exited0.
The expanded behavior and all four new isolated modes passed in both profiles;
this does not substitute for the separate full/Linux/allocation gates.

**Qualification scope and outstanding gates.** The expanded single Density
scenario retains exact initial28 inventory, original-root/axes/visibility/hold
oracles, same-mode qualified/default warm checks, selected/hidden and inactive
owners, original-envelope Legacy parity, repaint-only distinct versus same-color
cache behavior without forced layout invalidation, real paragraph commands,
calibrated create/Compute faults and late selection/axis/reparent vetoes.
Four separate isolated modes target first/last preview rows with retained/consumed
destruction, actual one-row Initial resource calibration and dynamic complete
layout totals. Focused122-v2 establishes these executed behavior and cleanup gates; no normal
scenario is added by isolated modes.

**Full FreeBSD qualification.** Full170 passed, receipt
`22556ed35c13a95b9ac332f7b2df0c7051dfc943fed1493946008b1b2bc162a0`.
Both Debug and Release passed127 suites/1,501 cases/572,754 assertions; the
campaign recorded72 zero exits and98 explicitly expected cleanup exits86.
All170 log hashes and1,179 current source stamps matched the exact five-file
integrated source/test diff; HEAD was preserved and Xvfb exited0. Summed step
elapsed time was592.7828026108909 seconds, not a comparative performance result.
**Exact-commit Linux qualification.** Clean source commit
`85ce59de9a5348c00f93c4034c42d30a07233daf` passed all 170 Linux steps,
receipt `d47898b094db383c316c7635e7f99b12673e0b11b2809ed4c0e79b5a60858775`.
Both Debug and Release passed 127 suites/1,501 cases/572,747 assertions,
with 72 zero exits and 98 expected cleanup-contract exits 86. All 170 log hashes,
1,179 source stamps and 421 dependency stamps were verified; Xvfb exited zero.
These results qualify the same committed production/tests, not a reconstruction
or the newer local Expander draft.

**Matched actual requested-allocation comparison.** The existing Box retained
collector completed both profiles and 0/1/30/256-child shapes on that same clean
commit after Linux qualification. Result
`63a3ebdee9de529023c1bc2fc40c395c847e4c81df6c82b9a6e0be16b7d62e60`
and archive
`65b641eea6347b28ca8434a305687c39aa5004aa2193bff2997fc405ce11d255`
preserve the terminal collection. The sealed classifier
`db2081b433e8041d1d93b7ad981a558b4cec330516a07e53e8dfb5700c17e570`
produced result
`180da336ba7708e7edaac100a74d8cf027620e555ccfd8573022360090d8e329`.
It reparsed all 88 historical BEFORE snapshots and 88 live AFTER snapshots,
with exact archived parser bytes/AST, separate historical provenance and current
AFTER source/dependency/binary pre/post fences. Both profiles identify complete
immediate Box Candidate creation, specialized Child_Slot vector reserve, and
Label Candidate creation origins separately from text-resource allocations.

At the sampled captured-through-completed checkpoints, both profiles report:

| Children | BEFORE child buffer | AFTER child buffer | Buffer increase |
| ---: | ---: | ---: | ---: |
| 0 | 0 bytes | 0 bytes | 0 bytes |
| 1 | 480 bytes | 496 bytes | 16 bytes |
| 30 | 14,168 bytes | 14,648 bytes | 480 bytes |
| 256 | 120,840 bytes | 124,936 bytes | 4,096 bytes |

The immediate Box Candidate request remains 440 bytes from created through
settled on both sides; any allocated child buffer remains through settled.
Separate Label Candidate requests remain unchanged (752 bytes per captured
Label in these fixtures) through completed and are zero at settled. All three
classified origins are zero at disposed, root-finalized and scope-exited samples.
These observed requested-byte differences establish the all-arity cost of the
new owner pointers; they are neither savings nor a type-derived vector stride.
The 408-byte compiled Box Candidate and 472-to-488-byte compiled Child_Slot
remain distinct type-storage observations. No byte total is inferred from them.
Each snapshot separately preserves 263 unresolved external leaves/111,490 bytes;
these are not attributed to the owners or treated as zero. I/O warmup is unsampled.
This narrow owner/buffer comparison is not total page/provider heap or RSS.

Compiled Box.Object4256 and Candidate408 are unchanged; Child_Slot472->488
records the added two pointers. Before receipt
`1e37a23724a0ce881ccc346304ae8ef5aa4435e5938403866115ce8f1f99b016`
and after receipt
`a6359a0f13b1ecaa40c44317392a49856322a04386c04e29fa0a2cf279a513b2`
record those compiled sizes.
This is padded type storage, not allocator bytes. Before any C2e source apply,
the unchanged same-SHA C2d Box retained probe captured 0/1/30/256 children in both
profiles. Its 256 children plus Box form a 257-Widget subtree; this direct
Root_Endpoint probe does not claim Window256 admission. Actual baseline discovery identifies outerCandidate440 and
specialized child buffer0/480/14168/120840, with Label candidates separately;
discovery
`0fbf803290de9505e1da0e7d9fe0272f72ca9408d61eccc057860cb06266cc99`
preserves that historical c3de baseline. The completed matched comparison above
qualifies the observed all-arity requested-buffer increases. No retained-memory
saving or cheap-slot claim follows from type size or capacity arithmetic.

### Previous qualified checkpoint: C2d

**2026-11-01 DD-08 C2d: bounded ordinary Menu_View owner — FreeBSD,
exact-commit Linux and narrow requested-allocation gates qualified.** Eight source files add
the exact noncompact,
nonstandalone Reject_Overflow Menu_View owner and its actual-arity item/separator
rows, plus the closed owned-Column publication witness. Box.Planning remains
unchanged and authoritative; the existing compact predicate is preserved.
There is no generic Box/Window/Menus28 admission, popup/action execution,
recursive grammar or root-cap increase. Whole DD-08/full 466 remains OPEN.

Source review covers fresh receiver/Column/row/owned-Label authority, durable
View/Column holds before default-null vector allocation, stable slot references,
original-envelope measurement and ordinary all-rectangles-before-allocation,
forced intrinsic versus local-row inactivity, and independent sibling settlement.
Ordinary direct Menu allocation still includes its locally hidden owned Column;
intrinsic publishes no Geometry. Certain repeats are no-ops; uncertain cleanup
quarantines the failed row and enclosing Column/View without retries.

The positive owned-Column witness is not a root epoch or generic external-owner
registry. Closed Box.Prepared helpers reuse existing Column/count/row revision
storage, keep both Box mode flags false, and claim valid-last. Both Box publishers
and both Legacy entry hooks invalidate before competing writes. Fresh all-row
stamps include inactive items/separators and reject saturated revisions; Column
topology revision closes order/identity changes. Active item caches additionally
validate Label/resource/mode/resolved-color state. Unpublished currentness remains
independent of this published-cache witness and requires the caller's complete
root proof, unique publisher and constraint epoch.

For R rows and I item rows, the owned subtree is 2+R+I Widgets. R+I<=253 is only
a necessary local bound with one external parent; actual whole-root admission
still counts every shell, ancestor, sibling and owned Label within 256. Qualified
root+baseline or Window+Column fixtures therefore permit 126 items or 252
separators, not 256 rows. Public model/snapshot/View construction preserves each
direct row without separator normalization; actual fixture census remains a
runtime assertion. The exact static preview is seven owned Widgets (two item/
Label pairs, separator, Column, View), not all Menus28.

**Preserved first compile failure.** Production-only compile-v1 stopped before
any new test execution on a redundant Menu_View body Boundary_Lifetime context
clause, now inherited from the spec's private context. Warnings are fatal.
Receipt `e38c1f841feceb56e082203c6c9030b3efd20750358cea1ffc14f3ae2bfcc70c`
preserves unchanged source and Xvfb exit zero. The reviewed one-line removal
changes no API, authority, publication or cleanup behavior; compile-v2 is a
separate attempt. Corrected compile-v2 passed all four Debug/Release contracts
and unit-test-build steps, receipt
`c265e78c5a44d159cc4bf36921b9c73269869538157c49979f2b72cbe664e6ac`.
Both profiles produced nonempty Prepared object/ALI artifacts; source remained
unchanged and Xvfb exited zero. This is compilation, not new test execution.

**Preserved test compile failure.** The first focused 114 attempt stopped before
runtime cases on two Reference array aggregates using obsolete parenthesized
syntax under warning-as-error. Receipt
`cd40bfc7e7d2c77afea58625fc1c7b0ab663ad5cde1b9d319c8753648c7493a6`
is separate from the production redundant-context failure. The reviewed repair
changes only those two initializer delimiters to brackets; production, values,
assertions and ordering are unchanged. The distinct focused-v2 built Debug
successfully, then failed its Reference runtime case with invalid Box publication,
receipt `15f96b554122b84fcf9a135fe6219655372c645292531380b6b074b6fab475d7`.
The sequential-writer fixture omitted the existing ordinary Box set_allocation
phase: currentness alone is not publication readiness. The applied test-only
correction supplies the same captured rectangle before ordinary publication;
the intrinsic route remains allocation-free. Production is unchanged and a
separate focused-v3 retry then passed the Debug Reference lane (75 cases,
83,705 assertions) and reached a native no-reflow compound assertion failure,
receipt `7b266dbf98dbd1eb9ddde00afebd9079b58a8bd1e624b5da21bd7c2f3d400fce`.
The preceding complete Legacy comparison passed. Passive diagnostic receipt
`58a9d99a31a5619d7a059eefa37aeac2178177956fbffd5b6288a7904b83ed57`
showed unchanged Label measure 208x114, Menu allocation 90x1600,
Column 82x1592, Item 82x126 and Label Geometry 208x114. The actual shared
Menu_Item Planning label_rectangle uses the child's preferred width/height,
so the test's extra Label-width-below90 clipping premise was false. The temporary
diagnostic was restored exactly to Density `faa0affd`; a source-backed test-only
oracle correction now asserts exact original-preferred Label Geometry and
positive narrower Column/Item allocation, retaining actual overflow. Focused-v4
subsequently passed as recorded below. Original240 measurement, narrow90 enclosing
allocation and full Legacy parity remain required; production is unchanged.

**Focused qualification.** The distinct focused 114-v4 campaign passed all 114
steps: 34 normal zero exits and 80 explicitly expected cleanup-contract exits 86,
receipt `96abcca361f10288b29ad9a407b4f6df34e843d02d4b602df3450b16878bc69a`.
Both Debug and Release passed Reference 75 cases/83,705 assertions and Density 38
cases/327,325 assertions. Native Label heights were 475 > 114 > 19 for 80/240/unbounded
measurement, with corrected original-measure overflow/no-reflow and full Legacy
parity. All six first/middle/last retained/consumed Menu View cleanup modes passed.
Separately, all four retained shapes passed the strict 13-phase resource/hold/
vector parser.
This includes empty/separator/boundary, hidden-Column/inactive-row and legal
sequential Box/Legacy provenance evidence. Source/dependency/log fences held and
Xvfb exited zero. These runtime resource equations are not allocator-byte totals.
The live passive probe reports designated Candidate 696 and Row_Slot'Size rounded
up to whole Storage_Unit bytes as 210, whereas DWARF reports padded Row_Slot object storage 216.
The byte-rounded 210-byte value payload is not a vector stride and must not be multiplied into
requested bytes. Actual lengths/capacities were exactly 0/126/3/252 and remained
stable through settlement; all child-candidate and direct Widget-hold counts were zero at
certain settlement, while the Menu candidate and any allocated row buffer
remained until disposal. Buffer requested-byte attribution is recorded separately below.

**Full FreeBSD qualification.** The full 162-step campaign passed, receipt
`c174a4a29f099741c235c42ec27d411fd5fe30aecb9d1d57c9c9e004fee530ae`:
both Debug and Release ran 127 suites, 1,500 cases and 526,585 assertions with
all assertions passed and no failures. The campaign recorded 72 zero exits and
90 explicitly expected cleanup-contract exits 86. All 162 log hashes and 1,179
source-file stamps matched; dependencies were preserved and Xvfb exited zero.
Summed step elapsed time was 638.1962360863 seconds, not a comparative benchmark.

**Exact-commit Linux qualification.** The clean source commit
`c3de246bd1848d547d4f752b63d25b38ab39c0d7` passed the 162-step Linux campaign,
receipt `defc1542153415a152cd596c85c84d4a5b22a2d70cdad3d7e2295ff88c287e61`.
Both Debug and Release passed 127 suites/1,500 cases/526,578 assertions.
The campaign recorded 72 zero exits and 90 expected cleanup-contract exits 86;
all 162 log hashes, 1,179 source stamps and 421 dependency stamps were verified,
with process-cleanup fences held and Xvfb exit zero. This is the same committed production/test source, not a
reconstruction from an earlier checkpoint.

**Actual requested-allocation evidence.** Both profiles completed four shapes:
empty items (0 rows/4 Widgets), 126 items (126 rows/256 Widgets), static preview
(3 rows/2 items/9 Widgets), and 252 separators (252 rows/256 Widgets).
Six collector steps produced eight receipts and 96 sampled phase snapshots;
`io-warmup` was unsampled, not zero. Heap result
`73a378c46143bb2b6c95c8cff94cbf1bd1b3aeb9c660d0313949c191559ef0ee`
and archive
`6179a01b272c2e8864e39d1c90427875071476b125c44def4605c86daf146c14`
retain those actual snapshots. Independently reviewed classifier
`1785ff5716044cdccbc5a5e27aaa0813a86c437e013c9330f48397b36b083583`
reparsed all 96 and produced result
`090dcb124557d197d25df8f5ebdaa51e9b23b141af84fec28f04c19029638d0c`.
It verifies archived configuration/collector/driver/parser, native receipt,
binaries and current source plus 421 dependency stamps before and after.

At sampled captured-through-completed checkpoints, disjoint immediate allocation
origins identify the
Menu_View Candidate separately from its specialized Row_Vectors.reserve_capacity
buffer, Menu_Item candidates and Label candidates. The observed requested-byte
values below agree in Debug and Release; they are not inferred from type size,
row capacity or an inclusive ancestor stack.

| Shape | Menu_View Candidate | Row buffer | Menu_Item candidates | Label candidates |
| --- | ---: | ---: | ---: | ---: |
| Empty items | 728 | 0 | 0 | 0 |
| 126 items | 728 | 27,224 | 49,392 | 94,752 |
| Preview: 2 items, 1 separator | 728 | 656 | 784 | 1,504 |
| 252 separators | 728 | 54,440 | 0 | 0 |

The Menu_View Candidate appears at create and remains through settled; each
nonempty row buffer appears at capture and remains through settled. Item and
Label candidate origins appear at capture, remain through the passive completed
checkpoint and are zero at settled. Candidate and row-buffer origins are zero
at disposed and later sampled teardown checkpoints. Empty rows allocate no
buffer. Thus the narrow retained owner-plus-buffer totals are respectively
728, 27,952, 1,384 and 55,168 bytes, not complete subtree or provider costs.
The actual 728-byte Candidate request is distinct from compiled 696-byte type
storage. Layout/paragraph/string allocation origins are excluded separately;
263 unresolved external leaves totaling 111,490 requested bytes per sampled
checkpoint remain explicitly recorded, not assigned to these owners or treated
as zero. This evidence establishes neither prior-owner savings (no prior owner
existed), whole-page heap, RSS, allocator arenas nor an unsampled peak.

**Remaining scope.** A new owner API has no old-API behavioral RED. Menus28
composition, popup/action integration and whole DD-08/full 466 remain unqualified
by this owner-only unit; later composition requires its own admission and tests.

Clean-baseline compiled Debug types are Menu_View.Object 2848 and Box.Object 4256,
receipt `2d80264c32253161bcdf8a64bf8e294aeb3b0435cf535243dce35e60e9570adc`.
After Debug DWARF receipt
`5f79988403b9003e74e4899772414875d43374aaf3fea922c7ad7faea1b232d3`
reports Menu_View.Object 2952 (+104), Box.Object 4256 (unchanged), new Candidate
696 and Row_Slot 216 bytes. Existing predicate-only
Prepared had no owner Candidate baseline; absence is not a zero-byte allocation.
The separate native/profiler evidence above supplies actual requested
Candidate/row-buffer/item/Label origins and lifecycle for those bounded shapes.
Type size, capacity, requested bytes and whole-page/RSS costs are not interchangeable.

### Previous qualified checkpoint: C2c

**2026-11-01 DD-08 C2c: exact Menu item owner — FreeBSD, exact-commit Linux and narrow requested-allocation gates qualified.**
The four-file owner contribution adds a direct Prepared Menu_Item_View plus its
sole owned Label. Explicit intrinsic mode forces item participation and owned
Label measurement, including a locally hidden Label; ordinary inactive mode
skips that work. Original-envelope measurement and ordinary allocation remain
separate without staged reflow. No Menu_View/model, popup, Window/Box page,
staged Form, recursive grammar or larger capacity is introduced. Whole DD-08 /
full 466 remains OPEN.

The caller proves actual original-root membership and fresh child authority,
retains root/runtime lifetime and ensures unique ownership and one constraint
epoch. Item/direct Label holds and child candidate storage preserve partial
capture obligations. Resolved foreground is passed as a candidate color override,
not projected into the live Label during preparation. Current/cache checks
include actual resolved foreground and requested participation/mode. Intrinsic,
ordinary inactive and owner-revision/resolved-color-stale draw paths refuse
before chrome/projection. Full authority, Theme and child currentness remain
caller prerequisites; arbitrary stale child/Theme state has no empty-batch
guarantee from the owner draw guard. A valid
ordinary path must emit a real retained paragraph command. Command presence is
not paragraph-color introspection, pixel comparison or native delivery proof.

Certain settlement repeats are no-ops. After uncertain Label destruction, the
Label candidate/direct hold and Menu item hold remain quarantined; retry and
disposal inspect only safe metadata. There are no independent sibling cleanup
claims for this one-child owner. Publication-attempt terminal state prevents
reuse after either successful or partial publication.

**Qualification plan and current evidence.** The local Reference contribution
adds direct and ancestor-wrapped actual four/five-Widget fixtures, full metadata
proof, original-envelope Legacy parity, forced/inactive mode and draw refusals,
resolved-color stale versus same-color warm checks, coherent scale/Theme changes,
actual paragraph-command evidence, and calibrated create/Compute attempt faults.
First/middle/last are attempt ordinals and can coincide for this single Initial
Label stage; they are not distinct child positions. Two isolated modes use the
actual unpublished live-layout delta, rather than assuming one layout, and
separate retained from consumed destruction. Exact derived/foreign/extra-child
runtime exclusions are not claimed by these fixtures.

The complementary native fixture uses the maintained Runtime setup and actual
four-Widget tree. Its strict Label wrapping discriminator, original240 allocation90
no-reflow comparison, hidden owned Label Legacy parity and native paragraph draw
were required runtime gates, observed in the focused result below. Public
open-state repaint changes provide
resolved-color evidence without fabricated private hover/press state. The
Reference fixture's existing initialization enables paragraph resources before
any layout allocation; no live-resource policy change is introduced.

The first production-only compile attempt failed before any new test behavior
at two Ada type-view expressions. The reviewed correction adds explicit Widget
and exact Menu Object views; it removes no authority or exact-tag guard and
changes no test oracle. Original source and failed attempt are preserved.
Corrected production compile-v2 passed four exit-gated steps: contracts and
unit-test build in each of Debug and Release, receipt
`3f852c12e4842f882b1a06760e2b81cdeac4e5835ae138377f51c1d46277491d`.
Both profiles produced nonempty new Prepared object and ALI artifacts; source
was unchanged and Xvfb exited zero. This is compile-only evidence, not execution
of the new owner tests. The separate failed compile-v1 receipt is
`09d8336fac7c9f06202c37134dfeeb21d21e5d55f5c44f9085c8261ac7b1dfe4`.
The first focused campaign then failed during test compilation, before runtime:
`549af4f61d66affb9c675fb17618ed6047cdba3d7dea81e714e628985dd8ec8c`.
The new Reference fixture's borrowed Widget access was never reassigned and
triggered a fatal warning. A reviewed one-word constant declaration corrects
that test-only issue without changing assertions, ordering or production.
Source remained unchanged during the failed attempt and Xvfb exited zero.
The second focused attempt compiled and reached the Reference owner test but
failed the display-only scale invalidation assertion, receipt
`9c6e97eba574ce4fdce56ce58971983108d5254364866e18bcb9d6c9ace87126`.
The fixture used DEFAULT_SCALE, whose actual 2/1 display, 1/1 text and 2/1 font
values already equalled the requested target. The setter was a no-op, not a
subtree propagation defect: Widget scale reads resolve through the parent/root.
The correction initializes coherent unit scales, requires actual root/item
agreement, a different target and a current cache before mutation, and preserves
the original post-change invalidation assertion. This is a fixture transition
correction, not a weakened cache oracle. No later runtime phases were reached;
source remained unchanged and Xvfb exited zero.
The third focused attempt then reached the public enabled-state cache assertion
and failed, receipt
`37106c74cc33aef93ec424815e4b7b4754d4d8590d0e48b625c5df2301ded547`.
The fixture assigned identical transparent foregrounds to the open/Pressed and
Disabled states. The source consumes resolved foreground, not state identity;
set_enabled updates input/focus/repaint state without guaranteeing a layout
revision change. Thus equal-color reuse was legal. The correction uses a distinct
Disabled foreground, proves the enabled/current/distinct-input precondition and
observes the disabled transition, retaining the original invalidation assertion
and the separate deliberately same-color warm lane. This changes no production
cache policy. Later phases were not reached; source and Xvfb fences held.
Corrected focused-v4 passed all 94 exit-gated steps across Debug and Release
(26 normal exits zero, 68 expected exits 86), receipt
`da2cc3ca3cced3ac35ff14aaa9ed086cea75b01c2fb0e1b74dafcc6c0676ed62`.
Both profiles report Label 74 cases/66,834 assertions and Density 37 cases /
323,640 assertions. Actual native owned Label heights were 399, 95 and 19 at
width80, width240 and unbounded, respectively, in both profiles. Both isolated
retained/consumed modes passed; source/dependency fences held and Xvfb exited zero.
Both 13-phase native traces report the 392-byte candidate through settlement
and zero after disposal, self/Label hold and live Label-candidate flags 1/1/1
from capture through the completed observation and then zero, and final zero
resources.
Those are payload/lifetime observations, not requested allocation attribution.
Final FreeBSD qualified-v1 passed all 142 exit-gated steps (64 normal exits zero,
78 expected exits 86), receipt
`2f5c8207ea7cd319583a799de94134e718012b1674cba8325a7bafe25f2f716c`.
Debug and Release each report 127 suites, 1,498 cases and 506,029 assertions,
with zero failures. All 1,177 source files and dependency artifacts remained
unchanged and Xvfb exited zero. This closes the FreeBSD behavior/exit gates,
not by itself the exact-commit Linux or requested-allocation evidence
documented below.
Final integrated nine-file diff is
`263e64c0c0377cebe2f0db56615b1ce708769ca109446b07fccafa51415ff9c0`.
The final Reference body, isolated block and memory scope remain bounded test
contributions; all eight non-Label file chunks are unchanged from the initial
integrated source. Label has no removed prior lines. The three test corrections
are the constant declaration, explicit unit-scale transition and distinct
Disabled foreground; they do not change production policy or weaken oracles.

**Storage boundary.** The existing Menu item Object before this contribution is
2080 compiled bytes. There is no old Prepared Menu candidate to compare against.
After corrected Debug compilation, the Menu item Object is 2192 bytes (+112)
and the new Candidate is 392 bytes, receipt
`f6be0bc0be64734c4a16c3153905d4790474802a1b25efc37780350c6d7879ff`.
These are actual compiled payloads, not requested allocations. The absent old
Prepared type is not a zero-allocation baseline. The fresh before receipt is
`4466ebca9d402cbabc75039c45f8296d20c1d2e338e281260694bfcfb6d80d05`.
A separate native retained-phase probe and immediate-allocation-origin evidence
must distinguish candidate payload from requested bytes, eager attached Label
resources from newly prepared resources, and settled ownership from disposal.
A completed phase is an observation checkpoint, not an invented completion API.
The requested-allocation observation uses clean source commit
`6a7b9bebb1415868b9a17bbe784164ce70066a50`, after its exact-commit Linux142
qualification, with no intervening documentation/source commit changing that
source/native fence. The serial two-profile heap campaign passed, result
`9f87bc542fd1fba7a18c9283682cbdc1f89777ee22b770d2fa07dadc48691a18`
and archive
`652c7c2296862d5c3e6cde96a17ea9434799b21dff794b0e936bbf277b6b1585`.
Reviewed immediate-origin classifier
`cb3d7c68cc4480d4059fb11c210e4344f9107000eb4fef5c445c1578bd0f2125`
produced result
`bd40f9c37991179d96a5313af136e607d69c49c88e609a6967d0286b07bf394e`.
Both Debug and Release agree at all twelve sampled phases:

| Phase | Menu candidate requested bytes | Separate Label candidate requested bytes |
| --- | ---: | ---: |
| Root baseline / attached | 0 | 0 |
| Candidate created | 392 | 0 |
| Captured through completed observation | 392 | 752 |
| Settled | 392 | 0 |
| Disposed / root finalized / scope exited | 0 | 0 |

The attribution uses the immediate Menu Prepared.create and Label Prepared.create
allocation origins, not every allocation whose ancestor stack mentions Menu.
Paragraph/Layout resources and string allocation origins are excluded. The
I/O warmup phase was unsampled, not measured zero. At the sampled phases,
unresolved external evidence remains separate: 263 leaves / 111,490 requested
bytes per profile, constant across those phases. It is not attributed to these
candidates or silently discarded as a whole-heap absence proof. Zero entries
mean no positive complete leaf at the two identified direct origins.
These requested bytes are distinct from the measured 392-byte Candidate payload
and self/Label hold plus live Label-candidate flags. There is no prior Prepared
Menu candidate allocation to subtract or report as a saving.
No candidate/Label observation proves whole Menu/page retained memory, Provider
arenas, RSS or full Demo performance. Historical Form heap results are not
reused as evidence for this new owner.
Exact-commit Linux142 passed, receipt
`3df9197a73ea2cb1fe29a1284524978078e54f5c2fb356862bf97eef07bae98d`.
Debug and Release each report 127 suites, 1,498 cases and 506,022 assertions.
Source and all 421 dependency artifacts were preserved, Xvfb exited zero, and
the source commit remained clean.
Both Linux qualification and requested-allocation observations refer to exact
source `6a7b9bebb1415868b9a17bbe784164ce70066a50`; this reconciliation changes
only the two roadmap documents, not architecture, production or tests.

The prerequisite C2b source `4fb7e259b55569a5887fbac8acf1fb9891079b0b`
passed exact-commit Linux136, receipt
`365cd8ca7fd9e0d229f339fff909bb11c35cdf5ecc4c49a7109077e7d837abeb`.
Both profiles report 127 suites/1,496 cases/501,377 assertions, with source and
421 dependency artifacts preserved and Xvfb exit zero. Docs-only baseline
`c531501555362fc771ad65c4c95000da3c565d5d` reconciles that gate; it is not
qualification of the new Menu owner.

**2026-11-01 DD-08 C2b: View-owned flat Form composition — FreeBSD and exact-commit Linux qualified.**
The root generic View Column now reuses the existing View-owned Form candidate
and Box external scalar bridge. At most one flat exact Label/Combo/Field Form
is supported, including complete qualified Field ancestry proved on the actual
original root. No direct Stack Column Form route, nested/recursive Form grammar,
new Window registry, reverse Box-to-Form dependency or larger root limit is
introduced. Whole DD-08/full 466 remains OPEN.

This corrects the earlier assessment that only Window owned an external Form:
View.Prepared already had a separate Form owner in its special layouts mode.
The new generic classification explicitly wins for opted-in direct Stack View
pages, even when their shape matches that old special lane. Default special
callers remain narrow and retain their existing dispatch. Form scope capture /
published-cache equality prevents a default request from warm-reusing a
qualified-only Field presentation. The root metadata/member proof, retained
root/runtime, fresh ancestry walk, unique-owner and constraint-epoch premises
remain explicit; a Boolean is not a proof token.

Selected preparation retains original Measurement and performs actual final-role
Publication remeasurement after View/Box allocation. Hidden participating Form
stops after Measurement; locally hidden Form is a structural inactive slot, not
an active intrinsic owner. View publishes Form before Box, with scalar bridge
readiness established before axes and repeated without callbacks under axes.
Private once-only candidates and Window partial-publication quarantine supply
the unpublished guarantee that Form.current alone does not provide. Existing
Form-before-Box settlement preserves uncertain ownership without retry.

**Admission fixture and evidence boundary.** The existing Runtime Density fixture
reproduces the exact public-constructor Demo Layouts layout: 56 Widgets including
owned Labels, all eleven direct content children, exact texts, spacing, roles,
items, weights, initial Stack selection, Split policies/orientations and tooltips.
It does not link the body-local Demo constructor. Only App_Context storage and
click-handler wiring are omitted; this is layout-equivalent fixture evidence,
not Demo application interaction or full 466-node qualification. Its complete
Menu/sidebar shell is inventoried separately, plus a two-Widget placeholder;
both actual View axis pairs receive a positive independent Legacy seed.

On unchanged grammar, Debug build succeeded and the first native admission
assertion exited 87 at the exact intended Layouts56 diagnostic, receipt
`a93290c2f7108268362f0ab29f677835b24112c13aec88787f72441d653a6aa4`.
Source/dependency fences passed and Xvfb exited zero. The later Reference lane
and subsequent behavior were not reached by this RED. After production changes,
initial focused84 passed (24 normal exit zero, 60 expected exit 86), receipt
`812348959f94c50de127f5be0922e72826c6b6fd9a335a0a3be23be25c7a0d07`.
Both profiles report Label 73 cases/63,154 assertions and Density 36 cases/
193,878 assertions, with source/dependencies unchanged and Xvfb exit zero.
This first admission test passed in native and Reference modes; it is not
qualification of the broader hidden, final-width, cache or fault matrix.

The expanded one-scenario Density contribution preserves the exact constructor
and adds six native/Reference lanes: generic Layouts56, a separate nine-Widget
ordinal-two Form page, and the old standalone special Layouts route. Source
review covers whole-node scalar/visibility/hold and both-View-axis oracles,
matching versus wrong scope cache queries, actual Field caret/draw consumers,
selected final-role wrapping versus hidden preferred/history envelopes, local
Field/Form inactivity, text/preedit/placeholder/Theme invalidation, and a real
same-input Legacy Form interruption followed by unforced repair. Calibrated late
inner-selection/axis ABA and retained View detach/reattach veto publication;
first/last create/Compute attempts are actual Provider ordinals, not assumed
child positions. Public second/nested/complex Forms are refused even when the
complex cell or whole Form is inactive, with explicit destroy-under-hold cleanup.
Strict native wrap thresholds and complete Legacy parity were exercised by
the expanded focused campaign below.

Two additional existing isolated CLI modes use the maintained Label fixture's
supported Field factory, not a new Runtime shim. The actual eleven-Widget tree
has two parent Columns, a hidden View, content Column, Form, direct Label,
Field, Combo/owned Label, plus original root/baseline Label. Field has five real
ancestors below the root. A Form-only content Box has no unrelated leaf layout
resources. Actual unpublished staged-layout count drives retained/consumed first
Label destroy assertions: independent Field/Combo chains settle, while failed
Label/Form and enclosing View/Box/immediate-parent holds remain. The unrelated
outer parent returns to baseline. Successful View settlement repeats as a no-op;
uncertain entry and disposal refuse before another child/Provider operation.
Only known-live Widget metadata is read after uncertainty; no consumed Layout
is dereferenced and whole uncertain cleanup is not claimed balanced. These modes
add four profile invocations, yielding focused88/full136 without another normal
scenario (canonical target 1496).

The expanded focused-v2 campaign passed all 88 steps across Debug and Release
(24 normal exits zero, 64 expected exits 86), receipt
`8e77e4bae1db32c49e321894419122c3227d075e4e956fafd909979935832045`.
Each profile reports Label 73 cases/63,156 assertions and Density 36 cases/
322,673 assertions. All six normal lanes and both heterogeneous isolated modes
passed, source/dependency fences held, and Xvfb exited zero. The initial
admission-only84 receipt above remains separate evidence.
Final FreeBSD qualified-v1 passed all 136 exit-gated steps (62 normal exits
zero, 74 expected exits 86), receipt
`8190ec31c7f1c14c01d27cf526dc18790ebcfc98fe0bc2927bd2a5f412ae2a8e`.
Debug and Release each report 127 suites, 1,496 cases and 501,384 assertions,
with unchanged source/dependencies and Xvfb exit zero.
Exact integrated ten-file diff is
`0845782950166a3bbc4c4319df9fa5b678c36c47c6da3598268363c6c764031a`.
Eight production projections and the full Density transform reconstruct exactly;
Label has only the reviewed isolated block and two CLI checks, with no removed
lines. Existing ordinary/owner/memory regression bodies remain unchanged.
Compiled Debug evidence: Form Object/Candidate/ChildSlot 4280/480/144 and Box
Object/Candidate/ChildSlot 4256/408/472 bytes are unchanged; View Object remains
2336, while View Candidate increases from 1016 to 1024 bytes (+8). Initial-after
receipt `1d331e8ff06eee822f1978fa5ff7679ed49fdea633ca191370a20fe6ecef1dc4`
records actual compiled type storage, not requested allocations, total retained
page memory or RSS. Existing actual-arity Form buffers are not replaced.
This composition unit's storage gate is the measured changed scalar
representation plus actual owner/lifetime and retained-hold tests. It introduces
no new owner graph, buffer or capacity representation. Requested/retained
whole-page heap was not measured here; that and full Demo performance remain
at the later DD gate. No broad memory gate is closed by these type observations.
Exact-commit Linux136 qualification: All 136 exit-gated steps passed (62 normal
exits zero and 74 expected exits 86). Debug and Release each report 127 suites,
1,496 cases and 501,377 assertions. Source/421-dependency fences passed, Xvfb
exited zero, and the repository remained clean at the exact same SHA.
The exact source target is `4fb7e259b55569a5887fbac8acf1fb9891079b0b`.
Archived `build/tmp/dd08-view-form-composition-v1/linux-full-result.json`,
SHA-256 `365cd8ca7fd9e0d229f339fff909bb11c35cdf5ecc4c49a7109077e7d837abeb`. This two-roadmap reconciliation does not change
architecture or production source. Whole-page requested/retained heap and
complete Demo qualification remain separate DD gates.

The prerequisite C2a source `3dec54fbbf13c7e730f671bd773e78654af75a7b`
passed Linux132, receipt
`584edaf8bbd1cdf4e7fbdcd0464b4bed6a41065edda20d634ddab2329e5d3418`,
with both profiles at 127 suites/1,495 cases/371,878 assertions. Docs-only
baseline `bee4f55652af3f262bdcdf9498fafddbbd2c9800` reconciles that gate;
it does not substitute for this new composition qualification.

**2026-11-01 DD-08 C2a: explicit complete-root-qualified Field ancestry —
FreeBSD and exact-commit Linux qualified.**
The internal Field owner adds a closed explicit scope to capture and its
ancestry capability query. Default four-ancestor behavior and every production
Window/Box/Form call remain unchanged; only the new fully proved direct test
opts into the broader bounded scope. This is not Form page mapping, a general
recursive grammar, a larger tree bound or complete Demo admission. Whole
DD-08/full 466 remains OPEN.

Before opting in, the caller proves the entire actual original-root tree under
the existing 256-Widget budget and retains the root/runtime through settlement.
The flag is provenance, not proof. Qualified capture first establishes exact
Field authority, then freshly walks ancestry metadata before logical reads.
Ordinary folded visibility must match caller participation; intrinsic mode
still requires local visibility and effective hidden ancestry. Qualified
currentness repeats this walk. Default ordinary cold capture is not described
as a historical depth refusal: its narrow published consumer may refuse later.

Captured Candidate scope is copied into Presentation at the sole Prepared
snapshot allocator and follows the existing pointer swap. Warm cache,
draw and caret use that same scope through the existing ancestry helper.
Semantic edit/placeholder/theme paths invalidate or defer old snapshots; Legacy,
factory replacement and teardown cannot revive qualified validity. No ancestor
array/retain fanout, root-epoch framework, staged preparation change, new
cleanup retry, provider API or arbitrary-depth parameter is introduced.
Unpublished ancestor ABA remains an enclosing root/current-tree obligation,
not a new standalone Field guarantee.

One new Density Runtime scenario covers native and Reference real four-, five-,
six- and twelve-intermediate-ancestor paths, with actual Stack/View/Form and
placeholder Button/owned Label Widgets. Every auxiliary Widget and the real
View axis pair are inventoried. The same deeper graphs distinguish unchanged
default intrinsic refusal and default ordinary cold success/later consumer
refusal from qualified current/cache/draw/caret success. Visible caret snapshot
and rendering must be positive while warm Reference diagnostics remain equal;
a geometry flag alone is not protocol-delivery evidence. Hidden snapshots
have no geometry capacity/boxes/draw, preserving post-public-hide editor state.
Explicit Legacy cursor-state queries remain outside Prepared observer intervals.

Actual 258-Widget construction is rejected by the test's enclosing 256-node
budget before qualified query/capture; this is not a private Field refusal.
Qualified ordinary participation mismatch and intrinsic local/ancestor visibility
refusals preserve whole-node scalars/holds/axes. Text/preedit/placeholder/Theme
changes require invalidation and fresh scoped presentation. Public ancestor ABA
is checked against enclosing root revision; a retained entire island is actually
detached, the old candidate safely refuses its original-boundary current check,
and reattachment precedes fresh whole-tree proof and post-mutation settlement
snapshots. No forged foreign parent or private cycle is used. Calibrated
Reference Provider-attempt failures preserve resources and scalars. Existing
isolated uncertainty tests remain unchanged; no extra CLI or cleanup harness is
added. No new API old-grammar RED claim is made. A private-constant reference was
corrected during local review before host application, not a runtime failure.

First focused attempt compiled production, but test compilation failed before
any test step: Ada's case-insensitive local identifiers shadowed the snapshot
array types and Axes package. Receipt
`30a8991ad40c90a264984e1073739599b37abe75025a8345fa1282230746817e`
preserves that attempt with unchanged source and Xvfb exit zero. The correction
renames only the snapshot types and local axis snapshots; assertions, values and
execution order are unchanged. This is not behavioral RED evidence.

The prerequisite C1z owner is qualified at exact source commit
`3e286fb7d5099533b55c691e76b9c976ae5c0920`, with Linux132 receipt
`32e450731d4c3d9fdf55c35759cf707ea9fc8b0dfac4faa61525f47ac4234794`.
Docs-only baseline `a349da87b8c3801e46248c5ce661aae6a04c1a91` reconciles it.
Prior Form Label-only heap evidence does not describe Field ancestry cost.

Focused qualification: Corrected focused-v2 passed all 84 steps across Debug
and Release (24 exit zero and 60 expected exit 86), receipt
`e5a1fe1667380c3f2b9fcfc28b5442ba02d543cb53766980ca08ec21167e2da2`.
Each profile reports Label 73 cases/63,154 assertions and Density 35 cases/193,176
assertions; source/dependencies remained unchanged and Xvfb exited zero.
Full qualification: FreeBSD qualified-v1 passed all 132 exit-gated steps
(62 exit zero and 70 expected exit 86), receipt
`db5f4e99b695b614627a2bf9f770327c3608ac35338a279e61ff9715646169db`.
Debug and Release each report 127 suites, 1,495 cases and 371,885 assertions,
with unchanged source/dependencies and Xvfb exit zero.
Storage observations: Debug compiled Object 2576 and Candidate 7088 bytes are
unchanged, with receipt
`a38ed88d0ea75177b0672e63ad89f79fad4a208fc440fb628ea4943f6ea37dc1`.
During corrected testing, each profile produced 136 known-live observations at
depths 4/5/6/12. They reported visible (`has_geometry = True`) designated payload 824 bytes with
capacity/boxes either (0,0) or (1,1), and intrinsic (`has_geometry = False`)
payload 792 bytes with capacity/boxes (0,0). These are after-mode observations,
not a before/after intrinsic allocation comparison or proof that all memory is
unchanged. Compiled Object/Candidate types and known-live discriminated
Presentation payload/geometry observations are separate
from requested allocations, total page memory or RSS. No ancestor buffer is
being eliminated and no zero-cost claim is inferred from scalar source changes.
Exact integration: Five files have diff SHA-256
`005fa3645b488533664637fb65be96fb05dd814f917e2b57d7963eb0dd9c48d7`.
Initial diff `d0869c0ef2e7e2a813195a0da32eabf257a5ab7c2ffada73d2e259ef2cf7d69e`
is preserved; only the reviewed test identifier correction distinguishes it.
Four production patches reconstruct their reviewed projections exactly; Density
adds its sealed body, two contexts and one normal scenario without removals.
Existing Label/ordinary/memory/isolated bodies and production callers remain
unchanged. Mechanical review is not native qualification.
Exact-commit Linux132 qualification: All 132 steps passed (62 normal exits zero
and 70 expected exits 86). Debug and Release each report 127 suites, 1,495 cases
and 371,878 assertions. Source and 421-dependency fences passed, Xvfb exited
zero, and the repository remained clean at the same SHA.
Source commit `3dec54fbbf13c7e730f671bd773e78654af75a7b` is the exact
qualification target. Archived receipt
`build/tmp/dd08-field-root-qualified-ancestry-v1/linux-full-result.json`,
SHA-256 `584edaf8bbd1cdf4e7fbdcd0464b4bed6a41065edda20d634ddab2329e5d3418`. Architecture and production source are unchanged
by this two-roadmap reconciliation. Form/View composition remains a separate
design, not a production admission or full Demo qualification claim.

**2026-11-01 DD-08 C1z: shallow hidden intrinsic Form owner —
FreeBSD and exact-commit Linux qualified.**
The separate owner-only checkpoint adds explicit measurement-only mode for an
effectively hidden exact Form with flat Label/Combo/Text_Field cells. A hidden
Form or visible Form beneath a hidden ancestor participates; locally hidden
cells do not. Visible intrinsic capture refuses. Existing ordinary callers,
three-stage final-width behavior, 256 child/row bounds, actual-arity storage and
Field ancestry limits remain. No Window/Box Form page admission is added.
Whole DD-08/full 466 remains OPEN.

Four Form production files add scalar mode/local-visibility/settlement witnesses,
not new owner arrays. Receiver and child authority precede private reads,
including Combo-owned Label proof. Intrinsic preparation ends after original-envelope
Measurement; explicit allocation refuses before child/Provider mutation.
Publication changes measurement/resources but not Geometry or editor replay.
Currentness remains phase-specific and caller-proved; publisher scalar readiness
is not a substitute for complete original-root validation. Caller-retained root,
unique-child ownership and enclosing constraint epoch remain explicit premises.

Mode-specific warm caching clears before first child publication. Legacy measure
and arrange clear validity before their child callbacks while keeping entry-time
padding/cursor semantics. Ordinary arrangement really remeasures at final widths.
Certain repeated settlement is now a no-op; uncertain entry refuses before child
access, while the first attempt still settles independent siblings. Actual-arity
hold/buffer/count/child ordering and source-only reserve-failure evidence remain
unchanged. No automatic cleanup retry or immutable-resource promise is added.

The separate prior storage commit `23725d271a439263f9f6d80fe72f373ec15ea00f`
is qualified on both hosts with matched narrow allocation evidence, reconciled
in docs-only baseline `9890d4fab2d5ed2d8eac6e6e41dd6398e2b6542e`.
Its Label-only Candidate/buffer figures are historical storage evidence, not a
measurement of the new intrinsic mixed-control mode.

Tests preserve all previous ordinary/memory scenarios. One new Label Reference
scenario uses real Label/Combo-only ownership, empty and three-cell Forms,
locally hidden/hidden-ancestor cases, local inactivity, same-envelope Legacy
parity, mode separation, allocation refusal, visibility ABA/no-op, same-input
Legacy cache repair and calibrated Provider-attempt failures. Synthetic Reference
content heights are explicitly enabled; they are not native wrapping. Actual
sparse row256, Prepared refusal of publicly constructed row257/257-cell
Forms and first-Label/empty-Flow partial capture use complete current graph
authority. Those large direct-owner bounds
are not Window root admission. No new derived/foreign runtime discriminator is
claimed beyond source checks and caller authority premises.

The complementary Density Runtime scenario uses real native and Reference
Label/Field/Label/Combo islands (seven Widgets, or eight with a hidden Column
ancestor). It requires native finite/unbounded role-width wrapping witnesses,
original-envelope Legacy parity, unchanged Geometry and post-public-hide editor
state, and preserves ordinary final-width remeasurement. Existing Field cursor
queries can perform Legacy Provider work: they are outside Prepared intervals,
with cache repair afterward, not treated as passive intrinsic callbacks. No
new Combo selection or native IME-delivery counter claim is made.

Two existing isolated CLI modes, `form-intrinsic-retained` and
`form-intrinsic-consumed`, use a genuine six-Widget root/baseline/Form/direct
Label/Combo/owned-Label graph. Actual staged layout counts determine attempted
releases. First direct Label failure retains its chain and Form; the independent
Combo chain must settle. Certain repeat no-op and two uncertain-entry refusals
plus dispose refusal compare whole diagnostics and known-live metadata only,
never consumed Layouts. No new quarantine harness or allocator fault is added.
These new APIs have no old-grammar behavioral RED claim.

First focused attempt: Debug compilation passed, but the first new Label
scenario exited 87 with `reference height policy changed while active`.
Its synthetic Reference height policy was changed after fixture initialization
had already allocated a baseline layout. No later phases ran. Source fences
and owned Xvfb cleanup passed. Preserved receipt `focused-v1/full-result.json`
SHA-256 `d75b6ea8f8dd2bb16fe3b3a3da254f9a14532bf3d2b4dc711901007a5b4cc042`.
The reviewed test-only correction adds a default-False option to the existing
fixture initializer. It sets the requested synthetic policy immediately after
diagnostic reset, before provider acquisition or any baseline resource. Only
C1z opts in; old calls keep their default, and the strict changed-height oracle
is unchanged. Moving the setter before initialization would not work because
initialization resets that policy. The corrected focused retry passed as
recorded below; the original failure remains preserved and does not establish
a production defect.
Focused qualification: The corrected second attempt passed all 84 steps across
Debug and Release (42 each): 24 normal exits zero and 60 expected exits 86.
Each profile reported Label 73 cases / 63,154 assertions and Density 34 cases /
179,933 assertions. All new intrinsic Form release modes passed; source and
dependency fences passed and owned Xvfb exited zero. Receipt
`focused-v2/full-result.json` SHA-256
`672d4176fc233f43319e99e7ed810535e5eb263e08061314657b90a063533a65`.
The only correction was the test fixture policy setup; production was unchanged.
Full qualification: FreeBSD passed all 132 steps across Debug and Release:
62 normal exits zero and 70 expected exits 86. Each profile reported 127 suites /
1,494 cases / 358,642 assertions, with no failures. Source/dependency fences
passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-form-intrinsic-owner-v1/qualified-v1/full-result.json` SHA-256
`0fa52c5dcf63b33df6d4c85794ecf62211c1b40aa7c4904a7b4d14ceb64e03d3`.
The six-file diff remained unchanged during qualification; the initial failed
fixture-policy attempt remains preserved separately.
Compiled storage: Before Object / Candidate / Child_Slot are 4,280 / 480 / 144
bytes. After successful Debug compilation they remain 4,280 / 480 / 144 bytes;
`compiled-after.json` SHA-256
`3cff185b194d42e0604fde2099936af1230ffcb689a9db53aa8962b334afe895`.
Type observations are not requested-heap or whole-page
costs, and the prior Label-only heap comparison is not reapplied to mixed Form.
Exact integration: Six source/test files have diff SHA-256
`8a8ee584dc865560d5fb951ae8de1b0c1038803cecb10213db59c043e3d5eafe`.
Four production patches reconstruct their sealed projections exactly. Bounded
Label hunks reconstruct the reviewed initializer option, direct/isolated bodies
and registrations; Density adds its exact new body and one scenario. Existing
ordinary/memory bodies remain unchanged. Independent mechanical review does not
substitute for full native qualification.
Exact-commit Linux qualification: All 132 steps passed on clean
`3e286fb7d5099533b55c691e76b9c976ae5c0920`: 62 normal exits zero and
70 expected exits 86. Each profile reported 127 suites / 1,494 cases /
358,635 assertions. Source/421-dependency fences passed and owned Xvfb exited
zero. Archived `build/tmp/dd08-form-intrinsic-owner-v1/linux-full-result.json`
SHA-256 `32e450731d4c3d9fdf55c35759cf707ea9fc8b0dfac4faa61525f47ac4234794`.
This qualifies the exact owner source commit, separately from the preceding
C1y storage heap evidence. Architecture and production source are unchanged by
this two-roadmap reconciliation. The next complete-root-qualified Field ancestry
scope is a separate local draft; no Form page mapping, deeper production Field
admission or complete Demo qualification is granted here.

**2026-11-01 DD-08 C1y: actual-arity ordinary Form candidate storage —
FreeBSD/Linux qualified; matched narrow allocation evidence complete.**
Two production Prepared files replace fixed child/row arrays with
actual-arity buffers, preserving the exact Child_Slot record and every
ordinary owner API, cell grammar, stage, cache and cleanup operation. A
passive test observer is updated for the new representation; the behavioral
test and retained-probe scenario bodies are unchanged from the qualified
instrumentation baseline. No intrinsic Form mode, nested admission,
Field-depth change, discriminated owner union or new capacity is introduced.
Whole DD-08/full 466 remains OPEN.

The Form hold precedes both fallible reserves/default initialization. Child
and row traversal counts publish only after both buffers exist; child
ownership starts afterward. Mutable/constant references avoid populated
owner copies, and no resize occurs after child capture begins. Sparse
one-cell row256 allocates for its actual row extent, not merely one occupied
row. Publication performs no buffer allocation/deallocation. Settlement
retains backing storage until certain disposal, and existing
independent-child failure behavior is unchanged. Buffer allocation failures
remain source-audited rather than runtime-injected.

The baseline commit retains the fixed 39,328-byte Candidate and is distinct
from this optimization commit. Its ordinary Reference/native behavior
includes empty/mixed four-cell/non-row insertion/sparse and real 257-cell
refusal cases, legal partial capture, actual heterogeneous attempt
calibration and full-node Legacy measure(original envelope) plus final-width
arrange parity. Native width variation is parity evidence, not a new strict
wrapping discriminator; only verified public Field text preservation is
newly observed. Existing ordinary interaction and quarantine tests remain
separate unchanged regressions.

Native retained probes cover dense 0/1/4/256 and sparse one-cell row256 in
each profile. They distinguish logical child/row counts, vector
lengths/capacities, designated payload, direct/concrete ownership and
Provider resource transfer. The corrected eager-layout equations preserve
the baseline's initial failed attempt and targeted recovery evidence.
Comparison requires matched lifecycle phases and actual allocation origins;
shrinking the Candidate type alone does not establish total heap or RSS
savings, especially at maximum or sparse arity.

Qualified before baseline: Instrumentation-only commit
`c58df89e1111e47cc516674968e04f58dcb0a676` passed FreeBSD baseline16
with both profiles 127 suites / 1,492 cases / 338,736 assertions, and clean
same-SHA Linux16 with 338,729 assertions each. Linux receipt
`build/tmp/dd08-form-actual-arity-v1/linux-baseline-full-result.json` SHA-256
`a4b2c40d87e585c1d7c704fc4271d27d4b2bfd7b2c71018fb385281fc2ddbf68`.
Source/dependency and Xvfb cleanup gates passed. The earlier baseline oracle
failure and corrected targeted run remain recorded in the baseline checkpoint.
Before requested-allocation evidence: Both profiles completed all five matched
before shapes at clean c58df,
after native16 qualification, with source/421-dependency/binary fences. Result
`before-heap-result.json` SHA-256
`909641896a6a62822142f23d433cf87a97794f9db34ca40f63856364a0697656`;
archive `before-heap-archive.json` SHA-256
`42ab0748e0f60e7d5f6a4460c18a8964e5ac7d3e33d8048827df33381f7159cb`,
both in `build/tmp/dd08-form-actual-arity-v1/`. Narrow reviewed
immediate-origin
classification reports a 39,328-byte Form Candidate allocation and 752 bytes
per Label candidate in all ten cases over twelve sampled lifecycle phases.
External/unresolved allocations are excluded; I/O warmup is unsampled. These
are classified candidate requests, not whole heap, resources or RSS. The
Candidate origin is live from creation through settlement; Label-candidate
origins are live from capture through completion and zero at settlement. Both
identified categories are zero after disposal. Zero is scoped to these
complete
identified origins, not unresolved external stacks or whole heap. Result
SHA-256
`c5e9e9b585cec357f390787a50546c7e9877ed70c688995b98807cdaad431a88`
is archived in `reviewed-before-origins-v1`. Matched after-conversion
evidence and its narrow comparison are recorded below.
Focused after qualification: The first after-conversion focused campaign
passed all 80 steps across Debug
and Release (40 each), including all ten dense/sparse Form probes using the
after-representation parser. Each profile reported Label 72 cases / 57,526
assertions and Density 33 cases / 165,655 assertions. Source/dependency fences
passed and owned Xvfb exited zero. Receipt `focused-v1/full-result.json`
SHA-256
`a38801daeb4f671fd222ac23b680590c05cb47432d8574fd55521c3359728377`.
No source/test correction followed production application. The earlier failed
instrumentation baseline remains a separate preserved attempt.
Final after qualification: FreeBSD after-conversion qualification passed all
128 steps across Debug and
Release: 62 normal exits zero and 66 expected exits 86. Each profile reported
127 suites / 1,492 cases / 338,736 assertions, with no failures. Source and
dependency fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-form-actual-arity-v1/qualified-v1/full-result.json` SHA-256
`b38d30683041de6268bd4e9967c0b20f256fc16dc7b063eb63b1c168fd5b85ee`.
The exact three-file diff943ddd remained unchanged during qualification;
canonical counts match the fixed-representation baseline.
Compiled before/after type storage: Before conversion, compiled Debug Form
Object / Candidate / Child_Slot were
4,280 / 39,328 / 144 bytes. After conversion they are 4,280 / 480 / 144 bytes:
Object and Child_Slot are unchanged; the fixed arrays no longer reside inline
in Candidate. Receipt `compiled-after.json` SHA-256
`93e93c34509e6a4f3ba037f58791d046397ecfded64cbaa67c879bc9055c8d05`.
The maintained three-target extractor is unchanged. Matched backing-buffer requests are recorded below; type shrinkage alone
does not establish total heap savings.
Exact source/test integration: The exact three-file diff SHA-256
`943ddd13690a091fa4c7e138a23edee3cb0cb544d6140f9f81d710ee0557dfaf`
was independently applied to all original files and reconstructed both
reviewed
production projections plus the after-representation passive Tester exactly.
The ordinary behavior and retained-probe bodies are unchanged. Mechanical
clearance does not substitute for native or allocation qualification.
Exact-commit Linux after qualification: All 128 steps passed on clean
`23725d271a439263f9f6d80fe72f373ec15ea00f`. Both profiles reported
127 suites / 1,492 cases / 338,729 assertions; source/421-dependency fences
passed and owned Xvfb exited zero. Archived
`build/tmp/dd08-form-actual-arity-v1/linux-full-result.json` SHA-256
`3d9e903de39feea3c821838bb5594588c4538511173ced2c8bfd82ca592c0cfe`.
Matched AFTER requested-allocation evidence: Both profiles completed all five
shapes after exact-commit native qualification, with clean source, dependency,
binary and receipt fences. In `build/tmp/dd08-form-actual-arity-v1/`, AFTER
result SHA-256 is
`9965d7e1e703f9ed8cf1756900330ebd55caf547f98a6223818ec6c54a9035c4`
and archive SHA-256 is
`44b610f8dcaa29b983ee36c2598fb8a955306aa043327f77fd4c3be264fe76bc`.
Independent immediate-origin classification and matched comparison are archived
under `reviewed-after-origins-v1`, with result SHA-256
`2797d3b11471e5c2d8484e89a03957626ef6f3df1f6d368e91c21ba21bb250dd`
and comparison SHA-256
`9fb11a2d5afa83f923303ca55a04f4988aabce8e949d68c6965d0329bdd5a2f6`.

The table reports requested live bytes at matched captured/settled phases for
Form Candidate plus its direct child/row backing buffers only. Debug and Release
agree. The baseline Candidate includes its inline fixed arrays and requests
39,328 bytes for every shape. The after Candidate requests 512 bytes, distinct
from its compiled 480-byte type payload. Buffer bytes are observed allocation
requests, not a formula inferred from pointer width or type size.

| Label-only shape | After Candidate | Child buffer | Row buffer | After core total | Decrease from 39,328 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Dense 0 children / 0 rows | 512 | 0 | 0 | 512 | 38,816 |
| Dense 1 child / 1 row | 512 | 152 | 12 | 676 | 38,652 |
| Dense 4 children / 2 rows | 512 | 584 | 20 | 1,116 | 38,212 |
| Dense 256 children / 128 rows | 512 | 36,872 | 1,028 | 38,412 | 916 |
| Sparse 1 child / row extent 256 | 512 | 152 | 2,052 | 2,716 | 36,612 |

The identified Candidate and backing-buffer requests stay live through certain
settlement and become zero after disposal. Concrete Label-candidate requests
remain 752 bytes times actual child count in both representations, end at
settlement, and are excluded from the core-total decrease. Twelve lifecycle
phases were sampled; I/O warmup was not. Unresolved external allocations and
Provider resources remain excluded, so zero identified origins does not mean
zero whole heap. These fixtures use simple Labels: the four-cell mixed
Label/Field/Combo behavioral scenario is separate, not a measured mixed-Demo
heap claim. Maximum-arity and sparse-row costs are explicitly shown rather than
extrapolated from the small case. No whole-page, arena, RSS or performance saving
is established. Architecture/source and ordinary contracts are unchanged by
this two-roadmap evidence reconciliation; whole DD-08/full 466 remains OPEN.
The next shallow hidden flat Form owner is a separate local design/draft, not
implemented or admitted by this storage checkpoint.

**2026-11-01 DD-08 C1y prerequisite: ordinary Form storage baseline —
FreeBSD/Linux baseline and narrow BEFORE allocation evidence qualified.**
This instrumentation-only checkpoint precedes any Form storage optimization.
Five test files add an ordinary behavioral scenario and extend the existing
retained-candidate probe, with passive Form Tester observations. Form
production, its fixed 256 child slots and 256 row records (two role indices
each), public/internal owner APIs, ordinary stages, cache and settlement
policy remain unchanged. Architecture is not changed by this baseline. No
intrinsic Form mode, page admission, Field-depth extension or whole
DD-08/full 466 closure is claimed.

Actual compiled Debug storage is Form Object 4,280 bytes, Candidate 39,328
bytes and Child_Slot 144 bytes. The exact existing three-target extractor
receipt is recorded below. An earlier optional Row_Slots sized-DIE
extraction failed closed; no aggregate size was inferred. The fixed
Candidate reservation is material even for an empty or four-cell Form, but
compiled type bytes are not requested heap, total page memory or RSS. This
checkpoint establishes a before representation, not an optimization result
or savings claim.

The new ordinary Density scenario uses existing Reference/native Runtime
fixtures. It covers an empty Form; the seven-Widget island (Window root,
Form, two Labels, Field, Combo and its owned Label) inserted in non-row
order; sparse row256 and actual row257 refusal; actual 257 cells over 129
rows; and public occupied-role refusal. A real first Label followed by an
unsupported empty Flow reaches partial capture with positive
Form/first-child/second-child hold witnesses before certain cleanup. The
large direct-owner graph exceeds Window256 and is not Window admission.

Original natural/Measurement results and actual final-width Publication
behavior are compared with Legacy measure(original constraints) plus
arrange(final allocation), across the full actual-node Measure/Geometry
snapshots. Native varied-width parity is not a new strict wrapping
discriminator. Field public text preservation is observed; existing ordinary
selection/caret/interaction coverage remains separate. Reference
create/Compute failures use calibrated actual attempt counts, not guessed
heterogeneous child positions. Unpublished work, certain cleanup, Provider
resource balance and full original-root authority remain explicit. No new
release-quarantine policy or allocator-failure injection is introduced;
proposed buffer-allocation failure ordering is source evidence for the later
storage unit only.

The existing retained CLI accepts optional Form scopes: dense arities 0, 1,
4 and 256, plus one cell at sparse row256. Logical child/row counts,
initialized storage lengths/capacities, designated Candidate payload, held
Widget/Label owners and Provider resources are observed through each
lifetime phase. Before production, both fixed storage extents remain 256;
later vector expectations are not applied to this baseline. Sparse row count
is not inferred from child count. The original two-argument Box path and
three-argument Flow path are preserved.

Native phase checks and serial requested-allocation profiling are separate
gates. A parser validates complete ordered phases, live ownership,
publication transfer, settled/disposed storage and final resource teardown;
it does not infer malloc requests from type sizes. Matched Linux
before/after measurements will attribute Candidate, child-buffer, row-buffer
and concrete child-owner requests by immediate allocation origin, not
ancestor stack summation. No production conversion may be treated as
qualified before this before-state evidence is established.

Compiled baseline: Parent-observed Debug type sizes are 4,280 / 39,328 / 144
bytes for Form
Object / Candidate / Child_Slot. Receipt
`build/tmp/dd08-form-owner-assessment-v1/compiled-baseline.json` SHA-256
`86f4dfbda13621c5170598075a0ce5bfeaecb3927b0fccf5231af0ae519559bf`.
The optional aggregate DIE failure is preserved separately; no size is
guessed.
FreeBSD ordinary/instrumentation baseline: The first 16-step baseline attempt
passed Debug contracts, build, canonical
127 suites / 1,492 cases / 338,736 assertions and the empty Form probe, then
the one-cell probe exited 87 at
an incorrect zero-additional-layout-on-attachment assumption. The root
baseline had one
live layout / zero paragraph resources / one Provider reference; after
attaching
one Label it had two / zero / one. Later shapes and Release were not reached.
Source stayed unchanged and owned Xvfb exited zero. Receipt
`build/tmp/dd08-form-actual-arity-v1/baseline-v1/full-result.json` SHA-256
`83d04591c9d98a274ca3ea00c2db34dc587655767330100439d78a7dee234712`.
A reviewed probe/parser correction distinguishes one eager, unmeasured Label
layout per attached cell from its absent paragraph resources. Publication
swaps the selected measured layout/paragraph into each Widget;
settlement retires displaced eager and nonselected layouts, leaving one
measured
layout/paragraph per cell. Targeted corrected qualification passed six steps,
covering a build and all
five dense/sparse shapes, with unchanged source and Xvfb exit zero. Receipt
`probe-diagnostic-v1/full-result.json` SHA-256
`8d8d5adb6018a6d90c758501659508777094f51d87c4b2cded0b5fc5ae707f4f`.
The corrected baseline16-v2 then passed all 16 steps across Debug and Release,
all exits zero, including ten dense/sparse native probe executions. Each
profile
reported 127 suites / 1,492 cases / 338,736 assertions, with no failures.
Source/dependency fences passed and owned Xvfb exited zero. Receipt
`baseline-v2/full-result.json` SHA-256
`bcf67851abf57fdc78c52b721346c1e5fb44e47736fc42625e7adbafbd705b57`.
Form production and the ordinary behavioral body are unchanged. This is a
preservation baseline PASS, not an old-behavior RED or an optimization result.
Exact five-test-file integration: The corrected five-test-file diff SHA-256
`26005276d54ed76f59547b94fa8d2d41d162ef9fdd58e25bcb837226be45d525`
was independently reviewed. The original instrumentation diff and failed
receipt
remain preserved. Only the retained Label probe eager-layout/transfer
equations
changed; the ordinary Density body, Main and both passive Tester files remain
unchanged. No production or architecture file is part of this baseline.
Exact-commit Linux native baseline: Instrumentation-only commit
`c58df89e1111e47cc516674968e04f58dcb0a676` passed FreeBSD baseline16
with both profiles 127 suites / 1,492 cases / 338,736 assertions, and clean
same-SHA Linux16 with 338,729 assertions each. Linux receipt
`build/tmp/dd08-form-actual-arity-v1/linux-baseline-full-result.json` SHA-256
`a4b2c40d87e585c1d7c704fc4271d27d4b2bfd7b2c71018fb385281fc2ddbf68`.
Source/dependency and Xvfb cleanup gates passed. The earlier baseline oracle
failure and corrected targeted run remain recorded in the baseline checkpoint.
Linux BEFORE requested-allocation evidence: Both profiles completed all five
matched before shapes at clean c58df,
after native16 qualification, with source/421-dependency/binary fences. Result
`before-heap-result.json` SHA-256
`909641896a6a62822142f23d433cf87a97794f9db34ca40f63856364a0697656`;
archive `before-heap-archive.json` SHA-256
`42ab0748e0f60e7d5f6a4460c18a8964e5ac7d3e33d8048827df33381f7159cb`,
both in `build/tmp/dd08-form-actual-arity-v1/`. Narrow reviewed
immediate-origin
classification reports a 39,328-byte Form Candidate allocation and 752 bytes
per Label candidate in all ten cases over twelve sampled lifecycle phases.
External/unresolved allocations are excluded; I/O warmup is unsampled. These
are classified candidate requests, not whole heap, resources or RSS. The
Candidate origin is live from creation through settlement; Label-candidate
origins are live from capture through completion and zero at settlement. Both
identified categories are zero after disposal. Zero is scoped to these
complete
identified origins, not unresolved external stacks or whole heap. Result
SHA-256
`c5e9e9b585cec357f390787a50546c7e9877ed70c688995b98807cdaad431a88`
is archived in `reviewed-before-origins-v1`. The later storage checkpoint
above records matched after-conversion evidence.
C1x prerequisite reconciliation: C1x exact-commit Linux118 passed on clean
`4fdeb7ad58e7deb1ce83de76e375250e9a715871`. Both profiles reported
127 suites / 1,491 cases / 335,463 assertions; source/421-dependency fences
passed and owned Xvfb exited zero. Archived
`build/tmp/dd08-stack-page-composition-v1/linux-full-result.json` SHA-256
`40711a86ebe187b0358c3c0a0650040df339b606a76cbe69de239950e4652671`.

**2026-11-01 DD-08 C1x: bounded root-Column inner Stack composition —
FreeBSD and exact-commit Linux qualified.**
Five production files compose the qualified Button-only Stack owner through
existing root generic Column routes. The inner Stack is a container
exception, not another leaf; root 256, Stack 12, Field 4 and seven View
owners stay unchanged. No recursive Column/View page grammar is admitted
inside it. Whole DD-08/full 466 and remaining Form/inner-layout/deep Field
integration remain OPEN.

The Label Layouts fixture preserves all existing 18/25/35/48-node variants
and adds 53 tracked extra Widgets in direct and wrapped non-Menu routes. The
five new Widgets are an actual two-Button inner Stack and their owned
Labels, initially selecting the first page. Selected ordinary seeding covers
both inner selections; hidden outer-page preparation measures all inner
pages while preserving Geometry and public selection. A dominant hidden
Button, inactive whole-Stack skip and re-show, changed text, selection ABA,
and same-input fixed Legacy interruption retain all-node, outer-axis and
warm-cache oracles.

Late public mutation snapshots are taken after the mutation. A narrow,
exception-safe observer bracket excludes only nested callbacks caused by the
deliberate public setter, without clearing the surrounding Prepared
interval. Every new Prepared interval retains its zero-under-root observer
assertion. The ordinary-supported shallow Column replacement negative
retains the removed Button, establishes valid selected/hidden state through
public selection, then checks whole-root refusal before restoring the
original tree. A complementary Density variant exercises the direct View
route and a separate actual inner View negative with its complete extra
axis-pair inventory; negative inventory does not expand admitted ownership.

Two composed modes on the existing isolated CLI use a real eleven-Widget
root/baseline/outer-Stack/hidden-Column/inner-Stack graph. A sole first
Stack slot makes default-staged intrinsic refusal discriminate zero Provider
preparation. The supported wrapper then prepares both Button chains. Actual
owned-layout counts govern destruction attempts; the first failed chain and
outer ownership remain held while the independent sibling settles. Outer
successful repeat is a no-op, distinct from the inner Stack's all-repeat
rejection. Refused uncertain retries and disposal inspect known-live
metadata and counters only.

Old-grammar RED campaigns precede production and the composed-mode
insertion. Their reached assertions and later unexecuted phases are reported
separately; no complete wrapped or later-phase RED coverage is inferred.
Existing invocations remain in qualification. Source review is not native
execution evidence.

Old-grammar evidence: The Density old-grammar campaign compiled successfully
and exited 87 at the
first intended Stack8 admission assertion. Later new phases were not reached.
Source stayed unchanged and owned Xvfb exited zero. Receipt
`build/tmp/dd08-stack-page-composition-v1/density-old-grammar-red-v1/full-result.json`
SHA-256 `a9dfabf8bbbfe9075955c89c80d9d430c2c9fcff8f5ea37702ae7ed4a41ec367`.
The separate Label campaign also compiled successfully and exited 87 at the
first intended direct 53-node assertion, with unchanged source and Xvfb exit
zero.
Receipt `layouts-old-grammar-red-v1/full-result.json` in the same unit has
SHA-256
`d9687b59acf4c0dabfbf299ab76b6b64c691a2464a8897b594c82430787273e5`.
Later Label checks and the wrapped variant were not reached before production.
The Density RED used the original reviewed fixture before the later Reference
calibration restoration; it proves that reached admission refusal, not byte
identity with the final corrected Density body.
Focused qualification: The first focused attempt compiled and passed Debug
Label, then Density exited
87 at the inherited assertion `Last direct hidden content changes intrinsic
measurement before any Legacy oracle`. Later phases and Release were not
reached. Source stayed unchanged and owned Xvfb exited zero. Receipt
`build/tmp/dd08-stack-page-composition-v1/focused-v1/full-result.json` SHA-256
`dbfd2f4d88c8f349a05ee080e7682f4df75912d6cccbd0596853bb657cb96dac`.
A print-only diagnostic subsequently isolated a Reference Stack8 measurement
collision: old/current width 892 and height 4,124 were equal although Compute
advanced 1,076 to 1,098 and create advanced 1,064 to 1,086. The earlier
Reference-only ABA setup left text length 4,123, matching the inherited
replacement length (constructor text length 4,098). Native Stack8 passed that
height discriminator, 1,235 to 1,254. Diagnostic
`hidden-diagnostic-v1/full-result.json` receipt SHA-256
`c332280be9d5cc2cfb071e218252050c97eaaba807c99fd54fdfd748abcba71a`.
The temporary diagnostic was removed exactly. A reviewed five-line test-only
change restores the original calibration text after Reference ABA, followed by
fresh admission, Legacy comparison and warm validation. The strict inherited
assertion is unchanged; production and Label tests are unchanged. At that
point, corrected
qualification remained pending. This observation does not demonstrate a
production defect.

The second focused attempt again passed Debug build and Label. Density printed
SUCCESS for all 32 cases / 162,389 assertions, but its process then exited 1
with two finalize/adjust PROGRAM_ERROR messages. This is a separate lifetime
failure, not successful qualification or the earlier calibration collision.
Receipt `focused-v2/full-result.json` SHA-256
`0f9b4416543e27ccd0c5c3d11773d0bdf048a4272d494e069f8fe62c7fe2d363`.
A separately reviewed fixture cleanup correction explicitly destroys the
detached unsupported subtree before releasing its temporary hold at four
existing/new negative-tail sites. This preserves the preparation refusal and
unchanged-state assertions while retiring owned resources before factory
teardown. Production and Label remain unchanged. The third focused campaign
passed all 70 exit-gated steps across Debug and
Release (35 each), including both composed Stack fault modes. Each profile
reported Label 72 cases / 57,526 assertions and Density 32 / 162,389. Both
Density processes exited successfully after cleanup, removing the observed
shutdown failure. Source stayed unchanged and owned Xvfb exited zero. Receipt
`focused-v3/full-result.json` SHA-256
`b7e4d2c5dcdb257eecdf19df177f46791639b2acce4dedd48361a7269496d341`.
The two prior failed attempts remain preserved.
Final qualification: Final FreeBSD qualification passed all 118 steps across
Debug and Release:
52 normal exits zero and 66 expected exits 86. Each profile reported
127 suites / 1,491 cases / 335,470 assertions, with no failures. Source and
dependency fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-stack-page-composition-v1/qualified-v1/full-result.json`
SHA-256 `ba8cfb161481ba813884c5c09a523d7ad69152efd2ae15df0d61f8366f68c4f8`.
The final seven-file c714 diff remained unchanged throughout qualification.
Compiled type storage: Before production, compiled Box Candidate / Child_Slot
payloads were 408 /
472 bytes. Receipt
`build/tmp/dd08-stack-page-composition-v1/compiled-before.json`
SHA-256 `32e128ed5227d59d5b71278c191ad6af1efd7bb7cd04d3f92cd8ed0269a10fd3`.
After production, both payloads remain 408 / 472 bytes. The matching compiled
after receipt SHA-256 is
`0bbf4797e2ace6189398ad468b60f83f6d57f291fbe75170491fbebb26a04773`.
The qualified extractor is unchanged. These type sizes are not requested heap,
total page memory, RSS or performance evidence.
Exact source/test integration: Initial seven-file diff
`0af182a24a8854d586eb742bf4e9400650eac89f77d4cc696d59b5c295a1b445`
was independently reconstructed against the sealed production and test
projections. Calibration-corrected diff SHA-256
`6eaa81ab1fad864a9d000166a371086c66b6c4ec41854f72bc85d4595d2a57a4`
changes only the reviewed five-line Reference calibration restoration in
Density;
all five production files and Label remain byte-identical. Existing
invocations,
strict assertion and modes remain. No temporary diagnostic remains. Mechanical
integration clearance does not substitute for native qualification.
A subsequent four-site explicit negative-tail destruction correction yields
current seven-file diff SHA-256
`c714db6f4267f78cac89e98bd72470e216670f508ef36a725b707b7a6b00b71c`.
The five production files and Label remain byte-identical to the prior diff;
Density assertions are unchanged. Earlier failed attempts remain preserved.
Exact-commit Linux qualification subsequently passed all 118 steps on clean
`4fdeb7ad58e7deb1ce83de76e375250e9a715871`, with both profiles reporting
127 suites / 1,491 cases / 335,463 assertions. Source/421-dependency fences
passed and owned Xvfb exited zero. Archived
`build/tmp/dd08-stack-page-composition-v1/linux-full-result.json` SHA-256
`40711a86ebe187b0358c3c0a0650040df339b606a76cbe69de239950e4652671`.
C1w prerequisite cross-host reconciliation: C1w exact-commit Linux
qualification passed all 114 steps on clean
`baff2488ddf371028754fd95d1c3a0503f2fc0f0`. Each profile reported
127 suites / 1,491 cases / 317,889 assertions; source/dependency fences passed
and owned Xvfb exited zero. Archived
`build/tmp/dd08-intrinsic-stack-owner-v1/linux-full-result.json` SHA-256
`fc8e43d320cb7a49b3418daa6e530e6005e67101d93e09659e0b80f121510b98`.

**2026-11-01 DD-08 C1w: exact Button-page Stack intrinsic owner —
FreeBSD and exact-commit Linux qualified.**
Four production files add explicit intrinsic mode to the existing bounded
Stack owner without changing Box/Window admission. The selected Button joins
hidden Buttons in measurement-only preparation; all pages contribute to the
stable maximum. Column/View/external-scroll pages remain ordinary-only.
Existing ordinary routes, root 256, Stack 12, Field 4 and seven View owners
are unchanged. Whole DD-08/full 466 and remaining complete Layouts
integration stay OPEN.

The Reference-backed Label scenario uses actual two- and twelve-Button
trees, with public one/thirteen-page bound refusals. Every page first
receives positive ordinary Geometry; intrinsic visible/hidden publication
preserves selection and all Geometry. A deliberately larger hidden Button
dominates the envelope. Its preferred policy is restored before the
independent positive Theme-growth gate. Original-envelope scalar
recomposition proves unchanged child measurements and Compute, not fresh
Legacy changed-width parity. Coherent display-only scales, owner/Label
same-input Legacy interruptions, selection ABA/no-op, malformed visibility
and unsupported external-page permission retain exact scalar/cache oracles.
A real ordinary-supported selected shallow Column first publishes
successfully, then intrinsic capture rejects it after recording an earlier
Button candidate; certain partial cleanup restores all holds and scalars.
Foreign Label tests stop at complete-root preflight before private owner
queries. Exact derived/View intrinsic exclusions are source-reviewed;
existing ordinary route regressions remain separate evidence.

Successful unpublished calibration requires one actual create and Compute
per Button, matching Stack -> Button -> Label Initial-stage preparation,
before first/middle/last failure ordinals are interpreted as child
positions. Exact failure counts and diagnostics remain enforced. Two modes
on the existing isolated CLI use the real seven-Widget
root/baseline/Stack/two-Button graph. The actual owned-layout delta governs
destruction attempts; the failed chain and Stack remain retained while the
independent sibling releases. Successful and uncertain repeated settlement
both reject without extra child/Provider work. No ambiguous Layout is read
or cleanup retried.

A complementary native Density scenario uses the existing Runtime fixture
for finite/unbounded width-sensitive measurement and Legacy parity,
separately from Reference counters. New owner tests require the new internal
API: no old- production behavioral RED is attempted or claimed. Earlier
ordinary scenarios and failure modes remain intact; source review is not
runtime evidence.

Focused qualification: Focused-v1 passed all 66 steps across Debug and Release
(33 each), without a
corrective production or test change. Each profile reported Label 72 cases /
57,374 assertions and Density 32 cases / 144,967 assertions; both Stack isolated
modes passed in both profiles. Source/dependency fences passed and owned Xvfb
exited zero. Receipt
`build/tmp/dd08-intrinsic-stack-owner-v1/focused-v1/full-result.json` SHA-256
`4acbf6130a3a905e856345a0d4761b8a4cf2a5e8a98c8bec56a8814dc812ed56`.
The native fixture measured logical Label heights 323 / 76 / 19 at parent widths
80 / 240 / unbounded in both profiles. These are actual fixture measurements,
not universal font expectations or Reference-provider wrapping predictions.
Final canonical qualification is recorded separately below.
Final qualification: Final qualified-v1 passed all 114 steps across Debug and
Release: 52 normal
exit-zero steps and 62 isolated expected-exit-86 steps. Each profile reported
127 suites / 1,491 cases / 317,896 assertions, zero failures. Source/dependency
fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-intrinsic-stack-owner-v1/qualified-v1/full-result.json` SHA-256
`6becc533d11b8ab4a71e6c2f2253c8d4bc194802b684e37ad9dd33062e5601a6`.
The same reviewed six-file integration was qualified without corrective source
or test changes. New-mode qualification is not old-production behavioral RED.
Compiled type storage: Fresh compiled baseline reports Stack Object 2344 bytes,
Candidate 1992 bytes
and Child_Slot 136 bytes. Receipt
`build/tmp/dd08-intrinsic-stack-owner-v1/compiled-before.json` SHA-256
`90edd5a7ab61b282faa26a799f457baa04723675182f20f1e6c1b2c65ea2e109`.
Actual Debug after compilation reports all three unchanged: Object 2344,
Candidate 1992 and Child_Slot 136 bytes. Receipt `compiled-after.json` under
the same unit, SHA-256
`12e266a5a9398db2b2c54111ba8ee2c70ad417128340a54d0d36376177f1c257`.
Type payloads are not requested heap, total retained memory, RSS or savings.
Exact source/test integration: Independent mechanical review reconstructs four
exact production projections,
exact Label direct/isolated bodies plus one scenario and two checks with no
removals, and the independently sealed native Density insertion. Six-file diff
SHA-256 `69f87e3d81b91ec350a88bf87257e19d5c822be9ebaf4763523ebfcf26acfb7d`.
Source review does not itself establish runtime qualification.
Exact-commit Linux qualification: Subsequently passed all 114 steps on clean
`baff2488ddf371028754fd95d1c3a0503f2fc0f0`, with both profiles reporting
127 suites / 1,491 cases / 317,889 assertions. Source/dependency fences passed
and owned Xvfb exited zero. Archived
`build/tmp/dd08-intrinsic-stack-owner-v1/linux-full-result.json` SHA-256
`fc8e43d320cb7a49b3418daa6e530e6005e67101d93e09659e0b80f121510b98`.
C1v prerequisite cross-host reconciliation: Clean exact C1v commit
`3f38389cfd2dcf5c10be5a9a890edb81049763b6`
passed all 110 Linux steps. Both profiles reported 127 suites / 1,489 cases /
302,752 assertions; source/dependency fences passed and owned Xvfb exited zero.
Archived `build/tmp/dd08-grid-page-composition-v1/linux-full-result.json`
SHA-256
`39e0294ad50e8a1cfcd9b8335f59c00db9c6e4051b359a059e6269a53286a9b3`.

**2026-11-01 DD-08 C1v: bounded root-Column Grid composition —
FreeBSD and exact-commit Linux qualified.**
Five production files integrate the qualified exact six-cell Grid owner through
root generic Stack Column pages and generic View content. This is a bounded
container exception, not a new intrinsic leaf. Root opt-in is explicit and
matching in cold/current/cache paths; nested/Frame/Flow capability stays false.
Existing ordinary staged Grid preparation is preserved. Intrinsic staged misuse
refuses before that Grid's Provider work; guarded readiness remains scalar-only.
No ownership or capacity expands. Full Demo Layouts still requires remaining
Form, inner Stack and deeper Field work; whole DD-08/full 466 remains OPEN.

The existing Label non-Menu Layouts fixture retains all 18/25/35-node variants
and adds a 48-node variant, directly and through its existing wrapped View.
The added Grid plus six Button/Label pairs has an explicit original-root census.
Selected geometry is positively seeded; hidden changed-first Label work and
real same-input fixed-constraint Grid Legacy interruption require unforced
repair and warm reuse. Every new Prepared interval independently resets and
checks its lock observer after public/Legacy work. Existing all-node, axis,
Split interaction and final old-negative restoration oracles remain intact.
The complementary Density variant exercises actual native constrained/history
and selected/hidden Grid composition using its existing fixture; no new provider
or standalone framework is introduced. Runtime reachability is recorded below,
not inferred from source review.

Two additional modes on the existing isolated CLI use the actual nineteen-node
root/baseline/Stack/hidden Column/Grid tree. A sole first Grid slot
discriminates
intrinsic staged refusal before Provider work, then certain cleanup restores
baseline. Proper wrapper preparation uses the actual owned staged-layout count
for release-attempt assertions: five successful siblings return to baseline,
while the failed chain, Grid and outer Column remain retained. Refused retries
and disposal inspect known-live metadata only. These modes qualify composition
behavior separately from old-grammar RED evidence; no new canonical Label
scenario or broad uncertain-release framework is added.

Old-grammar evidence: Two separate old-grammar campaigns built successfully,
then exited 87 at the
intended new composition assertions. Density stopped at the first Grid16
original-Window admission assertion; later native/history/axis checks were not
reached. Receipt `density-old-grammar-red-v1/full-result.json` under
`build/tmp/dd08-grid-page-composition-v1`, SHA-256
`bab056e0734545a137f618c6051b4013d8dea3c66d63c948a5b646c7ee6c62ad`.
Label stopped at the first direct non-Menu forty-eight-node/Grid scalar/axis
assertion; the new wrapped Grid variant was not reached on old production.
Receipt `layouts-old-grammar-red-v1/full-result.json` under the same unit,
SHA-256 `3aaf9d3ae9219e0efd74b4a48c87007aa18d071d7bbfc404ec25b0ba1feaec26`.
Both campaigns preserved source and owned Xvfb exited zero. These are scoped
behavioral REDs, not evidence that later new assertions ran on old production.
No separate pure-old production baseline is claimed; the qualified C1u
prerequisite and unchanged prior invocations remain the baseline contract.
Focused qualification: Focused-v1 passed all 62 steps across Debug and Release
(31 each). Each
profile reported Label 71 cases / 43,996 assertions and Density 31 cases /
143,208 assertions. Both composed Grid retained/consumed modes passed in both
profiles. Source/dependency fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-grid-page-composition-v1/focused-v1/full-result.json` SHA-256
`86038a6b382a4b0ffd7157746dd6b427679926ad7981ce086a25728b0716e66c`.
Final canonical qualification is recorded separately below.
Final qualification: Final qualified-v1 passed all 110 steps across Debug and
Release: 52 normal
exit-zero steps and 58 isolated expected-exit-86 steps. Each profile reported
127 suites / 1,489 cases / 302,759 assertions, zero failures. Source/dependency
fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-grid-page-composition-v1/qualified-v1/full-result.json` SHA-256
`0138d126471033d42dd9bffd49f4ae913053cc652bd54f31d0def38bf17a6131`.
The same reviewed seven-file integration was qualified without a corrective
source or test change after the two intended old-grammar RED campaigns.
Compiled type storage: Fresh compiled baseline reports Box Candidate 408 bytes
and Child_Slot 472
bytes. Receipt `build/tmp/dd08-grid-page-composition-v1/compiled-before.json`
SHA-256 `54afd6c744fe93e0f1451b7e58311b93ce52159493f5e67da7b7340294ee1afc`.
Actual Debug after compilation reports both unchanged: Candidate 408 and
Child_Slot 472 bytes. Receipt `compiled-after.json` under the same unit, SHA-256
`9705945a4db00781cfaf25e224d0a5ed928753ef93e832785784628c186894b8`.
These are type payloads, not requested heap, total page memory, RSS or savings.
Exact source/test integration: Independent mechanical review reconstructs all
five production projections
from their exact originals, the exact Label Layouts replacement plus composed
isolated branch and two checks, and the exact sealed Density insertion.
Seven-file integrated diff SHA-256
`7aeac7cea17a9379a7dba6e68187e498a2b6b3d63172a4fbea80df848899459b`.
No ordinary test invocation or canonical scenario was removed. Source acceptance
is separate from runtime qualification.
Exact-commit Linux qualification subsequently passed all 110 steps on clean
`3f38389cfd2dcf5c10be5a9a890edb81049763b6`. Both profiles reported
127 suites / 1,489 cases / 302,752 assertions; source/dependency fences passed
and owned Xvfb exited zero. Archived
`build/tmp/dd08-grid-page-composition-v1/linux-full-result.json` SHA-256
`39e0294ad50e8a1cfcd9b8335f59c00db9c6e4051b359a059e6269a53286a9b3`.
C1u prerequisite cross-host reconciliation: Clean exact C1u commit
`6fb44a0451ba658bde434ef7b3dbd48a9d3167c0`
passed all 106 Linux steps. Both profiles reported 127 suites / 1,489 cases /
284,207 assertions; source/dependency fences passed and owned Xvfb exited zero.
Archived `build/tmp/dd08-intrinsic-grid-owner-v1/linux-full-result.json` SHA-256
`22b2c8df7b5d38b3d879a2a5d7634f8b8c6718685c7b4bdc407719eed45f35d6`.

**2026-11-01 DD-08 C1u: exact six-cell Grid intrinsic owner —
FreeBSD and exact-commit Linux qualified.**
Four production files add explicit intrinsic mode to the existing exact 2x3
six-Button Grid owner. Child membership/authority ordering is made explicit,
captured-current remains usable before preparation, and selected Measurement
stage resources can publish without cell allocation. Ordinary staging and shared
Planning arithmetic remain unchanged. No generic composition/admission, root or
depth budget, View owner count or Provider API expands. This does not complete
Demo Layouts or whole DD-08/full 466.

One Reference-backed Label scenario uses the real root plus baseline Label,
Grid and six Button/Label chains (15 Widgets). It exercises both mode
transitions,
visible/hidden forced root with ancestor hint False, local
hidden-cell/row/column/
all-hidden cases, finite/unbounded and weighted/zero-weight parity, repeated
allocation refusal before successful intrinsic publication, and preprepare
currentness. Real Grid and owned Label Legacy measurement interruptions require
changed actual results with unchanged input revisions before unforced repair.
Theme/coherent display-only scales, spacing/padding/weight ABA and late child
inputs/visibility retain full scalar/resource/hold oracles. First/middle/last
active child creation/Compute failures require exact diagnostics and cannot
retry or publish failed stages. Foreign Labels stop at whole-root preflight;
a real raw derived zero-child Grid is a combined shape/derivation negative,
not a tag-only discriminator. Malformed cell/span grammar otherwise reuses the
existing ordinary suites; no new all-grammar intrinsic claim is made.

One complementary Density scenario uses its existing native Runtime fixture:
actual Window -> Column -> Grid -> six Button/Label chains, also 15 Widgets
but without the Reference fixture's baseline Label. It tests native finite/
unbounded widths, independently measured Legacy scalar/Geometry parity, and
original measurement envelope versus narrower final cells without reflow.
Local inactive pair preservation and real Legacy mode interruption are separate
from the Reference fault matrix. Native metrics are actual fixture observations,
not font-size predictions
or Reference-provider evidence.

Two modes on the existing isolated CLI inject first-Label retained/consumed
release failure. The actual live staged-layout delta determines expected destroy
attempts; there is no assumption of one Layout per cell. Five successful sibling
chains return to baseline while Grid and the failed chain retain known-live
Widget holds. Successful repeat no-op and uncertain repeat/disposal refusal
are checked separately, with no ambiguous resource read or cleanup retry.
Existing ordinary Grid and Flow callback tests remain unchanged. These new-mode
tests require the new owner API; no old-production behavioral RED is claimed.

Focused qualification: Initial focused-v1 stopped during production compilation:
applying Tag to
the specific Grid_Access dereference requires a class-wide object view. No new
test runtime ran. Receipt
`build/tmp/dd08-intrinsic-grid-owner-v1/focused-v1/full-result.json` SHA-256
`b6d8281fb1155f6d34167d5a63b417143a47f7b3fe1e7881a57efb83936d9910`.
Source stayed unchanged and owned Xvfb exited zero. The independently reviewed
one-expression correction uses the existing
class-wide Widget_Access view of the same receiver; the dynamic exact-tag
guard is retained, not replaced with a static tag. Tests remain unchanged.
Corrected focused-v2 passed all 58 steps across Debug and Release (29 each).
Each profile reported Label 71 cases / 43,898 assertions and Density 31 cases /
124,761 assertions; both retained/consumed Grid modes passed. Source/dependency
fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-intrinsic-grid-owner-v1/focused-v2/full-result.json` SHA-256
`5c5f55cbe4fa54167db5c7e6f506f1844b04a7710144ac461b27a1fcd848d3b7`.
The native fixture measured logical Label heights 380 / 76 / 19 at parent
widths 80 / 240 / unbounded in both profiles. These are this actual fixture
observations, not universal font metrics or Reference-provider predictions.
Final canonical qualification is recorded separately below.
Final qualification: Final qualified-v1 passed all 106 steps across Debug and
Release: 52 normal
exit-zero steps and 54 isolated expected-exit-86 steps. Each profile reported
127 suites / 1,489 cases / 284,214 assertions, zero failures. Source/dependency
fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-intrinsic-grid-owner-v1/qualified-v1/full-result.json` SHA-256
`93b53249fbab4ffb4961594370d433ded0f9ae94e51342ab1499379ed289f8c7`.
Compiled type storage: Fresh compiled baseline reports Grid Object 2336 bytes,
Candidate 1952 bytes
and Child_Stamp 168 bytes. Receipt
`build/tmp/dd08-intrinsic-grid-owner-v1/compiled-before.json` SHA-256
`14560df4ec63ab1e7897de7258c6417c491aa1550aa0f81270a844bb8c07ec06`.
The four production source pins were freshly verified before application.
Actual Debug after compilation reports all three unchanged: Object 2336,
Candidate 1952 and Child_Stamp 168 bytes. Receipt `compiled-after.json` under
the same unit, SHA-256
`a0af80cf85eb025600a2a4c4fd80f53f6a24b8132c0c379b98acee5d8dc2c25a`.
These type payloads are not requested heap, total retained memory or savings
evidence.
Exact source/test integration: Independent mechanical review matched the final
six-file projection:
four production files including only the reviewed receiver-tag syntax
correction,
exact native Density insertion, and exact Label direct/isolated additions plus
one scenario and two mode checks. Existing Grid context was already present;
no Label test lines were removed. Final diff SHA-256
`a3c13a61e9de1d626247a1e467f98b06aa22d696046c36827d73077e4330a9c1`.
Source-review acceptance does not itself establish runtime qualification.
Exact-commit Linux qualification subsequently passed all 106 steps on clean
`6fb44a0451ba658bde434ef7b3dbd48a9d3167c0`. Both profiles reported
127 suites / 1,489 cases / 284,207 assertions; source/dependency fences passed
and owned Xvfb exited zero. Archived
`build/tmp/dd08-intrinsic-grid-owner-v1/linux-full-result.json` SHA-256
`22b2c8df7b5d38b3d879a2a5d7634f8b8c6718685c7b4bdc407719eed45f35d6`.
C1t prerequisite cross-host reconciliation: Clean exact C1t commit
`bb56e7a4be1d0c62eeb733bd35be6d1961ae7a0f`
passed all 102 Linux steps. Both profiles reported 127 suites / 1,487 cases /
275,462 assertions, zero failures; source/dependency, Xvfb and clean-head gates
passed. Archived
`build/tmp/dd08-split-page-composition-v1/linux-full-result.json` SHA-256
`e3f90f29612b556a1f4f0ce8034e48ed7b85ffa95706dbc20c0be2c6aee12a31`.

**2026-11-01 DD-08 C1t: bounded root-Column Split composition —
FreeBSD and exact-commit Linux qualified.**
Five production files connect the existing two-Button Split owner to explicitly
opted-in generic Stack Column pages and direct Stack View content Columns.
The twelve-leaf subset is unchanged; Split is a closed container exception.
Nested Box, Frame-owned Box, Flow tile and staged Form-cell capability remain
closed. Existing non-Menu and wrapped Stack routes use the same independently
owned one-stage page candidate. No new owner, retained slot field, root/depth
budget or View pair is introduced by the capability itself.

Qualified test coverage extends existing scenarios, preserving all old calls.
The Density variant uses two actual direct View pages, each with a calibration
Label and horizontal/vertical Demo-shaped Split islands (13 Widgets per page).
It is not the complete Layouts page or its interaction handlers. Its selected,
hidden, locally inactive, changed-first, Theme, same-revision Label Legacy,
whole-root/axis stale veto and malformed/nested/foreign refusal phases passed
the focused and final campaigns below; they are not inferred
from source approval.

The Label variant preserves the 18-node and 25-node lanes and adds a 35-node
lane with both Split orientations to the actual non-Menu Column(Stack) fixture,
directly and through the existing wrapped Layouts route. Whole-root/scalar/axis
Legacy and warm oracles remain; real divider presses are followed by a fresh
post-public-mutation snapshot before warm checks. Public hide retirement is
observed before hidden preservation. Original two-Button pages are restored
before the old negative cases. No new canonical scenario is registered.

Two additional modes on the existing isolated CLI use a real 11-Widget
Stack/hidden-Column/Split tree. The sole first Split discriminates the staged
Box refusal before Provider work; a proper one-stage cycle settles normally.
Retained/consumed first-Label destruction faults preserve the failed chain and
outer Box while the independent second Button settles. Counter/hold checks do
not assume sole-child quarantine, read uncertain resources or retry cleanup.
These modes qualify the new composition behavior and are separate from
old-grammar RED evidence.

Old-grammar evidence: The initial Density old-grammar-red-v1 attempt stopped
during test
compilation: Widget.Object'Class has no selector owner.capture_theme_locked.
No behavioral assertion ran. Receipt
`build/tmp/dd08-split-page-composition-v1/density-old-grammar-red-v1/full-result.json`
SHA-256 `ac60fd13a61740d18a952eb4c1c9fb979c45d538b14a2547df929e4668eafae9`.
Source stayed unchanged and owned Xvfb exited zero. The reviewed test-only
correction uses owner.get_theme and two public
Window.set_theme calls. The Window setter invalidates synchronously without
measuring or arranging; the test snapshots after that public mutation before
Prepared admission. Corrected Density old-grammar-red-v2 passed Debug
compilation, then exited
87 at the intended Split13 original-Window admission assertion. Receipt
`build/tmp/dd08-split-page-composition-v1/density-old-grammar-red-v2/full-result.json`
SHA-256 `3355b199486b2d28cd2d111366abab74693e7e24ae9b9a6532f84e1448b132d0`.
Source stayed unchanged and owned Xvfb exited zero. Later new composition
phases were not reached on old production. The separate Label old-grammar
campaign passed Debug compilation, then exited
87 at the intended thirty-five-node/Splits assertion in the first direct
non-Menu route. Receipt
`build/tmp/dd08-split-page-composition-v1/layouts-old-grammar-red-v1/full-result.json`
SHA-256 `9ecb09eba7577c8e130323985125a5ce520f51818134af70f43512f01bd82b5a`.
Source stayed unchanged and owned Xvfb exited zero. The wrapped new route
was not reached on old production. Production and the separate composed
isolated branches were applied only after these scoped behavioral REDs.
Focused qualification: Focused-v1 compiled, then the Label suite stopped at the
unchanged
non-Menu warm-cache assertion. Receipt
`build/tmp/dd08-split-page-composition-v1/focused-v1/full-result.json` SHA-256
`91a577cf2f072c3086d9c64f7e980ba3d0c3c32866ab738e7b0dd78f8de24d85`.
Source stayed unchanged and owned Xvfb exited zero. A temporary print-only
diagnostic reproduced the direct 35-node lane at warm
call 4: prepared/nondeferred/not-pending and all scalar preservation predicates
passed, Provider diagnostics were equal and Compute stayed 1727 to 1727; only
the accumulated lock-witness count was nonzero (532). Diagnostic receipt
`build/tmp/dd08-split-page-composition-v1/warm-diagnostic-v1/full-result.json`
SHA-256 `d9628342062992eadc5be287479ea5f9758d310bbee08c46496a78b512cb15b1`.
The new explicit Legacy traversal had shared the installed observer with the
next Prepared interval, unlike existing phases. The reviewed bounded fix resets
only immediately before each new Prepared interval and adds a zero-lock-witness
assertion to both changed-first and recovery checks. It does not disable the
observer or weaken the warm assertion. The diagnostic was removed by exact
restoration before any correction; corrected focused-v2 passed all 54 steps
across Debug and Release (27 each).
Each profile reported Label 70 cases / 38,546 assertions and Density 30 cases /
121,368 assertions, including both composed Split isolated modes. Source and
dependency checks passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-split-page-composition-v1/focused-v2/full-result.json` SHA-256
`5f2aa57fc1250e219b9132708dd83f5f8d073bce46b6855d888fc9e05baa0fb7`.
Final canonical qualification is reported separately below.
Final qualification: FreeBSD qualified-v1 passed all 102 steps across Debug and
Release:
52 normal exits zero and 50 expected isolated exits 86. Each profile reported
127 suites / 1,487 cases / 275,469 assertions, zero failures. Source and
dependency fences passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-split-page-composition-v1/qualified-v1/full-result.json` SHA-256
`41e4f66fea88f7272a13c92c49fe1a1036ff454b54b41938cbb83baea7e1fe02`.
The final reviewed seven-file source/test projection remained unchanged.
Compiled storage: Fresh compiled Debug baseline reports Box Candidate 408 bytes
and
Child_Slot 472 bytes, using the qualified C1r extractor. Receipt
`build/tmp/dd08-split-page-composition-v1/compiled-before.json` SHA-256
`7018f80eda6e9ed2196b7f7a7c279c79a9c83da7363280bd01f932caf5e0510a`.
The observation used HEAD 59aef868 with only Density test work in progress;
all five production files were still unchanged. The actual Debug after
observation reports both payloads unchanged, 408 / 472
bytes; receipt `compiled-after.json` under the same unit, SHA-256
`1322c0bf18bdb581e095aab6e5fa95d6e844da8a819bd40fb0f1b02d98e7a843`.
This establishes compiled layout only, not successful runtime qualification,
requested heap or savings evidence.
Exact source/test integration: Independent mechanical review matched all seven
files: five production
files exactly match the reviewed source projection, Density matches its reviewed
public-Theme correction, and Label matches the preserved Layouts block with
only the bounded observer-interval correction plus the new isolated branch and
two checks. No temporary diagnostic remains. Final diff SHA-256
`854928256b6311ad75d08a9345b7cf2deda5d3a93f89792df20090196686d92b`.
Old-grammar receipts therefore establish the reached missing capability, not
byte identity of every final Label assertion; the strong warm oracle is
unchanged.
Exact-commit Linux qualification subsequently passed all 102 steps on clean
`bb56e7a4be1d0c62eeb733bd35be6d1961ae7a0f`. Both profiles reported
127 suites / 1,487 cases / 275,462 assertions, zero failures; source/dependency,
Xvfb and clean-head gates passed. Archived
`build/tmp/dd08-split-page-composition-v1/linux-full-result.json` SHA-256
`e3f90f29612b556a1f4f0ce8034e48ed7b85ffa95706dbc20c0be2c6aee12a31`.
C1s prerequisite Linux reconciliation: Clean exact C1s commit
`59aef86805c8d3533c909cb48076d5e89e9d6903`
passed all 98 Linux steps. Both profiles reported 127 suites / 1,487 cases /
260,345 assertions, zero failures. Archived
`build/tmp/dd08-intrinsic-split-owner-v1/linux-full-result.json` SHA-256
`f77b34cf26ec1206ab6195f92dca6f2ca7e7dde6628a859158031b24bafe7eb8`.

Whole DD-08 and the full 466-node Demo remain OPEN. These bounded Split islands
do not close Layouts' remaining Form/Grid/inner Stack/deeper Field dependencies.

**2026-11-01 DD-08 C1s: exact two-Button Split intrinsic owner —
FreeBSD and exact-commit Linux qualified.**
Four production files add explicit measurement-only mode to the existing Split
owner and clear its cache on Legacy measure/arrange. Visible and hidden Split
roots are supported; both Button children remain locally visible. No Window,
Box or Stack grammar, owner count, root/depth budget or Provider API changes.
This does not complete the Demo Layouts page or whole DD-08/full 466.

One direct Label-suite scenario exercises both orientations under a complete
seven-Widget root proof. Ordinary publication seeds real child Geometry and
active divider state; a public press seeds positive drag origins. Explicit
visible intrinsic publication preserves that interaction snapshot. Legal hide
retires pointer state; hidden intrinsic work preserves the post-retirement
snapshot rather than resurrecting captured state. Two added passive getters
observe drag origins; existing Split interaction tests are unchanged.

Mode matching, repeated early allocation refusal, finite/unbounded constraints,
changed-first text/preferred split, Theme padding, coherent display-only scales
with positive fresh work and logical extent invariance, same-input Legacy
interruption, preferred-split ABA and child data/visibility stale veto are
covered by the new scenario. First/second child create/Compute faults require
exact exception diagnostics and certain resource/Widget-hold restoration.
A real zero-child derived object tests combined unsupported shape/derivation,
not an isolated tag discriminator. A legally reattached foreign owned Label is
refused by complete-root preflight before private owner/cache calls.

Two modes on the existing isolated CLI exercise retained/consumed first Label
release failure through Split's two Button owners. The failed chain and Split
remain retained while the independent second chain settles. Repeated settlement
(including a successful repeat) is refused by the existing guard; uncertain
retry/disposal performs no further child work. No ambiguous Layout is read and
no new failure framework or cleanup retry is introduced. These new-mode API
tests do not claim an old-production behavioral RED.

Focused qualification: The initial focused-v1 attempt stopped during test
compilation: Ada's
case-insensitive identifiers made the local function divider_state collide
with type Divider_State. Production compiled; no new test runtime ran. Receipt
`build/tmp/dd08-intrinsic-split-owner-v1/focused-v1/full-result.json` SHA-256
`e4a02910d0ccd78b14fa6b5956dc91f3269dcbfd56e2b0101ba6631aa590fe61`.
Source stayed unchanged and owned Xvfb exited zero. The reviewed correction
renames only that function and its two calls to read_divider_state, preserving
the type, all assertions and production. Corrected focused-v2 passed 50 steps
across Debug and Release (25 each).
Each profile reported Label 70 cases / 38,466 assertions and unchanged density
30 cases / 106,331 assertions. Both retained/consumed Split modes passed in
both profiles. Source/dependency checks passed and owned Xvfb exited zero.
Receipt `build/tmp/dd08-intrinsic-split-owner-v1/focused-v2/full-result.json`
SHA-256 `18e8e91f4c08ff3697d08ab76ee5abfa7a32e191f88162bf72e83f334f2a2e9b`.
Final canonical qualification is reported below.
Final qualification: FreeBSD qualified-v1 passed all 98 steps across Debug and
Release:
52 normal exits zero and 46 expected isolated exits 86. Each profile reported
127 suites / 1,487 cases / 260,352 assertions, with zero failures. The source
manifest stayed unchanged, dependency checks passed and owned Xvfb exited zero.
Receipt `build/tmp/dd08-intrinsic-split-owner-v1/qualified-v1/full-result.json`
SHA-256 `193f2eb3aa41fc73f5a2b297918cb4a1204e85a01e8b32ae88f979fb5b38e16b`.
The final seven-file source/test projection remains the independently reviewed
integration below.
Compiled type storage: Fresh Debug DWARF before/after reports Split Object 2296
bytes,
Candidate 560 bytes and Button_Slot 32 bytes, all unchanged. The mode fields fit
existing type layout. Before receipt `compiled-before.json` SHA-256
`f1631181c76ffec6223a5c2055fc69ec1802ea94d91d05e706b9b4f3762ad149`;
after `compiled-after.json` SHA-256
`a2258a46bc3a636d1e089c5c0f3d45b6f38416a03c993bfa4043bef67f5fbaac`,
both under `build/tmp/dd08-intrinsic-split-owner-v1`. These are compiled type
payloads, not requested heap, total memory or savings measurements.
Source/test integration: Independent mechanical review matched the final
seven-file diff:
four production files, two passive Tester files and exact Label additions
(direct scenario, isolated branches, required context and two mode checks),
with no Label test removals. Diff SHA-256
`7f111426b2495285e51816c4151c132e8ae2dee45362132a4762161545fc7ec0`.
The corrected direct helper is the only change after the initial compiled
attempt; existing ordinary Split tests remain untouched.
Exact-commit Linux qualification subsequently passed all 98 steps on clean
`59aef86805c8d3533c909cb48076d5e89e9d6903`. Both profiles reported
127 suites / 1,487 cases / 260,345 assertions, zero failures. Archived
`build/tmp/dd08-intrinsic-split-owner-v1/linux-full-result.json` SHA-256
`f77b34cf26ec1206ab6195f92dca6f2ca7e7dde6628a859158031b24bafe7eb8`.
C1r prerequisite cross-host status: Clean exact C1r commit
`3e6584aa5c7420be481745a764d6377863cfee6d`
passed all 94 Linux steps. Debug and Release each reported 127 suites / 1,486
cases / 257,745 assertions, zero failures. Source and all 421 dependency fences
passed; owned Xvfb exited zero. Archived
`build/tmp/dd08-flow-page-composition-v1/linux-full-result.json` SHA-256
`fa385f1edc4881f57dfbaab4bfd1d195141f78a29e4f9f566b871179789d4c6e`.

**2026-11-01 DD-08 C1r: bounded Flow composition — FreeBSD and
exact-commit Linux qualified.**
Five production files opt the existing Flow owner into generic Stack-page and
View-content root Columns. Flow consumes the existing nested Box allowance;
its own child Columns remain shallow. The twelve leaf kinds are unchanged.
No new owner type, View pair, root budget, depth budget or persistent cache
framework is introduced. Full 466 and whole DD-08 remain OPEN.

The faithful actual-layout Images 23 subtree (activation handlers omitted) and
true non-Menu direct/wrapped Layouts fixture exercise separate routes. Existing
invocations remain. New variants add Flow children and retain all-node
Legacy/Prepared scalar, geometry and relevant axis oracles. Reference
resource-free fallback evidence is distinct from native
loaded-image evidence. Root authority is re-established before private shape
and cache queries. No native visual acceptance is inferred.

Old-grammar evidence: Tests-only qualification first stopped during Density
compilation; the
preserved `images-old-grammar-red-v1/full-result.json` receipt is
`7f1d8a80d6cad09312dd6265fd873eb6c7f635361ba676e2f3ede5cb8672481d`.
It is not behavioral RED. After the reviewed test correction, the unchanged
old grammar compiled and refused the intended new Images composition (exit 87),
receipt `images-old-grammar-red-v2/full-result.json` SHA-256
`f7d2aff7476b443a555e42b406dcb345f1980d6565535347b7eabd6ce6c7298a`.
The separate Label old-grammar run compiled and stopped at the first direct
non-Menu composition oracle (exit 87), before the wrapped/later new checks;
`layouts-old-grammar-red-v1/full-result.json` SHA-256
`11b8c3511d3de0d2f2456b8558acf21f97dcd11251c366270600ea7a9da1c9a4`.
Both behavioral runs preserved source and owned Xvfb exited zero. These paths
are under `build/tmp/dd08-flow-page-composition-v1`. The post-production
focused-v1 attempt then stopped at test compilation on a redundant isolated
`use type` clause; no new isolated runtime ran. Receipt SHA-256
`22943d794789f3e7f88ebd4e21c14a564958e571eda1f10397c63a1f027bb634`.
Removing only that compiler-rejected redundant clause changes no assertion or
production behavior. Corrected focused-v2 passed Debug Label, including the
new direct/wrapped Layouts checks, then failed an Images packing-height oracle;
later isolated modes and Release were not reached. Receipt SHA-256
`2b30157e6d3c99873450404cf4cc18e9bcf153c4321b2c4671646aa8674cda6e`.
A print-only diagnostic retained that assertion and observed native viewport
widths 479→333 with two-tile threshold 492: both widths produced three rows and
Flow preferred height 639. No packing-threshold crossing occurred, so this
failure does not demonstrate a production defect. Diagnostic receipt SHA-256
`e53c842d29843433545ee6e5845125bafbae78748c04277ea6e117876d492de4`.
The reviewed correction retains shrink/Legacy parity and adds a measured
packing-threshold crossing: a narrow selected page, hidden wider root, then
wider selected page must reduce Flow height. Temporary diagnostics were removed.
Production stayed unchanged; initial RED test bytes are not claimed identical
to the final corrected fixture.
Post-production focused evidence: Final focused-v3 passed 46 steps across Debug
and Release (23 each): Label
69 cases / 35,866 assertions and density 30 cases / 106,331 assertions.
The four composed Flow retained/consumed executions passed with exact exit-86
markers. Source/dependency checks passed and owned Xvfb exited zero.
Receipt `build/tmp/dd08-flow-page-composition-v1/focused-v3/full-result.json`
SHA-256 `47d17652974c5042f42253d47a5f0d00e9343d7a10341e200ca06c9b024b0ef3`.
The final canonical campaign is reported separately below.
Final FreeBSD qualification: FreeBSD passed all 94 steps: 52 normal exit-zero
steps and
42 expected exit-86 isolation steps. Debug and Release each reported 127 suites
/ 1,486 cases / 257,752 assertions, zero failures. Source/dependency checks
passed and owned Xvfb exited zero. Receipt
`build/tmp/dd08-flow-page-composition-v1/qualified-v1/full-result.json` SHA-256
`e38bcb3c93f97a1416cc85c79f1fd48faa94871fef3e9d1cd0c479a51c180f12`.
Compiled storage evidence: Debug compiled Box Candidate remains 408 bytes;
Child_Slot grows
464→472 bytes (+8 per retained actual-arity slot). After receipt
`build/tmp/dd08-flow-page-composition-v1/compiled-after.json` SHA-256
`aa445d3fdd60c30eab18e94f08e8e3f3d84ee498879fddee34fdfeef7217593f`.
These are type payload observations, not requested allocation bytes, total
page memory, RSS or savings.
The existing Linux94 box-retained receipts subsequently establish requested
allocation bytes without another profiler campaign. Both profiles report a
440-byte Box candidate and slot buffers 0 / 480 / 14,168 / 120,840 bytes at
arities 0 / 1 / 30 / 256. Candidate and buffer remain stable from capture
through
settlement and are both zero after disposal/final teardown. Relative to the
prior C0 observed buffers 0 / 472 / 13,928 / 118,792, the retained buffer cost
is
+8 bytes per slot, not a saving. This immediate-origin attribution covers only
Box candidate/buffer allocations, not child owners, Widgets, Provider resources,
allocator arenas or RSS. Receipt
`build/tmp/dd08-flow-page-composition-v1/linux-box-slot-observation.json`
SHA-256 `9b2365a99fc29af92b62f7f34ba20cddde44a06d1eb733660bc2648111d70e3f`.
Exact integration review: Independent mechanical review confirmed all seven
files: five
production files match reviewed source, and the two test files contain only
the reviewed original/new variants and two isolated mode checks, including
the precise threshold and compiler-only corrections. Final diff SHA-256
`895bfdf7a25afd44589af7d1b69130a1e7a5b9e85e918152ceb0ec047df07520`.
No temporary diagnostic output remains.
Exact-commit Linux qualification subsequently passed all 94 steps on clean
`3e6584aa5c7420be481745a764d6377863cfee6d`, both profiles
127 / 1,486 / 257,745. Source/dependency fences and owned Xvfb cleanup passed.
Archived `linux-full-result.json` under this unit, SHA-256
`fa385f1edc4881f57dfbaab4bfd1d195141f78a29e4f9f566b871179789d4c6e`.

Two post-production modes on the existing isolated CLI test a genuine hidden
Stack Column→Flow→Column→Label chain. A sole-first-Flow default-staged misuse
refuses before Provider work and settles certainly. The supported wrapper
cycle restores its baseline. Retained/consumed first Label-destroy faults keep
the outer Box quarantined; retry/disposal refuses before child work and exact
pre-fault Widget references survive. This new-API coverage is not old-grammar
RED evidence. It adds no allocator-failure seam or fake Stack ancestry.

C1q prerequisite is now qualified on both hosts with completed immediate-origin
heap evidence below; its direct 256 probe remains distinct from Window root 256
admission. Flow stage/constraint provenance and unique child ownership remain
caller contracts, not an arbitrary independent descendant-publication guarantee.

**2026-11-01 DD-08 C1q: shallow Flow intrinsic/ordinary owner —
FreeBSD and exact-commit Linux qualified; bounded heap sampling complete.**
Six production files introduce Flow.Prepared and expose the existing shallow
Box capability without changing Window/Box/Stack grammar. Flow owns actual-arity
slots, active Box candidates or inactive Widget holds, and a scalar cache under
the existing unique-owner/constraint-epoch premise. Original measurement drives
packing; allocation does not reflow typography. Legacy callbacks remain
incremental, and real style changes now fence the Flow cache with input revision.
No optional Box published-envelope witness API was implemented.

Focused qualification before memory instrumentation passed all 34 steps in both
profiles: Label 69/35,806 and density 30/85,608, including retained/consumed Flow
exit-86 modes. Receipt `focused-v1/full-result.json` under
`build/tmp/dd08-intrinsic-flow-owner-v1` has SHA-256
`a189242b109c28c419ab4d030f0c4d59df01f4cc3b40b86f30355669bbee2286`.
Source/dependency checks passed and owned Xvfb exited zero.
Final FreeBSD qualification passed all 90 steps (52 normal exit-zero steps and
38 expected exit-86 isolation steps). Debug and Release each reported 127 suites
/ 1,486 cases / 236,969 assertions, with zero failures. Source/dependency checks
passed and owned Xvfb exited zero. Receipt `qualified-v1/full-result.json` in
the same unit has SHA-256
`1e2954af68e13ad40eb08a2096e14aac17a3909600f60dee1ee71f3eb76e260c`. Exact-commit
Linux qualification and separately gated Linux heap sampling subsequently passed
on clean `d7953f2fe232a9c7be7b2acb4395462f662e0ffe`. Linux passed all 90 steps,
with both profiles reporting 127 / 1,486 / 236,962 and unchanged
source/dependencies.
Owned Xvfb exited zero. Archived `linux-full-result.json` SHA-256
`447e3ad627f43033426a832e0d27f9b69fea449187d15e477fede08a6e0b6747`.
Independent final integration review verified the exact 11-file, 84,750-byte
diff, SHA-256
`f54a6db5cbc0013682fd92ea127e6f4a1f4d3ce3e332b320022bed2b1c49759e`: six
production files, unchanged reviewed Density scenario, reviewed Label
isolated/memory additions, dispatcher and two test-only observers. The memory
instrumentation changes no production owner or canonical scenario registration.
No test removals or incidental dependency edits were included.

One direct-owner Density scenario uses six invocations: Reference empty-Column
arities 0/1/256/257 and Reference/native rich three-Column Label/Image trees.
The root is retained throughout; no Window Prepared entry point is called.
The 256/257 endpoints are owner bounds, not Window root-256 admission. Native
uses the maintained sample.svg with an actual loaded-resource witness;
Reference has no image factory. Text counters do not count image-provider
resources. Original finite-80 constraints remain fixed while final allocation
narrows 40→20, with original-envelope and independent Legacy parity oracles.
Intrinsic publication preserves every descendant Geometry, including explicit
false ancestor hint for the forced Flow root. Inactive Column descendants
preserve measurements/Geometry, not resource identity.

Warm counters, positive Reference work, equal-active-count visibility swap,
Label/Image inputs, padding, spacing ABA, same-revision Legacy interruption and
retained public reorder are exercised. Fresh second-create/second-Compute
faults prove partial preparation cleanup; they are not allocator/partial-capture
faults. Foreign descendants stop at the complete-root authority proof before
Flow private capability/cache calls. Existing C1p streaming callback tests
remain byte-unchanged. No old-production behavioral RED was attempted for the
new owner API, which did not exist in the prerequisite source.
Two new modes on the existing isolated storage-contract CLI exercise the actual
Flow→Box→Label chain: successful settle/repeat/dispose restores its baseline;
retained and consumed first-release failures preserve quarantine, reject repeat
settlement/disposal and do not dereference ambiguous resources. These are not
new allocation-failure or whole-Window composition claims.

The existing CLI accepts `--dd08-box-candidate-retained-probe N flow` for
N=0/1/3/256, leaving its original two-argument Box invocation unchanged.
These empty-Column arities report the
known-live Candidate payload, slot capacity and owner counts through existing
synchronous heap phases. Maximum Flow subtree is 257 Widgets (259 including
fixture root/baseline Label), not Window root-256 admission. The payload observer
refuses uncertain settlement. Settled child/self ownership is zero while the
vector may remain until dispose; final fixture/scope resources must be zero.
The first instrumentation application stopped after writing the intended
Label/dispatcher changes because the proposed Tester directory did not exist; no
build or test ran. The corrected established `tests/guiyom` destination was
reviewed and only the two missing Tester files were installed under exact
partial-state pins. The reusable inserter now validates every destination
directory before its first write. This was a tooling application failure, not a
production/runtime failure.

Final focused qualification passed 42 steps, including eight direct arity probes
(0/1/3/256 in each profile), with unchanged Label 69/35,806 and density
30/85,608. Final focused receipt SHA-256
`16e05edc1f7c4861df2f36b5c17f9147278a680094e1a991f7d9dfd7527e63d1`. Native
observed Candidate payload was 400 bytes, vector capacity exactly arity,
captured self hold one plus N Box candidates, and settled self/Box ownership
zero with vector retained until disposal. The baseline one Layout / zero
Paragraphs / one Provider reference stayed unchanged until teardown reached
zero. These are payload/capacity/ownership observations, not malloc-byte
evidence.
Serial Linux Massif sampling passed both profiles at arities 0/1/3/256, after
the same-SHA native campaign. Source, binary and dependency fences remained
intact. Immediate allocation origins, not inclusive ancestor stacks, yielded:

| Empty Columns | Flow candidate | Flow slot buffer | Child Box candidates | Sum |
| ---: | ---: | ---: | ---: | ---: |
| 0 | 432 | 0 | 0 | 432 |
| 1 | 432 | 104 | 440 | 976 |
| 3 | 432 | 296 | 1320 | 2048 |
| 256 | 432 | 24584 | 112640 | 137656 |

Values are observed requested-live bytes in each profile, stable from capture
through completion. Settlement releases only the child Box category; Flow and
its buffer remain until disposal, after which all three categories are zero.
Positive unmatched Prepared-ancestor allocations were zero throughout. These
are known empty-Column candidate allocations, not Widgets, image/text resources,
whole-Window heap, allocator arenas or RSS. The 400-byte designated native
payload is distinct from the observed 432-byte allocation. No old Flow-candidate
heap baseline or savings claim exists. Campaign archive SHA-256
`16846b9683b3d1ffbd5d0391716c95dad7c4fec6dee3238cda2e541a944ffec1`;
immediate-origin classification receipt
`linux-flow-immediate-origin-result.json`
SHA-256 `dc164192a5131f4d64699181c14a98f9d7196e13f727862aa492a6ca41415d10`.

Debug compiled type evidence: Flow Object 2080→2176 bytes (+96); the new
Candidate is 400 bytes and Child_Slot 96 bytes. Before receipt
`compiled-before.json` SHA-256
`891bfdc22b8886cab613ee125496d54f52ba1a0aea69486111bcf8fccf2b76b8`;
after `compiled-after.json` SHA-256
`628779b840d52fcfab38659848f87ddaf1b758b6d6ae624c8fca97e5f53d8ad1`.
These are type payload sizes, not allocator charges, retained heap, RSS or speed.
There is no pre-existing Flow Candidate allocation baseline or heap-saving claim.

C1p prerequisite cross-host status:
Clean exact commit `cbf61803fdbfbfa5a63cd541704959a7596de512` passed all 78
Linux steps; both profiles reported 127 suites / 1,485 cases / 234,375
assertions. Source/dependency checks passed and Xvfb exited zero. Archived
`build/tmp/dd08-flow-planning-v1/linux-full-result.json` SHA-256
`563534928bf9ba16eaabf803b2849cdf5e9f45fb2ea4f4075c96ccfcffbcbfc4`.
Actual Images23 still needs bounded Flow composition/admission. Full466 and
whole DD-08 remain OPEN; root256, Stack12, Field4 and seven View owners are
unchanged. No full-page or visual acceptance follows from these direct owners.

**2026-11-01 DD-08 C1p: incremental Flow scalar planning extraction —
FreeBSD and exact-commit Linux qualified.**
Existing minimum/preferred packing helpers move into Flow.Planning; arrangement
is split into scalar next-rectangle and post-callback advance operations.
Legacy retains incremental visibility/measurement/spacing reads and actual
virtual callback order. Clipped row heights, zero-width wrapping, saturation,
coordinate errors and post-child item-count overflow timing are unchanged.
No frozen child array, automatic final-width remeasure, Prepared Flow owner,
cache or Window/Box admission is introduced. The Flow Object spec and retained
fields are unchanged; this is not a measured heap or performance improvement.

Old-API baseline and qualification:
Before production extraction, the tests-only old-API baseline passes all
**four** steps (build and canonical suite in both profiles), each canonical
**127 / 1,485 / 234,382**. The three added Flow scenarios pass against the
original implementation. Source/dependencies remain unchanged and owned
Xvfb exits zero.
`build/tmp/dd08-flow-planning-v1/legacy-baseline-v1/full-result.json`, SHA-256
`b38bd2abd11be0fd589cbdfa31696de0194655429699c6459d09d60c864208d5`.
This is parity baseline evidence, not a behavioral RED.
After extraction, the final FreeBSD campaign passes all **78** steps:
44 exit-zero steps and 34 isolated executions with expected exit 86. Both
Debug and Release pass canonical **127 / 1,485 / 234,382**, identical to
the tests-only old-API baseline. Source/dependencies remain unchanged and
owned Xvfb exits zero.
`build/tmp/dd08-flow-planning-v1/qualified-v1/full-result.json`, SHA-256
`a109a53b32c5743d253f252ff040dcbd699235436968d0c4f48d945f705eb20a`.
Clean exact commit `cbf61803fdbfbfa5a63cd541704959a7596de512` passed all 78
Linux steps; both profiles reported 127 suites / 1,485 cases / 234,375
assertions. Source/dependency checks passed and Xvfb exited zero. Archived
`build/tmp/dd08-flow-planning-v1/linux-full-result.json` SHA-256
`563534928bf9ba16eaabf803b2849cdf5e9f45fb2ea4f4075c96ccfcffbcbfc4`.
Exact review:
Independent exact integration review clears diff `1530bf51`: the existing
Flow body plus two new Planning files match reviewed extraction `7c842d6e`,
and the test file matches the unchanged baseline projection `972ee012`.
The new planner API passes scalar offsets/extents rather than exposing the
ancestor-private Inner_Axis type. No additional owner/cache or admission
changes are included.
C1o prerequisite cross-host status:
Linux at clean exact commit `c8da48d6` passes all **78** steps, both profiles
**127 / 1,482 / 234,367**, preserving source/dependencies and owned Xvfb
exit zero. Archived
`build/tmp/dd08-direct-stack-view-v1/linux-full-result.json`, SHA-256
`901bb4424d486f4c1f9c6fe8461777af2ae5d191e65d1346675825a2d5f05e39`.

Three added old-API scenarios use literal expected scalars rather than calling
the new planner as their oracle. They exercise callback changes to spacing,
next-child measurement and visibility; an intentional second-child callback
exception with earlier child commit but unchanged throwing/later/root Geometry;
and exact-fit, one-less, zero/unbounded width and clipped-row placement.
Unexpected fixture/cleanup failures log their original exception and terminate
with exit 87, without retrying uncertain cleanup or unwinding borrowed counters.
The baseline is expected behavioral PASS, not a reproduced production bug/RED.
No arithmetic-limit runtime claim is inferred from these bounded fixtures.

The future Flow owner must preserve original measure-stage packing inputs and
separate final allocation, rather than introducing allocation-triggered reflow.
Active child lifetime may use the existing Box candidate's continuous hold;
that future ownership/API design is not implemented here. Actual Images23 still
needs Flow owner/composition qualification. Unsupported pages, full466 and
whole DD-08 remain OPEN; all current node, depth, Field and View-owner limits
are unchanged.

**2026-11-01 DD-08 C1o: bounded direct Stack View pages —
FreeBSD and exact-commit Linux qualified.**
Seven existing production files integrate the explicit generic View owner into
the actual Menu/sidebar Stack and a shallow sole Column(Stack) root. Existing
paired page routes remain Menu-only. Direct pages use actual parent/ordinal,
existing seven Window owner slots and independent durable Stack Widget holds.
No new manager, axis owner, candidate type or node/depth capacity is added.
The twelve-leaf/bounded-Frame content grammar and Field4 remain unchanged;
this is not rich Layouts or complete Demo-page admission.

Tests-only old-grammar evidence:
The Debug build passes, then the new scenario exits 87 at its first native
Menu/two-direct-page original-Window admission assertion. The preceding C1n
owner scenario passes. Later C1o cases, including Reference, non-Menu, fault,
saturation and policy checks, are not reached in this RED campaign.
`build/tmp/dd08-direct-stack-view-v1/old-grammar-density-v1/full-result.json`,
SHA-256 `20358658d18be8473bf5f1addccff5267c91b11ed0030b547cc865ac2c8ff35d`.
Source is unchanged and owned Xvfb exits zero.

Qualification and exact review:
After the reviewed production change, the focused campaign passes all **30**
steps on the unchanged original test body: both profiles Label **69 / 35,804**
and density **29 / 83,023**. The new native/Reference lifetime, axis, capacity
and policy assertions are reached and pass. Source/dependencies remain
unchanged and owned Xvfb exits zero.
`build/tmp/dd08-direct-stack-view-v1/focused-v1/full-result.json`, SHA-256
`7204a31cf4c69ff11d92a44e2d132c81509c456dd152d279eefe7c71f2a6da58`.
The final FreeBSD campaign passes all **78** steps: 44 exit-zero steps and
34 isolated executions with expected exit 86. Debug and Release each pass
canonical **127 / 1,482 / 234,374**, with zero failures, unchanged source/
dependencies and owned Xvfb exit zero.
`build/tmp/dd08-direct-stack-view-v1/qualified-v1/full-result.json`, SHA-256
`2f7e32207598dd732b2cd571bae0e59f338ac65d406749c2f733d8c8ce6fdfcc`.
Linux at clean exact commit `c8da48d6` passes all **78** steps, both profiles
**127 / 1,482 / 234,367**, preserving source/dependencies and owned Xvfb
exit zero. Archived
`build/tmp/dd08-direct-stack-view-v1/linux-full-result.json`, SHA-256
`901bb4424d486f4c1f9c6fe8461777af2ae5d191e65d1346675825a2d5f05e39`.
Independent exact integration review clears diff `b4bc1333`: all seven
production files match the reviewed source projection; Density adds only the
unchanged reviewed scenario and its registration, with no test removals.
The Reference content-height fixture uses its existing width-plus-one height
rule, not newline counting. Native multiline overflow is checked separately;
neither lane establishes physical visual acceptance or universal font metrics.
Compiled storage:
The same compiled Debug extractor reports Stack Candidate **936 → 1,992 B**
(**+1,056 B**) and each fixed Child_Slot **48 → 136 B** (**+88 B**).
Window Object remains **9,072 B** and Scroll_Owner_Slot **160 B**.
Borrowed Page_Scroll_Entry grows **24 → 32 B** (**+8 B**) and
Page_Scroll_Plan **192 → 248 B** (**+56 B**). These are compiled type
sizes, not retained heap, allocator overhead, cumulative stack or performance
measurements. Existing fixed Stack slots now include the direct-page lifetime
and exact measurement/constraint witnesses; no capacity increase is implied.
`build/tmp/dd08-direct-stack-view-v1/compiled-before.json`, SHA-256
`730b0cfd10eb2ff63da2f7258c14534b829a56436dffc6e84a9336c33552268d`;
`build/tmp/dd08-direct-stack-view-v1/compiled-after.json`, SHA-256
`54a819e7128d583c61ae1f21b76fd88f2b5d6e2224a1db06fe76ef2b1e5fc830`.
The existing native retained-Box probe also reports actual live Box Candidate
payload **408 B**, unchanged before/after in both Debug and Release, despite
the captured guarded-role flag. This is designated-object payload, not total
owned heap or vector-buffer allocation. Four pinned phase logs are compared in
`build/tmp/dd08-direct-stack-view-v1/box-payload-comparison.json`, SHA-256
`ddd8829d9caea9b88acf428109a0d7d6862e7fd836bcf175b0f7fb11984caed2`.
C1n prerequisite cross-host status:
Linux at clean exact commit `19794dde` passes all **78** steps, both
profiles **127 / 1,481 / 224,244**, preserving source/dependencies and owned
Xvfb exit zero. Archived
`build/tmp/dd08-intrinsic-viewport-owner-v1/linux-full-result.json`,
SHA-256 `116b2c34bfac7c35a0b0ea509ab7ca63547801401f8c49d1bdccd393bd1d6907`.

The new original-Window scenario retains all-node Measure/Geometry and all-pair
oracles across selected/hidden/warm and Legacy comparison, actual Field4/5,
seven/eight owners including sidebar, both horizontal policies, and unsupported
vertical-policy refusal. Reference cases exercise real nonzero vertical ABA,
selected final-axis saturation with positive post-restoration extent growth,
hidden saturated-axis no-op with changed intrinsic measurement, public page
detach/reappend under independent captured holds, and exact next-Compute fault.
Reached evidence is limited to the campaigns above. Reparent tests do not claim
injection precisely inside the corrective recapture gap; no horizontal ABA or
new nested uncertain-release injection is claimed. Existing isolated owner
failure cases remain prerequisite coverage.

Shared readiness dominates guarded publication under the same original-root
LCBS. Every direct measurement retains an exact constraint witness; all owners
are mapped freshly before axes. Mixed Form roots, arbitrary container families,
full466 and DD-08 remain OPEN. Compiled type bytes are not retained heap/RSS,
a cumulative stack bound, or a performance improvement.

**2026-11-01 DD-08 C1n: explicit generic Viewport owner lane —
FreeBSD and exact-commit Linux qualified.**
Six existing Viewport/Box files add an explicit generic-content opt-in without
Stack/Window admission. The actual parent/ordinal and existing bounded Column
capability are retained. Resolved child constraints are frozen and rechecked
against existing arrangement history before axis guards. A shared scalar commit
keeps content extents/measured maxima coherent without changing intrinsic
Geometry, Context state or arranged history. The existing Box candidate remains
the sole content owner; no manager, owner slot or capacity is added.

Initial attempt classification and actual old-API regression:
The first insertion attempt refused before any source write because the
expected Scroll.Prepared context was absent. The subsequently launched
`old-api-red-v1` campaign therefore ran only the unchanged old tests: its two
steps passed with no regression marker. It is an unchanged-suite baseline,
not a behavioral RED.
`build/tmp/dd08-intrinsic-viewport-owner-v1/old-api-red-v1/full-result.json`,
SHA-256 `51dd0a0cf03e1ff5538f9adaf7b0313236a9f2097a375363e582c2cab81bbf95`.
The preserved initial-attempt classification records that distinction.

After the reviewed insertion-only context fix, the unchanged old-API body
compiles and exits 87 at its intended final assertion after known-good cleanup,
reporting `HIDDEN_VIEW_LEGACY_CONTENT_CURRENT=FALSE`. Earlier oracles prove
changed hidden content, unchanged hidden axes and no extra Legacy Compute.
The later explicit Legacy arrangement consumes stale content bookkeeping.
`build/tmp/dd08-intrinsic-viewport-owner-v1/old-api-red-v2/full-result.json`,
SHA-256 `138656e84f624528eac69d92c3e64d0386b601d47fb8d6fee1579918bb52879b`.
This is an observed existing-lane continuation RED, not a generic opt-in RED.

A separate new generic-lane parent-cache experiment on the pre-guard source
builds successfully and exits 87 at `Locally visible View cannot reuse ordinary
cache beneath its now hidden actual parent`. Earlier Reference history/failure
checks are reached; the later native lane is not reached in this RED run.
`build/tmp/dd08-intrinsic-viewport-owner-v1/parent-cache-red-v1/full-result.json`,
SHA-256 `4af003ee08480a2ca0e4eb62e6d78aadc87f3d03c7dd968d69518c322ef5e575`.
Source remains unchanged and owned Xvfb exits zero. The final reviewed guard
requires actual-parent visibility for ordinary generic cache reuse. This is
separate from the existing hidden-content-to-Legacy continuation defect.
Ordinary baseline, new-mode and final qualification:
The ordinary plus old-API baseline passes all **eight** steps, both profiles
canonical **127 / 1,480 / 223,381**, with unchanged source/dependencies and
owned Xvfb exit zero. This is the initial six-file owner source plus the old-
API test, before the final generic parent-visibility guard and new-mode tests.
`build/tmp/dd08-intrinsic-viewport-owner-v1/ordinary-regression-baseline-v1/full-result.json`,
SHA-256 `a47ba001e709843ae0cfa6557cf4de4748a092bc4dd4861b11c8ab39862583c0`.

After the parent guard, the focused campaign passes all **30** steps in both
profiles: Label **69 / 35,804**, density **28 / 72,900**, including the actual
Reference/native generic owner scenario and retained/consumed View executions
with expected exit 86 and exact markers. Source/dependencies remain unchanged
and owned Xvfb exits zero.
`build/tmp/dd08-intrinsic-viewport-owner-v1/focused-v1/full-result.json`,
SHA-256 `45b8b5813a222ef0ea11ff06730157845c1397cc7bb50c4db5af0835fdeeb4bb`.
Both Debug and Release report logical native wrapping heights **532** with
prior width 32, **247** at finite width 80, and **19** unbounded. These are
measured values for this fixture, not universal font metrics or native visual
acceptance. The fixture retains a real Window boundary but invokes owners
directly; it does not establish new Window/Stack admission.
The final FreeBSD campaign passes all **78** steps: 44 exit-zero steps and
34 isolated executions with expected exit 86. Debug/Release each pass canonical
**127 / 1,481 / 224,251**. Source/dependencies remain unchanged and owned
Xvfb exits zero.
`build/tmp/dd08-intrinsic-viewport-owner-v1/qualified-v1/full-result.json`,
SHA-256 `91d91dc52e8dc829dba99e2219ebdbbb60933598d4a5b96d9f5699e8f2f98af0`.
Linux at clean exact commit `19794dde` passes all **78** steps, both
profiles **127 / 1,481 / 224,244**, preserving source/dependencies and owned
Xvfb exit zero. Archived
`build/tmp/dd08-intrinsic-viewport-owner-v1/linux-full-result.json`,
SHA-256 `116b2c34bfac7c35a0b0ea509ab7ca63547801401f8c49d1bdccd393bd1d6907`.
Compiled storage and exact review:
At clean commit `6f7b0d37`, compiled Debug Viewport Object storage is
**2,336 B** and Candidate storage **968 B**.
`build/tmp/dd08-intrinsic-viewport-owner-v1/compiled-before.json`,
SHA-256 `caa8e22f139d9bafbacf04496c3382a0989a4231806fca1bd76ef0f686768593`.
After the production build, the same extractor reports Object **2,336 B**
unchanged and Candidate **1,016 B**, an increase of **48 B**.
`build/tmp/dd08-intrinsic-viewport-owner-v1/compiled-after.json`,
SHA-256 `f19f239ae49c1d86e71efd16c216f91ac4c4faa23a06a645b5039d859e894444`.
The existing candidate carries resolved child constraints and mode, not a
duplicate raw-history stamp. These are compiled type sizes, not retained
heap, malloc overhead, RSS or a performance claim.
Independent exact integrated review clears the final eight-file diff
`2bc17118`: six reviewed production files, including the final parent guard,
and unchanged reviewed test bodies in two test files, with no test removals.
C1m prerequisite cross-host status:
Linux at clean exact commit `6f7b0d37` passes all **74** steps, both profiles
**127 / 1,479 / 223,331**. Source/dependencies remain unchanged and owned
Xvfb exits zero. Archived
`build/tmp/dd08-frame-box-composition-v1/linux-full-result.json`,
SHA-256 `d73ec48ac0dea70d92e57f99fd6928a46fd3cde67bcd253b8a167246e4ebae93`.

The old-API continuation experiment distinguishes hidden publication from the
later explicit Legacy arrange: hidden publication preserves axes, while Legacy
arrange is allowed to change them and must consume the new content measurement.
New generic-mode tests require the new internal opt-in; their separate
parent-cache RED concerns the initial implementation of that new lane, not
pre-existing generic support. Positive low-level composition calls owe complete current subtree authority
and the enclosing constraint epoch. Existing authority-refusal suites remain
prerequisite evidence; this unit adds no foreign-owner runtime phase. Actual text wrapping,
finite/unbounded/history constraints and resource-failure coverage are qualified
only by the reached campaigns above, not inferred from Reference arithmetic.

Root256, Field4, Stack12, one nested-Box allowance and seven View owners remain.
Existing selected rich content does not imply hidden intrinsic closure for all
families. Direct Stack View mapping, full466 and DD-08 remain OPEN; no heap,
RSS or speed improvement is claimed.

**2026-11-01 DD-08 C1m: bounded Frame page composition —
FreeBSD and exact-commit Linux qualified.**
Existing Box/Stack/Window dispatch composes exact Frame content through the
existing Frame and separately owned shallow-Box candidate slots. Frame is not
a thirteenth leaf: the twelve-kind leaf subset remains, with a bounded container
exception. Direct Frame-to-Row/Column consumes the existing one nested-Box
allowance; nested Frames may only be empty or contain an exact Label. Locally
hidden Box content is refused even under an inactive Frame. Field ancestry and
all node, depth, Stack and View-owner limits remain unchanged.

Tests-only old-grammar evidence:
The first tests-only old-grammar density attempt fails compilation, before
any behavioral assertion: the new generic Frame block lacks a local
UNBOUNDED_CONSTRAINTS definition and visibility for Unsigned_64 equality.
`build/tmp/dd08-frame-box-composition-v1/old-grammar-density-v1/full-result.json`,
SHA-256 `23bdf054fd0c039cd4cacb66756d722a8b7b878da45d4099c399f7283a46875b`.
Source remains unchanged and owned Xvfb exits zero. This receipt is not an
old-admission RED. After the reviewed test-only fix, the density retry builds successfully,
then exits 87 at the first `Non-template sole Column page admits the actual
original Window` assertion.
`build/tmp/dd08-frame-box-composition-v1/old-grammar-density-v2/full-result.json`,
SHA-256 `31cc0499b7784dc421effcbd5049da56c166c2710e1f556aa2483fa1b8a9a58d`.
The separate Layouts run builds successfully, then exits 87 at the first
direct non-Menu eighteen-node scalar/axis oracle.
`build/tmp/dd08-frame-box-composition-v1/old-grammar-layouts-v1/full-result.json`,
SHA-256 `9c6827ab2c72a0ccf56dcc8b35ee16b9b90c02c94af794dc06d0dc9c75c9fb80`.
Both preserve source and exit owned Xvfb with zero. Later added checks and
the wrapped variant are not reached on old production. No separate pure-old
baseline is run: qualified C1l is the prerequisite, and existing invocations
remain in the subsequent qualification suite.
Focused/full qualification and exact source review:
The first post-production focused campaign passes all **26** steps, both
profiles Label **68 / 35,759** and density **27 / 72,032**. Source and
dependencies remain unchanged and owned Xvfb exits zero. This does not
erase the preceding tests-only compile failure recorded above.
`build/tmp/dd08-frame-box-composition-v1/focused-v1/full-result.json`,
SHA-256 `4f2dbbfea9c110ab0784d041b9697f2264aa7d4b4942f218e3a314f117856834`.
The final FreeBSD campaign passes all **74** steps: 44 exit-zero steps and
30 isolated executions with expected exit 86. Debug/Release each pass canonical
**127 / 1,479 / 223,338**, with zero failures. Source/dependencies remain
unchanged and owned Xvfb exits zero.
`build/tmp/dd08-frame-box-composition-v1/qualified-v1/full-result.json`,
SHA-256 `87e37d5b4f00c59f1ef9eee2aa8f11b8b47aaa2068a767d8e9b7386f8b9e6c6b`.
Linux at clean exact commit `6f7b0d37` passes all **74** steps, both profiles
**127 / 1,479 / 223,331**. Source/dependencies remain unchanged and owned
Xvfb exits zero. Archived
`build/tmp/dd08-frame-box-composition-v1/linux-full-result.json`,
SHA-256 `d73ec48ac0dea70d92e57f99fd6928a46fd3cde67bcd253b8a167246e4ebae93`.
Independent exact integrated review clears the final five-file diff
`0e4e2710`: three reviewed production bodies and two test files. Existing
invocations and original-root/axis oracles remain; no unrelated owner or
capacity change is included.
C1l prerequisite cross-host status:
Linux at clean exact commit `dba51065` passes all **74** steps, Debug/Release
each **127 / 1,479 / 208,952**. Source/dependencies remain unchanged and
owned Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-frame-owner-v1/linux-full-result.json`,
SHA-256 `0dc51ccbd28498ad948b7cc1bd72a7a3d67a8c8bbf44becdbee0590da25ed71c`.

Tests retain existing generic, multipage and direct/wrapped Layouts fixtures
and their original-root/axis oracles. The actual Demo Frame-to-Column(padding8)
to-Label route is inventoried, not replaced by a Label-only approximation.
Selected positive geometry, hidden changed-first measurement, unforced recovery
from real Legacy interruption, inactive preservation/re-show, locally hidden
Label nonparticipation and unsupported/foreign/deeper content refusal are
qualified only by phases actually reached in the campaigns above. Existing
C1l isolated release tests remain owner evidence, not a newly injected whole-
root partial-publication failure. No new harness, resource owner or axis pair
is introduced.

The ordinary selected warm path and intrinsic hidden path validate the same
bounded Frame capability. Fresh whole-root authority still precedes logical
shape reads, including inactive descendants. No compatibility alias, generic
recursive planner, new provider contract or sibling-library change is added.
Whole Layouts/TextEditor/List pages and direct Stack Viewports remain separate;
full466 and DD-08 remain OPEN. No memory or speed improvement is inferred.

**2026-11-01 DD-08 C1l: Frame intrinsic owner closure —
FreeBSD and exact-commit Linux qualified.**
The existing Frame owner gains matching intrinsic capture/publication/cache,
Legacy cache invalidation and an uncertain-settlement entry guard. Explicit
Frame participation does not force a locally hidden Label. A visible Label
uses its existing measurement/resource publication; both Geometries remain.
The external shallow Box stays separately owned by the enclosing caller,
with a once-only copied-measure handoff and paired preflight/publication.

Old-API regression and ordinary baseline:
The tests-only old-API experiment first compiles successfully, then exits 87
at the intended final assertion after known-good cleanup. It reports
`FRAME_LEGACY_FIXED_MEASURE_CACHE_CURRENT=TRUE`: real empty-Frame Legacy
measurement changes the result to fixed **20 x 30** with unchanged input
revisions, while the ordinary cache remains current.
`build/tmp/dd08-intrinsic-frame-owner-v1/old-api-red-v1/full-result.json`,
SHA-256 `5c06191df106fa51e81353a16f665809b7776a43a21490b5e9fecb335861792a`.
Source remains unchanged and owned Xvfb exits zero. The old-API test is kept
unchanged through the production change; this is not a new intrinsic-mode RED.
After the four-file production change, all eight ordinary plus unchanged
old-API regression baseline steps pass. Both profiles report Label
**66 / 33,388**, density **27 / 57,661**, and canonical
**127 / 1,477 / 206,596**. New intrinsic/external-owner/isolated tests were
not yet installed. Source/dependencies remain unchanged and owned Xvfb
exits zero.
`build/tmp/dd08-intrinsic-frame-owner-v1/ordinary-regression-baseline-v1/full-result.json`,
SHA-256 `653b468688b74d975a78264bef84180f5d897407089dca77db6e5f41d1084096`.
Focused/full qualification and exact review:
The first focused campaign passes all **26** steps, both profiles Label
**68 / 35,751** and density **27 / 57,661**. This includes four actual
isolated Frame executions: retained/consumed release cases in both profiles,
with expected exit 86 and exact case markers. Source/dependencies remain
unchanged and owned Xvfb exits zero.
`build/tmp/dd08-intrinsic-frame-owner-v1/focused-v1/full-result.json`,
SHA-256 `cd5e286baad0e9b4493bc9b32305eaa56a4b8ec2c5a2de53a0487e7c31837a06`.
The final FreeBSD campaign passes all **74** steps: 44 exit-zero steps and
30 isolated executions with expected exit 86. Debug/Release each pass canonical
**127 / 1,479 / 208,959**, with zero failures. Source/dependencies remain
unchanged and owned Xvfb exits zero.
`build/tmp/dd08-intrinsic-frame-owner-v1/qualified-v1/full-result.json`,
SHA-256 `0b15b0a158969176f0baab290394292b8e8b01eca7365dbc81e5151a460f0dc9`.
Linux at clean exact commit `dba51065` passes all **74** steps, Debug/Release
each **127 / 1,479 / 208,952**. Source/dependencies remain unchanged and
owned Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-frame-owner-v1/linux-full-result.json`,
SHA-256 `0dc51ccbd28498ad948b7cc1bd72a7a3d67a8c8bbf44becdbee0590da25ed71c`.
Independent exact integrated review clears SHA-256
`7feddeb32ac79d45d7e02a99f20e2274ff68801bde807b6ee2b6a7307a55af6c`: the
four reviewed production files and bounded existing-suite test additions,
including the unchanged old-API regression, intrinsic owner/external-Box
cases and isolated release cases. No unrelated deletion or import change
is included.
Compiled storage evidence:
At clean commit `8e32e49d`, the compiled Debug Frame Object is **2,160 B**
and its Candidate **400 B**, extracted using the existing DWARF method.
`build/tmp/dd08-intrinsic-frame-owner-v1/compiled-before.json`,
SHA-256 `086f081569a60315f14e1a2be8a40c1a292702f9b62ee7fe22856e7413dd0ff9`.
After the production build, the Debug Object remains **2,160 B** and the
Candidate is **408 B**, an **8 B increase** from 400 B.
`build/tmp/dd08-intrinsic-frame-owner-v1/compiled-after.json`,
SHA-256 `ce6bc6f580c6c9054a46e234a7a8909d682a8b25c59487205ae5bea5170f0401`.
The required publication-mode Boolean extends the existing Boolean tail;
compiled alignment yields this type-size increase. No new allocation site or
owner is introduced, but the existing Candidate payload is not unchanged.
These are compiled type sizes, not retained heap, malloc overhead, RSS or
a performance claim.
C1k prerequisite cross-host status:
Linux at clean exact commit `8e32e49d` passes all **70** steps; Debug/Release
each report **127 / 1,476 / 206,532**. Source/dependencies remain unchanged
and owned Xvfb exits zero. Archived
`build/tmp/dd08-image-box-composition-v1/linux-full-result.json`,
SHA-256 `7e86936683fab806ed241814593ac03dd7b2b4fcc4f70ab9266eb73daee37502`.

Direct owner evidence must distinguish empty/Label content from the real
separately retained Box candidate. Positive low-level composition calls prove
the entire current subtree on the exact root before topology/current/cache.
Foreign-child refusal calls hold the original root but do not claim authority
over the foreign subtree. No fake Stack parent or leaf-only ancestry ABA
claim is used. A hidden content Label is
unconsumed, not a source of positive Provider work. A locally visible Box under
a hidden Frame uses the existing intrinsic Box stages with the actual Frame
parent; this direct-owner exercise does not imply enclosing Window admission.

New-mode tests require the new internal API; no old-production intrinsic-mode
RED is claimed. The separate empty-Frame old-API experiment uses real changed
fixed constraints and unchanged input revisions. Existing staged Frame/Form
failure tests retain their exact error/counter/atomicity scope; any newly
executed isolated retained/consumed cases are recorded only in the qualification
above, not inferred from source review. Compiled type storage is not a heap,
RSS or speed claim. Box/Stack/Window admission and all current depth, node and
seven-View limits remain unchanged. Frame composition and full466 remain OPEN.

**2026-11-01 DD-08 C1k: scalar image-pair intrinsic Box composition —
FreeBSD and exact-commit Linux qualified.**
The existing Box owner composes exact Image and Image_Button through its five
existing dispatch seams. The closed leaf subset grows from ten to twelve;
child slots, scalar owners, resource ownership and axis-pair ownership do not.

Tests-only old-admission evidence:
Both tests-only old-grammar campaigns pass their Debug build, then fail stop
with exit 87 at the intended new composition assertions. Density
first reaches `Non-template sole Column page admits the actual original Window`.
`build/tmp/dd08-image-box-composition-v1/old-grammar-density-v1/full-result.json`,
SHA-256 `2cbe5aef112c3c277a863d3cf53322e39918eec4797edcb7d4e5ea1864e436fb`.
The separate Label run first reaches the direct non-Menu two-Column oracle
covering existing sibling/root and fifteen new node scalars plus optional
outer Scroll axes.
`build/tmp/dd08-image-box-composition-v1/old-grammar-layouts-v1/full-result.json`,
SHA-256 `60ad3748510942b0c42d1ab33aeda780fd8b9215a5b78841da8bfd29979783a6`.
Both preserve source and exit owned Xvfb with zero. Later added checks and
the wrapped variant are not reached on old production; no wrapped-route RED
is claimed. No separate pure-old baseline is run for C1k: the qualified C1j
owner unit is its prerequisite.
Focused/full qualification and exact source:
The first post-production focused campaign passes all **22** steps in both
profiles: Label **65 / 33,331** and density **27 / 57,661**. Source remains
unchanged, dependency checks pass and owned Xvfb exits zero.
`build/tmp/dd08-image-box-composition-v1/focused-v1/full-result.json`,
SHA-256 `2961c106b9838cc06426c371b721b97518e1e2971c7d14b21267ae3ebf682205`.
The final FreeBSD campaign passes all **70** steps: 44 exit-zero steps and
26 isolated executions with expected exit 86. Debug/Release each pass canonical
**127 / 1,476 / 206,539**, with zero failures. Source remains unchanged,
dependency checks pass and owned Xvfb exits zero.
`build/tmp/dd08-image-box-composition-v1/qualified-v1/full-result.json`,
SHA-256 `859ba697c47b20544d954ee844cc7f4b60ce0e09f11831f11d9ebfc35380b754`.
Linux at clean exact commit `8e32e49d` passes all **70** steps; Debug/Release
each report **127 / 1,476 / 206,532**. Source/dependencies remain unchanged
and owned Xvfb exits zero. Archived
`build/tmp/dd08-image-box-composition-v1/linux-full-result.json`,
SHA-256 `7e86936683fab806ed241814593ac03dd7b2b4fcc4f70ab9266eb73daee37502`.
Independent review and source preservation:
Independent production/test review found no remaining mandatory issue.
The sole writer verified the actual production body against the reviewed
original/changed sources and normalized patch `3208ea50`; the complete
three-file integrated diff is SHA-256
`ffeceba0fe493cf779d6ba7dd90eb50084801925215449cf4f7fac8aeb9d82e4`.
C1j prerequisite cross-host status:
Linux at clean exact commit `a827f3e6` passes all **70** steps, both profiles
**127 / 1,476 / 190,857**. Source/dependencies remain unchanged and owned
Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-image-owner-v1/linux-full-result.json`,
SHA-256 `068d855e4615a328ab5db317433601d0a55def39367fc34d6a651a62b9bc61e2`.

Fixtures exercise actual standalone Images and actual Image_Button-owned Image
nodes, with an explicit nonzero 13 x 17 child-measure seed: Button Legacy
measurement does not supply that seed itself. Direct/nested placement,
selected/hidden participation, inactive scalar preservation/re-show, changed
scalar inputs, real same-revision Legacy interruption, Theme changes and
foreign owned-child refusal are qualified only by the reached phases above.

The coherent Reference lane has no image factory; its text counters do not
observe image-provider work. The native-profile lane uses the maintained
`demo/sample.svg` and checks actual binding/load metadata before scalar test
mutations. Dedicated Image_Button resource/refcount/batch tests retain their
separate resource-evidence scope. Adding standalone Image and Image_Button
plus its owned Image to the existing generic multipage fixture contributes
three Widgets and no View pair; its four-owner-plus-Field page grows from ten
to thirteen Widgets alongside the unchanged actual Scroll pages.

Root/direct-child256, Field4, Stack12, one nested level and seven View owners
remain unchanged. Full Images-page admission still requires other container
and direct Stack View contracts. Full466 and DD-08 remain OPEN; no heap or
speed improvement is inferred from this dispatch extension. The preceding
C1j ordinary Image cache RED is owner evidence, not a C1k grammar RED.

**2026-11-01 DD-08 C1j: scalar Image/Image_Button intrinsic owners —
FreeBSD and exact-commit Linux qualified.**
The existing scalar owners gain matching intrinsic capture/publication/cache
modes, with no new child candidate, image resource or enclosing admission.
Standalone Image's Legacy measure/arrange now clear its Prepared cache;
Image_Button already did so and does not measure its owned Image. Intrinsic
Image_Button publication preserves the owned Image's Measure/Geometry as well
as the owner's Geometry. Mode support is separate from the ordinary Image
Legacy-cache interruption regression.

Ordinary plus old-API regression baseline:
The old-API regression first compiled successfully against unchanged production,
then exited 87 at the intended final assertion after known-good cleanup. It
reported `IMAGE_LEGACY_FIXED_MEASURE_CACHE_CURRENT=TRUE`: real Legacy
measurement changed the prior unbounded **100 x 100** result to fixed **20 x 30**
without changing input revisions, yet the ordinary cache remained current.
`build/tmp/dd08-intrinsic-image-owner-v1/old-api-red-v1/full-result.json`,
SHA-256 `b356010765f4eab571fecbe55918361e85fa49458a43ccf21adecf50eee986e7`.
The source remained unchanged and owned Xvfb exited zero. This is an observed
ordinary-cache RED, not an intrinsic-mode or owned-Image geometry RED.
After the seven-file owner change, the ordinary plus unchanged old-API
regression baseline passes all eight steps: test build, Label, density and
canonical suite in both Debug and Release. Each profile reports Label
**64 / 31,534**, density **27 / 41,990**, canonical
**127 / 1,475 / 188,962**. New intrinsic-mode tests were not yet installed.
`build/tmp/dd08-intrinsic-image-owner-v1/ordinary-regression-baseline-v1/full-result.json`,
SHA-256 `17a92309f82d8053d39e6c6415150454264730299d0e5a82131a1e8312fb85f7`.
Source/dependencies remain unchanged and owned Xvfb exits zero.
Focused/full qualification and source review:
The first focused campaign passes all 22 steps in both profiles: Label
**65 / 33,327** and density **27 / 41,990**; source/dependencies remain
unchanged and owned Xvfb exits zero.
`build/tmp/dd08-intrinsic-image-owner-v1/focused-v1/full-result.json`,
SHA-256 `e899f6d2d67c3072f7864460ca2eedf691032ef9225ce0367e9b27664016d744`.
This focused result includes the new intrinsic Image tests, not the new
Image_Button coverage, which runs only in the canonical suite.
The final FreeBSD campaign passes all **70** steps: 44 exit-zero steps and
26 isolated executions with expected exit 86. Debug/Release each pass canonical
**127 / 1,476 / 190,864**, with zero failures. This canonical run includes the
new Image_Button coverage as well as the ordinary and intrinsic Image tests.
The final source matches the frozen inputs and owned Xvfb exits zero.
`build/tmp/dd08-intrinsic-image-owner-v1/qualified-v1/full-result.json`,
SHA-256 `e1557f229eb884c8d8bb026c76951ddf7e8fe64f37c6c222343ae656745e0f57`.
Linux at clean exact commit `a827f3e6` passes all **70** steps, both profiles
**127 / 1,476 / 190,857**. Source/dependencies remain unchanged and owned
Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-image-owner-v1/linux-full-result.json`,
SHA-256 `068d855e4615a328ab5db317433601d0a55def39367fc34d6a651a62b9bc61e2`.
Independent production/test review and exact integrated-diff review
(`30617f7a`) found no remaining mandatory issue. The nine-file integration
contains the reviewed seven production files and two test files; the old-API
regression remained unchanged through production and qualification. No new
consumer API, enclosing grammar or resource owner is included.
Compiled storage evidence:
Before the change, the compiled Debug Image Object is **2,384 B** and
Image_Button Object **2,192 B**; their Candidates are **344 B / 408 B**.
The extraction uses the existing DWARF method at clean commit `9e0f04ee`.
`build/tmp/dd08-intrinsic-image-owner-v1/compiled-before.json`,
SHA-256 `b3db72f969e5fac8e9c287ecd990b526fde5fa74e01ba5d53b398c0750bd3af5`.
After the production build, the same Debug extractor reports all four type
sizes unchanged: Objects **2,384 / 2,192 B**, Candidates **344 / 408 B**.
`build/tmp/dd08-intrinsic-image-owner-v1/compiled-after.json`,
SHA-256 `4fedf7ffb148ed8569b1c00aa6f35824b6ee10c5fa5bee8c77ee03d7e09179bc`.
These are compiled Debug type sizes, not requested malloc bytes, retained
heap, RSS or a performance claim.
C1i prerequisite cross-host status:
Linux at clean exact commit `9e0f04ee` passes all 70 steps, Debug/Release
each **127 / 1,474 / 188,897**. Source/dependencies remain unchanged and
owned Xvfb exits zero. Archived
`build/tmp/dd08-four-leaf-box-composition-v1/linux-full-result.json`,
SHA-256 `6d781c44511f30a731499c5d497a741dada3e59342583f5d1e8ab5ddc2f87839`.

The old-API regression uses a real fixed-constraint Legacy measurement with
unchanged input revisions, not a new-mode signature or fabricated resource.
New-mode tests require the new internal API; no old-production intrinsic-mode
behavioral RED is claimed. Direct tests distinguish standalone Image scalar
resource witnesses from Image_Button's existing actual image-resource fixture.
Text-Provider counters do not establish absence of image-provider work.
Unexpected Image_Button test cleanup now fails stop with exit 87 instead of
silently swallowing cleanup failure and unwinding borrowed providers. The old
handler already guarded against repeat cleanup; this change is not a new
product recovery manager or failure model.

Mode, finite constraints, repeated early allocation refusal, changed-first
Theme inputs, logical display-scale behavior, stale inputs, foreign-boundary
refusal and settlement remain qualification gates. Existing ordinary callers
and release-attempt ordering remain. No consumer API, Box/Stack/Window grammar,
root/direct-child256, Field4, Stack12 or seven-View capacity is broadened.
Full466 and DD-08 remain OPEN; later Image-pair Box integration is separate.

**2026-11-01 DD-08 C1i: four-leaf intrinsic Box integration —
FreeBSD and exact-commit Linux qualified.**
Existing Box capture/publication/cache now composes collapsed Combo, Check,
Radio and Switch through their qualified intrinsic owners. There is no new
child slot, manager, provider API or resource ownership. The original Window
remains the transaction boundary across generic pages, existing non-Menu and
wrapped Layouts routes, and generic pages beside real Scroll owners.

Baseline and discriminating old-admission RED:
the tests-only old-grammar density run passes its build, then reaches the
intended refusal and fail-stops with exit 87 at `Non-template sole Column page
admits the actual original Window`. Source is unchanged and owned Xvfb exits
zero. Receipt
`build/tmp/dd08-four-leaf-box-composition-v1/old-grammar-density-v1/full-result.json`,
SHA-256 `69442f8440fd69cabd80d14c6937260a0e003249b39064456bff9f62b5ed4910`.
This is a preserved non-passing campaign demonstrating admission RED, not a
production failure. Later generic mode/scale/inactive assertions are not reached
in that old-code run.
The separate old-grammar Layouts campaign passes its build, then the first
direct non-Menu case fail-stops with exit 87 at its two-Column/twelve-node
scalar oracle. Receipt
`build/tmp/dd08-four-leaf-box-composition-v1/old-grammar-layouts-v1/full-result.json`,
SHA-256 `682aec50c4912da4232c9cb711d1b937eb8c1ca9640e659af86578992b32116c`.
The old wrapped Layouts case is not reached, so no wrapped-route RED is claimed.
Focused/full qualification and exact source:
Focused-v1 passes all **22** steps on its first post-production attempt,
both profiles Label **63 / 31,476** and density **27 / 41,990**. Source and
dependencies remain unchanged and owned Xvfb exits zero. Receipt
`build/tmp/dd08-four-leaf-box-composition-v1/focused-v1/full-result.json`,
SHA-256 `dd2e6019323288a5a97ee0d132eae79fe37d5cb0c238ff7d04bcafb918edd14a`.
FreeBSD Debug/Release each pass canonical **127 / 1,474 / 188,904**,
Label **63 / 31,476**, density **27 / 41,990**, and the unchanged heap/CPU
accounting suites. All **70** steps pass: 44 exit-zero steps and 26 isolated
executions with expected exit 86. Source/dependencies remain unchanged and
owned Xvfb exits zero. Receipt
`build/tmp/dd08-four-leaf-box-composition-v1/qualified-v1/full-result.json`,
SHA-256 `971647ab9eabc55dcc49152b3560e4c95a28b91d629518496eb1497c354ade5b`.
Linux at clean exact commit `9e0f04ee` passes all 70 steps, Debug/Release
each **127 / 1,474 / 188,897**. Source/dependencies remain unchanged and
owned Xvfb exits zero. Archived
`build/tmp/dd08-four-leaf-box-composition-v1/linux-full-result.json`,
SHA-256 `6d781c44511f30a731499c5d497a741dada3e59342583f5d1e8ab5ddc2f87839`.
Independent review/source preservation:
independent production/test and exact integrated-diff reviews found no
remaining mandatory issue. The integrated change contains only the reviewed
Box body and two test files; the tests are unchanged from the intended RED
campaigns. New generic and multipage cases preserve existing invocations and
whole-root/axis oracles. Expanded Combo remains refused by the retained source
gate and existing Direct_Combo regression; no new generic expanded-Combo
negative is claimed. No production-only old-suite baseline was separately run
for this unit; the two recorded old-grammar campaigns each built and reached
their scoped intended failure.
C1h prerequisite cross-host status:
exact `395708afb5a4a342696a87beabe9a6b25b2dfd1c` qualifies on Linux
with all 70 steps, both profiles **127 / 1,474 / 169,321**. The preceding
checkpoint records its archived receipt and clean source/dependency/Xvfb
evidence.

Tests use actual controls/owned Labels, mode-only Legacy interruption,
changed-first Combo text, direct and nested inactive scalar preservation/
re-show, logical Theme growth, display/text-scale provenance and exact late
public-setter attribution. Adding four controls to the existing generic Field
page adds eight Widgets and no View pair. Scalar-preservation assertions do
not imply that explicit setters preserve presentation resources.

Stack12, Field4, one nested level, root/direct-child256 and seven-View bounds
remain. Expanded/derived/foreign/unknown and depth/node refusal gates remain.
This does not admit complete Selection/Theme/Images pages or full466. Other
families, direct Stack Views, custom behavior and the whole-tree budget remain
OPEN; no speed or retained-memory gain is inferred. C1j scalar-image planning
is separate and is not included in this qualified scope.

**2026-11-01 DD-08 C1h: shared Check/Radio/Switch intrinsic owner closure —
FreeBSD and exact-commit Linux qualified.**
One existing generic engine and its three Prepared wrappers gain intrinsic
measurement and matching Label mode, without changing page admission. The
same durable ownership chain remains; Geometry and live checked/group state
are not replayed. Allocation refusal preserves preparation state and uncertain
settlement cannot retry child/provider cleanup. Nine functional files implement
this closure; a tenth Switch body change corrects only its logical-width comment.

Existing-suite production baseline:
all ten production-only baseline steps pass in Debug/Release before new
tests are added: Label **62 / 30,453**, density **27 / 22,414**, including
four existing Combo isolated executions with expected exit 86. Receipt
`build/tmp/dd08-intrinsic-check-radio-owner-v1/production-baseline-v1/full-result.json`,
SHA-256 `97a8849566679fc793e097bf489d302c916daca42df2df339dabc47f1dedef45`.
Direct and isolated failure qualification:
all **22** focused steps pass across Debug/Release, including the six new
retained/consumed wrapper cases in each profile. Source/dependencies remain
unchanged and owned Xvfb exits zero. Receipt
`build/tmp/dd08-intrinsic-check-radio-owner-v1/focused-v1/full-result.json`,
SHA-256 `4564b823aabcd74fe22809d0d4083d3c4abe73eca1bdcadc223030f4d5ad9191`.
Both profiles pass Label **63 / 31,476** and density **27 / 22,414**.
Full qualification/source evidence:
FreeBSD Debug/Release each pass canonical **127 / 1,474 / 169,328**,
Label **63 / 31,476**, density **27 / 22,414**, and the unchanged heap/CPU
accounting suites. All **70** steps pass: 44 exit-zero steps and 26 isolated
executions with expected exit 86. Source/dependencies remain unchanged and
owned Xvfb exits zero. Receipt
`build/tmp/dd08-intrinsic-check-radio-owner-v1/qualified-v1/full-result.json`,
SHA-256 `452fb1f886b326725db3d5ae17a83f345e5dfe41529ff6e8deae67295ed54ca3`.
Linux at exact commit `395708af` passes all 70 steps, Debug/Release each
**127 / 1,474 / 169,321**. The checkout is clean; source/dependencies remain
unchanged and owned Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-check-radio-owner-v1/linux-full-result.json`,
SHA-256 `908cd92cf0c90e1a120cbb2830265a5ae073b0e64773451f87f470a12eaede63`.
Compiled storage observations:
pre-change Debug compiled Object types are Check_Box **2,176 B**,
Radio_Button **2,328 B**, Switch **2,176 B**; each wrapper Candidate is
**392 B**, measured by the existing readelf/DWARF extractor. Receipt
`build/tmp/dd08-intrinsic-check-radio-owner-v1/compiled-before.json`, SHA-256
`cb70607e37ded7e0bbf214c9223a14e4d8726f67ddd0493d12a23fa59bad5b2d`.
After production rebuild, the same Debug extractor reports unchanged Object
sizes **2,176 / 2,328 / 2,176 B**, with each wrapper Candidate still **392 B**.
Receipt `build/tmp/dd08-intrinsic-check-radio-owner-v1/compiled-after.json`,
SHA-256 `886be712df4e7732c2b093586f438d3b2246bf3548fc41cf2c3076da78355c57`.
No allocator-requested byte, retained-heap or RSS equivalence is inferred.
Independent review:
independent production/direct/isolated-test and final integrated-diff
reviews found no remaining mandatory issue. The exact integrated review
confirmed the approved shared engine, cache stamp and wrapper changes plus
the comment-only Switch correction, with no additional admission or resolver
change. The tests use existing direct-owner and isolated failure mechanisms;
no new lifecycle manager or cleanup retry is introduced.
C1g prerequisite cross-host status:
exact `80fb59e83659b41366832aaf97f67c65c7b20c60` qualifies on Linux
with all 58 steps, both profiles **127 / 1,473 / 168,298**. The preceding
checkpoint records the archived receipt and clean source/dependency/Xvfb
evidence.

New-mode tests require the new internal API; no historical old-production mode
RED is inferred. Compiled type sizes are not allocation-requested bytes, retained
heap, process RSS or a speed result. Display-only logical invariance is distinct
from fixed-Reference text-scale parity; no physical logical-size growth or native
glyph claim is made. No Box/Window/Stack grammar, root256/Field4/Stack12/axis
bound, popup/List pipeline, dependency source or failure framework is broadened.
A subsequent combined four-leaf intrinsic composition integration remains
separate. Other families/direct Stack Views/custom controls/deeper ownership and
full466 remain OPEN; DD-08 and the overall roadmap are not complete.

**2026-10-31 DD-08 C1g: collapsed Combo intrinsic owner closure — FreeBSD and exact-commit Linux qualified.**
Only the existing exact collapsed Combo owner gains intrinsic measurement and
matching owned-Label cache mode. Its one child candidate and release chain
remain; publication preserves Combo/Label Geometry, allocation is refused
without state damage, and uncertain settlement cannot be retried. Enclosing
participation and ancestor-history validation remain separate obligations.
No Box/Window/Stack grammar, popup/List or native input pipeline is changed.

Direct semantic and existing failure-contract evidence: The production-only baseline first passes all six existing focused steps
in both profiles, Label **61 / 30,123** and density **27 / 22,414**, before
the new direct/isolated tests are installed. Source/dependencies and owned Xvfb
cleanup are preserved. Receipt
`build/tmp/dd08-intrinsic-combo-owner-v1/production-baseline-v1/full-result.json`,
SHA-256 `27a86918556279748b07549abbfbd562a3afab7b1d87ffe8a6e5841eea0e221a`.
The first new-test focused run stops at compilation: GNAT rejects allocation
of a procedure-local derived type through the package access type. No new test
runtime executes; source and owned Xvfb cleanup are preserved. Non-acceptance
receipt SHA-256
`6d0aeaf532586124c5f9a271c69ee7993a9e245f03c68b99605bdc52361e938a`.
The test-only derived type is moved to package-body scope, retaining public
initialization/attachment/refusal assertions; no unchecked access or production
change is introduced.
The second focused run builds, then fail-stops at a new test's positive scale-
height witness, receipt SHA-256
`7ab1dc8d1b304cee3fac368eec05762028d1505e0beac44df72afe6c89ec0592`.
Explicit UNIT initialization removes an inherited-scale ambiguity but does not
fix the oracle: the third attempt still fails, receipt
`ce4c5316c6c4b9bcaeb23846e7066c6fe8559071468b562e8d8cba5fafaf3a38`.
Diagnostic receipt
`9f8c5a9ca33f6e5d61ccaa8b10faad39f99a5db0e196d5e14843b0838f0ddd74`
confirms logical height remains 53 with correctly updated scales. The existing
HiDPI contract keeps display-only scaling from enlarging logical metrics;
this is a test-oracle error, not a production defect. The final scale oracle
requires unchanged logical measurement for the display-only change, positive
cache-invalidating Compute and fresh Legacy parity. The subsequent text-scale
phase verifies the exact captured scales, recomputation and Legacy parity with
the fixed-geometry Reference provider; it establishes neither general text-scale
invariance nor native glyph behavior. A separate Theme-padding increase retains
the positive height-growth witness. Production is unchanged.
Final focused-v4 passes all **ten** steps across Debug/Release: Label
**62 / 30,453**, density **27 / 22,414**, plus the retained/consumed Combo
probes in each profile, all four isolated executions with expected exit 86 and
exact markers. Source/dependencies and owned Xvfb cleanup are preserved.
Receipt `build/tmp/dd08-intrinsic-combo-owner-v1/focused-v4/full-result.json`,
SHA-256 `e4f42f8ae254befd85df1324c8a877cd3c6c2b3ef8d3a7fa3b335a05e971812e`.
Temporary diagnostics are absent; the reviewed three production files are
unchanged throughout the fixture/oracle corrections.
Full qualification/source evidence: FreeBSD Debug/Release each pass canonical **127 / 1,473 / 168,305**,
Label **62 / 30,453**, density **27 / 22,414**, and the unchanged heap-boundary/
CPU accounting suites. All **58** campaign steps pass: 44 exit-zero steps and
14 isolated executions with expected exit 86 (ten About and four Combo probes).
Source/dependencies and owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-intrinsic-combo-owner-v1/qualified-v1/full-result.json`, SHA-256
`67dc2ad7c2cb2e04d88789b2292e2046b9a0e00475b31900cec1f92c27333233`.
Linux at exact commit `80fb59e8` passes all 58 steps, Debug/Release each
**127 / 1,473 / 168,298**. The checkout is clean; source/dependencies remain
unchanged and owned Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-combo-owner-v1/linux-full-result.json`, SHA-256
`424e37cd314d200b7c159ad586c3914f026ceb79d5a38eb693095cb0774b6b04`.
The preceding C1f census
remains the latest full-Demo tree evidence; no new C1g full-Demo acceptance is
claimed.
Compiled storage observations: the pre-change Debug compiled types report Combo object **2,272 B** and
Candidate **392 B**, using the installed object/debug information. Receipt
`build/tmp/dd08-intrinsic-combo-owner-v1/compiled-before.json`, SHA-256
`5a8839a7eb37d2cee6f20e28794b06f1f369277d23cd0742f0f84f6dabe8f67f`.
After the production build, the same Debug readelf extractor reports the
same **2,272 B / 392 B**, despite the scalar mode flags. Receipt
`build/tmp/dd08-intrinsic-combo-owner-v1/compiled-after.json`, SHA-256
`b533f5ef39a91d1b2c50fb6cae5fdd5450ad8175bde034feff43ca69c53e6fea`.
These compiled type-storage observations do not establish allocator usage or
whole-process memory behavior.
Independent review: independent production, direct-test, isolated-failure and exact integrated-
diff reviews found no remaining mandatory issue. The integrated source matches
the reviewed three-file owner change, final direct fixture and existing-mode
fault extension. Derived-type/scale-oracle corrections are test-only; production stayed
unchanged throughout them, and no temporary diagnostic remains.
Retained/consumed probes use the existing storage-contract CLI rather than a
new framework, verify retry/dispose refusal and do not dereference uncertain
provider resources.
C1f prerequisite cross-host status: exact `d048b57d` qualifies on Linux with all 54 steps and both profiles
**127 / 1,472 / 167,968**; the preceding checkpoint records its archived
receipt and clean source/dependency/Xvfb evidence.

New-mode tests require the new internal API; no old-production behavioral
RED was attempted or claimed.
Any baseline executable evidence is described by its actual scope, not promoted
to a mode-transition RED. Compiled type sizes are not allocator-requested bytes,
retained heap, process RSS or a performance result. No new failure framework,
resource owner, dependency source change or item-collection scan is introduced.
Generic admission of this leaf, other intrinsic families, direct Stack Views,
List transactions, deeper ownership and the full466 budget remain separate
OPEN gates. DD-08 and the overall roadmap are not complete.

**2026-10-31 DD-08 C1f: bounded multiple Stack pages and complete Scroll-owner mapping — FreeBSD and exact-commit Linux qualified.**
The sole-Column restriction is removed from the existing Stack grammar, while
all page/family/depth/Field4 and root/direct-child256 limits remain. Existing
non-Menu Box/Stack routes may also contain multiple bounded non-scroll Columns;
external View admission still requires its original known enclosing route.
The existing Layouts-mode Viewport content Column/Stack route also permits
multiple generic Columns, with the same outer View owner and no page pairs.
Within the Menu/sidebar shell, a fresh bounded borrowed plan maps sidebar then
all known page Views in Stack order onto the existing seven durable Window
slots. Every actual external page receives the guard proof; generic non-scroll
pages short-circuit before any Field ancestry query under the axis guard.

Construction-only Basics extraction baseline: all four old-fixture baseline steps pass in both profiles before multipage
production is applied. Source/dependencies and owned Xvfb cleanup are preserved.
Receipt `build/tmp/dd08-multipage-stack-scroll-v1/builders-baseline-v1/full-result.json`,
SHA-256 `3757e4735ff237f91a5ef79473b80c8ec902aec6029d3b2cf15b5bceed7733d7`.
Normal construction sequence and delayed log attachment are unchanged; only
the two extracted helper calls now fail-stop on partial-construction exceptions
instead of attempting old outer cleanup with uncertain output copyback. This
approved test failure policy is not a new product recovery mechanism.
Discriminating admission RED and focused qualification: after a passing Debug build, the old-production Window run reaches the
intended admission failure and fail-stops with exit 87: `Multiple real pages
share one original Window Prepared transaction`. The prior actual census
assertions pass for Progress49, Basics20, generic Field2 and three Viewports.
Source/dependencies and owned Xvfb cleanup are preserved. Receipt
`build/tmp/dd08-multipage-stack-scroll-v1/red-window-v1/full-result.json`,
SHA-256 `6ade9fc7505b6872f157989d8ca3443602cbb23f226105f4e5b27cd826d9a603`.
The separate non-Menu baseline also passes its build, then the first direct
non-Menu two-Column case fail-stops with exit 87 at its whole-root/new-node
scalar oracle. Receipt SHA-256
`4d70ac0e1e8b0dd77412d8400252378dfecf84127c4d3e21df3284f2aa38ca21`.
The wrapped Layouts View case is not reached in that old-code run, so no
wrapped-route RED is claimed. Combined intended-RED validation SHA-256
`78df2c0004643887a735fa494249b4d1be72fa92dcc96b7e4db5126c6403e06a`.
Focused-v1 passes all six steps in both profiles: Label
**61 / 30,123**, density **27 / 22,414**, receipt SHA-256
`44af9047003c83cace7baf180a5b6871d35d757a9911c3dfb54ad00523b11ac8`.
Source/dependencies and owned Xvfb cleanup are preserved. Tests are unchanged
from the intended RED runs. The actual three-pair, nested seven/eight capacity,
non-Menu and wrapped Layouts routes pass. Existing failure contracts are
reused; no new nested partial-create fault injection is claimed.
Full qualification/source/census evidence: FreeBSD Debug/Release each pass canonical **127 / 1,472 / 167,975**,
Label **61 / 30,123**, density **27 / 22,414**, and the unchanged heap-boundary/CPU
accounting suites. All **54** steps pass: 44 exit-zero steps and ten isolated
About probes with expected exit 86. Source is unchanged and owned Xvfb exits
zero. Receipt `build/tmp/dd08-multipage-stack-scroll-v1/qualified-v1/full-result.json`,
SHA-256 `93a04ddf41b5ca51cd68cf692fca3f6b76d84dd3ab824e3488b32f1a94214c90`.
Linux at exact commit `d048b57d` passes all 54 steps, Debug/Release each
**127 / 1,472 / 167,968**. Clean SHA, source including Demo, dependencies and
owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-multipage-stack-scroll-v1/linux-full-result.json`, SHA-256
`f4be02ddcabd67c8f8f7c7e4c08f1e44431202f4d2e8af2c6378541b654a20f5`.
The existing Demo census audit also passes both profiles with source unchanged:
466 Widgets = 101 shell + 365 page nodes, 12 pages, seven Viewports / 14 axes,
maximum depth nine and direct arity 30; each rejects all seven invalid inputs.
Canonical/raw-tree SHA-256 remains
`eb9166393c6fd9071f2b78dd233655fc0d0985600ccaff3c8c13ea2dbde1dcee`.
Receipt `build/tmp/dd08-multipage-stack-scroll-v1/demo-audit-v1/result.json`,
SHA-256 `25811620ef60fa361c2fa1c98775a556f6b6e7deea3bf865e628ff9e0e7e9e97`.
This is census/source-preservation evidence, not full-Demo Prepared or native
visual acceptance.
Independent review and existing-route coverage: independent source/test and exact integrated-diff reviews found no remaining
mandatory issue. Review corrected initial overbroad shell recognition so the
existing ordinary Menu/content route remains admitted; its maintained Label
pipeline exercises positive warm reuse. Separate direct non-Menu and wrapped
Layouts Stack routes pass without adding page View owners. The generic Field
page beside real Scroll pages exercises nonexternal guard short-circuiting.
The new tests retain exact RED-to-GREEN source identity. Existing retained/
consumed-release and quarantine gates are reused; no new nested partial-create
fault injection, allocator-failure coverage or rollback guarantee is claimed.
C1e prerequisite cross-host status: exact `2c765831` qualifies on Linux with all 54 steps, both profiles
**127 / 1,471 / 155,382**; the preceding checkpoint records its archived
receipt and preserved source/dependency/Xvfb evidence.

The tests distinguish selected/hidden real page pairs from Progress's manual
Context, and pair capacity from actual node/Stack limits. ABA restores semantic
axis values but not revision history: no-commit checks use the exact post-ABA
snapshot rather than claiming equality with the earlier revision.
No capacity increase, owner manager, layout solver, dependency source edit or
new failure-recovery framework is introduced. Full466 remains OPEN because
unsupported page families/direct Stack Viewports/depth and global budget still
require separate evidence. No broad speed or retained-memory gain is claimed.

**2026-10-31 DD-08 C1e: bounded non-scroll Stack Column composition — FreeBSD and exact-commit Linux qualified.**
The existing sole Column page now uses a reusable closed leaf grammar and one
nested Row/Column level instead of non-scroll ordinal templates. Its candidate
and selected/intrinsic cache paths agree. Field-owned ancestry readiness
refuses unsupported depth before candidate work, independently of local slot
participation; candidate mode checks remain unchanged. Full current-tree
metadata/parent authority still precedes every logical shape read under the
same original root LCBS. Known external Scroll pages and their original
Window owners remain separate, unchanged branches.

Construction-only shell baseline: the extracted fixture passes all four baseline steps on the old
fixture in both profiles, before generic tests or production changes. Source/
dependencies and owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-generic-stack-page-v1/shell-baseline-v1/full-result.json`,
SHA-256 `513dcae2dde8c3db255ff60d3773cbe1480aeb76d0728172df1e9a4e67608204`.
Scoped tests-only RED and corrected focused evidence: after a passing Debug build, the tests-only density run fail-stops with exit
87 at `Non-template sole Column page admits the actual original Window`.
Source/dependencies and owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-generic-stack-page-v1/red-v1/full-result.json`, SHA-256
`d79260758d4df272a9360171ec2f448452f52aa449d8369d1e6e0c26bbae347e`;
validation `14d0f1b27096814ac29b0195ca6e1e4e7b72cd31bd3c49cab3272c215377f96a`.
The new generic regression remains unchanged for corrected qualification;
the entire density file is not claimed byte-identical because two older negative
fixtures are reconciled below.
The first corrected focused attempt stopped at compilation with zero successful
steps: GNAT warnings-as-errors rejected a redundant `Unreferenced` pragma on
an output actual. Only that pragma was removed, with no behavior change;
source and owned Xvfb cleanup were preserved. Non-acceptance receipt SHA-256
`ad5395eca28d4da5bcaf8044e6e4767572670379016895aeec6a08cb9a1f4e93`.
The next attempt passed build and Label tests, then stopped at an obsolete
negative density fixture: a hidden empty Row is now explicitly valid grammar.
Receipt SHA-256
`0a3598461ffa9e256375b18d825d3b6688870e20ea0b74fab0aa49752dc64c78`
(source and owned Xvfb cleanup preserved). The fixture now inserts a Column
below that Row, exceeding the unchanged one-nested-Box-level limit; original
zero-provider, unchanged-output and recovery assertions remain. Production
was unchanged by this independently reviewed test reconciliation.
A further existing ordinal negative (four Buttons in the Framework nested
Row) also became valid under the generic grammar. Its preserved failed receipt
is `ac9de3518a0d7d07bc0426f4d274f6f629d155d83a6b3ae019bfa43cfea6a0b7`:
build and Label passed, density exited 1, source and owned Xvfb were preserved.
That added fourth Button is replaced by an unsupported Expander, keeping
the original refusal/counter/unchanged-output/recovery assertions. Both
existing negative adaptations were independently reviewed; the new generic
regression is unchanged and no production alteration was required.
Corrected focused-v4 passes all six steps in both profiles, Label
**61 / 30,099** and density **26 / 9,852**, with source/dependencies and owned
Xvfb cleanup preserved. Receipt SHA-256
`337268f8142d5eb7d61f3c0d918b6de20a7451fabf1347c752c7945e9fc766d2`.
Full qualification and source preservation: FreeBSD Debug/Release each pass canonical **127 / 1,471 / 155,389**,
Label **61 / 30,099**, density **26 / 9,852**, and heap-boundary/CPU accounting
suites of 15 tests each. All **54** campaign steps pass: 44 exit-zero steps
and ten isolated About probes with expected exit 86. Source including Demo,
dependencies and owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-generic-stack-page-v1/qualified-v1/full-result.json`, SHA-256
`0958ee55c5d35a6f7fd17130738e4dedf4978679ed1ba814860133eea8617953`.
Linux at exact commit `2c765831` passes all 54 steps, Debug/Release each
**127 / 1,471 / 155,382**. Clean SHA, source including Demo, dependencies and
owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-generic-stack-page-v1/linux-full-result.json`, SHA-256
`2948ecfe3eb54ff6b97801c7123e25fbf27bede4a1b69a786598fee4b8decefc`.
Independent review: production, shell/test and integrated-diff reviews found no
remaining mandatory issue. Source review caught and corrected the selected
Stack cache's obsolete ordinal nesting permission before integration. The
final integration differs from the reviewed production only by the described
old-negative test reconciliations; no further production behavior change.
Multiple-page Scroll-owner enumeration remains a separate reviewed plan,
not part of this qualified unit.
C1d prerequisite cross-host status: exact `3f65d3cd` qualifies on Linux with all 54 steps and both profiles
**127 / 1,470 / 148,482**; the preceding checkpoint records its archived
receipt and preserved source/dependency/Xvfb evidence.

The prior fresh actual Demo census is unchanged evidence of 466 Widgets, not
acceptance of that graph. Stack2–12, sole Column, one nested level, Field4,
root/direct-child256 and existing axis capacity remain unchanged. Multiple
real page Scroll-owner enumeration is a separate future gate, not inferred
from this non-scroll grammar. Unsupported families, direct Stack Viewports,
full466 and DD-08 remain OPEN. No new owner/manager, dependency source change,
retained-memory improvement or speed gain is claimed.

**2026-10-31 DD-08 C1d: existing intrinsic Box owner closure — FreeBSD and exact-commit Linux qualified.**
The existing Box owner now applies descendant participation consistently in
ordinary/intrinsic modes, while only an intrinsic page root is force-measured.
Matching intrinsic leaf caches replace ordinal assumptions; explicit Legacy
Label measure invalidates enclosing warm reuse even without changing the
Label's input revision. Manual Bar measurement needs no fake axis guard;
actual external View bridges retain their original Window transaction.
The [layout contract](../architecture/layout-model.md#62-arrangement-hook) owns
the distinction between mode capability and unchanged shape admission.

The tests-only actual hidden Progress Window RED reproduced the intended
Label-mode failure: density case6, **341 assertions / 340 passed**, then
exit 1 at "Known hidden page must restage a Label whose intrinsic mode was
cleared by Legacy". Source/dependencies and owned Xvfb cleanup were preserved.
This is an original-Window cache invalidation witness, not generic page
admission. Exact receipt/validation: SHA-256
`e590a992fc23ea2d362001bfd0b8cd331df34672eaf1ae9a0f11521a5e65ca24`;
the tests-only run first passed its build. RED validation SHA-256
`62634aa73e8531acf0eaa99a56689e5132c526825ffe760d0cea897759241342`.
Separate direct-owner baseline results: after a passing build, the first mixed fixture
failed stop with exit 87 and `Guiyom.Text_Field.Prepared: intrinsic visibility
unsupported`, receipt SHA-256
`04f428681be812fb885d7b0b8e0369fb409fe9fe0dfa6e0111348fe51c6dc9b9`.
It did not reach the standalone manual-Bar fixture; no old-code manual-Bar
RED is claimed. Source/dependencies and owned Xvfb cleanup were preserved.
Final focused/full qualification: both profiles pass all six focused steps, Label **61 / 30,099** and
density **25 / 2,952**, receipt SHA-256
`e52cde5fbe3d89f19e8f48650c2c74c25a4065d0470d12d0743673d384c52daf`.
The final FreeBSD campaign passes all **54** steps: 44 exit-zero steps and ten
isolated About probes with expected exit 86. Debug/Release each pass canonical
**127 / 1,470 / 148,489**, the same focused suite totals, and heap-boundary/CPU
accounting suites of 15 tests each. Source, including tracked Demo sources,
and dependencies are preserved; owned Xvfb exits zero. Archived
`build/tmp/dd08-intrinsic-box-owner-v1/qualified-v1/full-result.json`, SHA-256
`857993c7d110197f0e5d51e062b77132125fd0de95ea28d8be6753a215c54443`.
Linux at exact commit `3f65d3cd` passes all 54 steps, Debug/Release each
**127 / 1,470 / 148,482**. Clean SHA, source including Demo, dependencies and
owned Xvfb cleanup are preserved. Archived
`build/tmp/dd08-intrinsic-box-owner-v1/linux-full-result.json`, SHA-256
`82f86a0452dcb503ac79022383d0e99080277ac0b141a3426ab52beb32f887b7`.

Direct-owner fixtures cover the closed six-leaf subset and one nested
Row/Column, inactive descendant preservation, Field's actual four-ancestor
boundary and a standalone manual Bar. They do not admit arbitrary Window
pages. The existing actual hidden Progress Window independently tests Legacy
Label-mode interruption and fresh recovery with its real root/axis owners.
Independent review/source/census evidence: independent production/test and integrated-diff reviews found no mandatory
issue. Only the existing Box owner contracts are broadened; the additional
tracked Demo source manifest is preservation evidence, not full-Demo admission
or native-frame acceptance. The existing Demo audit also passes both profiles with the unchanged canonical
raw-tree hash `eb9166393c6fd9071f2b78dd233655fc0d0985600ccaff3c8c13ea2dbde1dcee`:
466 Widgets (101 shell / 365 page), 12 pages, seven Viewports / 14 axes,
maximum depth nine, maximum direct arity 30 and all seven negative guards.
Receipt `build/tmp/dd08-intrinsic-box-owner-v1/demo-audit-v1/result.json`,
SHA-256 `5dfddb1b8486c8dc7f33bb12bb51a791dee4237b8a51c41b949eede3a6e00f9d`.
This is fresh census evidence only, not full-Demo Prepared or visual acceptance.
C1c prerequisite cross-host status: exact `ff3db7ea`, all 54 steps pass; both profiles
**127 / 1,468 / 145,446**. The preceding checkpoint records the archived
receipt and clean source/dependency/Xvfb evidence.

Window/Stack logical grammar, sole Column, Stack2–12, nested depth, Field4 and
both 256 limits remain unchanged. No new owner, manager, provider API or
Nimf/Clair/Cim source change. No speed, retained-memory or native-frame gain is
inferred. Next is separately reviewed bounded composition/admission based on
fresh actual Demo census; full466 and DD-08 remain OPEN.

**2026-10-31 DD-08 C1c: ordinary inactive Box child slots — FreeBSD and exact-commit Linux qualified.**
Inactive ordinary slots retain their direct Widget/witness, but create no child
Candidate or borrowed external-owner flags. All later stages and warm reuse
skip child work, preserving existing scalar, presentation and cache state as
Legacy Box does. Exact child authority precedes logical capture reads; the
complete current-tree preflight still validates hidden descendants. The
[layout contract](../architecture/layout-model.md#62-arrangement-hook) scopes
this to slots, not a directly Window-owned hidden Box's own cache. Admission,
intrinsic Stack mode, Field4 and both 256 limits are unchanged.

The coherent Reference Window fixture first seeds nonzero Field presentation,
editor/preedit state and nested Row/control/Label state, then hides the slots.
Tests cover preserved inactive state, zero-provider warm reuse, supported deep
mutation/replacement, active sibling changes, Theme/text-scale and re-show
Legacy parity; current unknown/foreign hidden graphs still refuse whole root.
The pre-fix tests-only run reproduced the intended Field snapshot-preservation
failure after two passing steps, then fail-stopped with exit 87. Owned Xvfb
exited zero and source was preserved; this RED is not qualification. Receipt
SHA-256 `c4df42ce83179374ba241d22e1aa2b216d9be8951f4d67818ba40bfa850ffc24`,
validated by `1c96d643bb1796cbc84c59fda9a0fea4e303fed0d5850711cf6a2c5aaf4a44df`.
Corrected focused-v3 passes all six steps in both profiles: Label
**59 / 27,069**, density **25 / 2,946**, receipt SHA-256
`0b42239b1b839d13599d897f59274f3c16025e211e459ec0cc5ef40bd62a8b06`.
Full qualification: FreeBSD Debug/Release each pass canonical **127 / 1,468 / 145,453**,
Label **59 / 27,069**, density **25 / 2,946**, and heap-boundary/CPU
accounting suites of 15 tests each. All **54** steps pass: 44 exit-zero
steps and ten isolated About probes with expected exit 86. Source/dependencies
are preserved and owned Xvfb exits zero. Archived
`build/tmp/dd08-inactive-box-slots-v1/qualified-v1/full-result.json`, SHA-256
`22849791516dbc86282407330f0b7e5a4b2ba45ed8512891ad270f24d3f5d1a6`.
Linux at exact commit `ff3db7ea` passes all 54 steps, Debug/Release each
**127 / 1,468 / 145,446**; clean SHA, source/dependencies and owned Xvfb
cleanup are preserved. Archived
`build/tmp/dd08-inactive-box-slots-v1/linux-full-result.json`, SHA-256
`309cdeea7e39a685603ff9427e21a1fd589362a835e81e5a8a540f690113496d`.
Existing-test contract reconciliation: the new density regression is byte-identical
between the intended RED and GREEN. Existing Label-suite tests were deliberately
updated, so the entire test source is not claimed identical. The injected
public hidden-Field setter preserves its old Legacy mode and may eagerly call
its Legacy layout under LCBS. Only that exact setter is separately attributed,
with the observer installed and exception-safe scope; its recursive Compute
callbacks do not advance Prepared injection phases. Phase1 Row/Column each
reports five callbacks and 25 per-node lock witnesses; Form-Row/Form-Column
reports five and 30. Direct Window/Form report zero because their existing
hidden-owner Prepared publication remains. Later Box phases report zero because
the preceding Show_Hidden recovery installed Prepared mode that rehiding preserves.
All original stale-root, unchanged-output, lifetime and live-resource assertions
remain. This is not a global provider-outside-LCBS claim.

Only the four Box-owned inactive Image routes change scalar-cache expectations:
private scalars not consumed by any candidate may leave the active root current
without refreshing the child cache. Tests seed visible state, preserve hidden
Measure/Geometry and old child cache with zero-provider warm reuse, then require fresh cache capture
and Legacy parity on re-show. Only the four hidden private-scalar mutations
permit active publication; active/direct Window/Form Image cases, layout/
visibility invalidation and other whole-root vetoes remain unchanged.

Preserved non-acceptance receipts each record one successful build followed by
Label exit 1, source preservation and owned Xvfb exit zero: focused-v1
`2a67b792fdeec9174fe37ad4cf3906ff79fdefaedd7d311611bbd1448b51f75a`,
temporary diagnostic
`7a090e592c1ce97cf1d1d95b324d540c8579fa3101892b2ea97824be8ad375ec`
(the unchanged atomicity/resource checks passed; only setter lock attribution
differed), and focused-v2
`12bbf19d3534d817bb3668c27155e8e97d18b8fa8cf728bf8d2afd200a4164fe`
(the old inactive Image cache-refresh expectation). Temporary diagnostics were
removed before corrected qualification; production participation code remained unchanged throughout these test corrections.
Independent review/frozen-source evidence: independent production/test reviews found no
mandatory issue. Production participation code remained unchanged after the
reviewed two-file Box patch; the intended density regression stayed identical
through RED/GREEN, while existing Label-suite contracts were reconciled as
described above. The frozen campaign manifest covered src/tests/tools/docs
and root project files; these fixtures do not qualify the full Demo.
Authority prerequisite cross-host status: exact `0014a287` is qualified on FreeBSD/Linux,
all 54 steps; Linux Debug/Release each **127 / 1,467 / 145,047**. The preceding
checkpoint below records its archived receipt. This does not qualify C1c.
No heap, CPU or native-frame gain is inferred; preserving an old snapshot can
retain more resources than the old eviction. Full 466-node support and DD-08
remain OPEN. Next is the separately reviewed intrinsic Box closure, conditional
on this unit's qualification; it does not yet authorize generic pages.

**2026-10-31 DD-08: authority-first bounded root admission — FreeBSD/Linux qualified.**
Window now proves the complete current descendant tree before any logical
shape/Scroll/page discovery, closing earlier borrowed-child reads in menu and
Progress predicates. The same original LCBS, existing metadata primitive,
root-excluded 256-node budget and independent direct capacity remain; a fixed
borrowed worklist introduces no new retained owner or admitted shape.
[Layout §6.2](../architecture/layout-model.md#62-arrangement-hook) owns the
contract. Static source review proves read order; foreign-boundary tests prove
eventual refusal, not a historical race/RED reproduction.

Focused six-step qualification passes both profiles: Label **59 / 26,781**,
density **24 / 2,835**, receipt SHA-256
`38fc6dcdee97bb0be94250fd4ecb3f587ddea2775f1bf946a74d22f1d71052c8`.
Cases preserve cold/warm foreign Menu/Progress/deep-hidden/owned-Label state,
zero-provider refusal, empty root and exact 256 versus 257 descendants.
Tests-only baseline-v1 stopped at a warning-as-error build before tests/CPU;
receipt `a34d63407249ac2aeca0f709ff75e23eaa6d48b814480e659182f07ca87f471d`
is retained as non-acceptance. Removing only an unused final owner-null
assignment preserved fail-stop cleanup. Baseline-v2 passes eight steps with
identical test fixtures and CPU CLI, receipt SHA-256
`438efa69796bba8bb76a09440d9b13a676197271708c1bf6ff0fd44bcea92e79`.
The after source changes only Window_Impl. The initial controlled-iterator
implementation also passed all 54 functional steps (receipt SHA-256
`98108a9887506ddb7dc07c230844bd58a0db3bb98c641432c7208a1d912279b0`),
but median root256 caller CPU increased 30.23% Debug / 33.07% Release.
The final indexed Element-copy traversal removes that added iterator mechanism
without weakening authority or capacity checks; earlier evidence is retained.
Final indexed FreeBSD qualification passes all **54** steps: 44 exit-zero
steps and ten isolated About probes with expected exit 86. Debug/Release each
pass canonical **127 / 1,467 / 145,054**, Label **59 / 26,781**, density
**24 / 2,835**, and heap-boundary/CPU accounting suites of 15 tests each.
Source/dependencies are preserved and owned Xvfb exits zero. Archived
`build/tmp/dd08-authority-first-v1/qualified-v2/full-result.json`, SHA-256
`0e656c053d3b7da26e24f695266ca57f7b40c1a98dcbbd9a6e44ee284d6fe601`.
CPU comparison: three same-fixture trials/profile, unchanged CLI and only
Window_Impl changed. Each fixture uses 128 iterations. Median caller-task CPU
nanoseconds, baseline → indexed:

| Fixture | Debug | Release |
| --- | --- | --- |
| root256 | 50,477,687 → 50,797,209 (+0.63%) | 33,162,713 → 32,366,724 (−2.40%) |
| root2 | 1,544,540 → 1,692,247 (+9.56%) | 1,153,392 → 1,189,951 (+3.17%) |
| 257-node refusal | 577,288 → 609,969 (+5.66%) | 482,038 → 468,472 (−2.81%) |

Resource/admission states match. The remaining small-root cost is explicit;
these samples are not a general speedup or whole-process CPU claim. Archived
`build/tmp/dd08-authority-first-v1/qualified-v2-cpu-comparison.json`, SHA-256
`b6c69f84dab72ed8a959780bcf4b6b38eadb1d9abce79bfb688999e7a29c977e`.

Compiled-storage evidence: Debug DWARF reports 16-byte Pending_Node and a
256-entry array, **4,096 bytes of local array payload**. Own entry stack
displacement is **4,296 bytes Debug / 4,248 bytes Release**, including saved
registers but excluding return addresses/callees. Release's helper is not
inlined; no Release DWARF payload claim is made. These measurements do not assert absence of compiler-generated cleanup;
no newly retained Widget/provider resource is introduced. These are not
cumulative call-chain, RSS or retained-heap measurements. The source-linked
`build/tmp/dd08-authority-first-v1/compiled-storage-sealed.json`, SHA-256
`c361cb7780473bfe6216b362a26fb2311ace6b2e9216ea9b53947d3a714efc91`,
links final indexed source `316117c4`, the full receipt, unchanged post-run
objects and `compiled-storage-v3` raw evidence; v2 belongs to the earlier
iterator source and is not reused as final-source evidence.
Independent review and frozen-source evidence: independent production/test review
found no mandatory issue. Baseline/after manifests isolate the single Window
source change with byte-identical tests; bounded traversal retains all current
shape, root-publication, axis-order and uncertain-owner quarantine gates.
Linux exact `0014a287` passes all 54 steps, Debug/Release each
**127 / 1,467 / 145,047**, preserving clean same-SHA source/dependencies and
owned Xvfb exit zero. Archived
`build/tmp/dd08-authority-first-v1/linux-full-result.json`, SHA-256
`586305e94cf39c153348ec31fd9d780d5ea1aa3c02e9d85f8ad83e35552e9b90`.
This qualifies authority-first admission, not the subsequent C1c source.

**Previous resume (superseded by C1c):** Qualify the exact authority commit on Linux, then the
reviewed ordinary Box inactive-slot preservation unit before intrinsic Box
closure and generic composition. Those later changes are not included here.
Full 466-node support and DD-08 remain OPEN; no Nimf, Clair or Cim source change.

**2026-10-31 DD-08 C1b: bounded Field intrinsic visibility — FreeBSD/Linux qualified.**
Field intrinsic capture/current now reuse the exact-root private visibility
proof and the existing four-intermediate-ancestor bound. Locally visible
Fields beneath a hidden ancestor can participate even when the immediate
parent is visible. Fully visible, locally hidden, foreign-boundary and
five-ancestor cases refuse; the boundary's own hidden state is insufficient.
Ordinary Field behavior, storage, shape admission and both 256 limits remain
unchanged. [Layout §6.2](../architecture/layout-model.md#62-arrangement-hook)
owns the contract; current visibility is not ancestor-ABA history.

Direct tests exercise depths 1/2/4 and refuse 5, recheck a captured hidden-to-
visible transition before publication, and prove positive shaping followed by
zero-work warm reuse. Intrinsic snapshots own no Geometry/range capacity even
with 4,097 provider boxes; seeded Geometry, caret/editor and preedit state are
preserved. Theme change and genuine foreign-boundary refusal are also covered.
Focused-v1 compiled but the test failed with exit 87: its Legacy cursor getter
itself calls provider extents/ranges under LCBS. The test-only correction uses
range count 1 for both explicit Legacy queries and separately attributes exactly
the post-query calls; all Prepared work, cache checks and draw remain observed.
The failed receipt remains non-acceptance. Focused-v2 passes all six steps,
Label **59 / 26,781**, density **23 / 2,728**, receipt SHA-256
`1499c375d45b04dcc913d29e3444868c7087782bc50b6c770560c7f2cde2a6ca`.
Final qualification and receipts: FreeBSD Debug/Release each pass canonical **127 / 1,466 / 144,947**,
Label **59 / 26,781**, density **23 / 2,728**, and heap-boundary/CPU
accounting suites of 15 tests each. All **54** steps pass: 44 exit-zero
steps and ten isolated About probes with expected exit 86. Source/dependencies
are preserved and owned Xvfb exits zero. Receipt:
`build/tmp/dd08-field-ancestor-scope-v1/qualified-v1/full-result.json`, SHA-256
`effcd2c486b86d10d1603eaa13490960bcf82da2d47a976b7a87d4b17eeffd3c`.
The preserved focused-v1 receipt, SHA-256
`ad86f8c8d98934be63afa78c4231436b2299ba6fc720468cca930c4f28446256`,
records one successful build followed by the observer false-positive exit 87;
it is not qualification. Corrected focused-v2 passes six steps; its exact receipt is recorded in
the DD checkpoint.
Independent review/source preservation: independent production/test and document reviews found no mandatory issue.
The explicit post-Legacy-cursor observer reports seven operations each at
depths 1/2/4 and zero at refused depth 5; all observed Prepared work reports
zero provider calls under the original root LCBS. This is scoped attribution,
not a global claim about Legacy cursor queries. The next authority-first
root preflight must precede shape discovery and retain the root-excluded
256-node budget; it is not implemented by this unit. No Clair/Cim/Nimf API
change is required by this Field contract.
Linux exact `22408cbe` passes all 54 steps, Debug/Release each
**127 / 1,466 / 144,940**, with clean same-SHA source/dependencies preserved.
Archived `build/tmp/dd08-field-ancestor-scope-v1/linux-full-result.json`, SHA-256
`1662f04c80f0dec255359c13f6964f0d7f4624ddabf038c7ca12f0401b337375`.
This qualifies C1b, not the subsequent authority-first source. No heap, CPU, native-frame
or full-Window admission improvement is claimed by these direct-owner tests.

**Previous resume (superseded above):** Qualify C1b on Linux, then establish authority-first
bounded root preflight before normalizing inactive Box participation and
extending generic composition. That prerequisite is planned, not implemented
by C1b. Full 466-node support and DD-08 remain OPEN. No Nimf, Clair, Cim or
third-party source change is part of this unit.

**2026-10-31 DD-08 C1a: leaf-owned intrinsic cache closure — FreeBSD/Linux qualified.**
Button now owns intrinsic validity and its owned Label freshness; Hyperlink
queries the matching Label cache mode. Button/Hyperlink/Scroll_Bar allocation
refusal occurs before candidate-state mutation. Hidden Box/Stack reuse those
owner caches, replacing Box's duplicate eleven-slot Button-label array.
[Layout §6.2](../architecture/layout-model.md#62-arrangement-hook) owns the contract.
Current shape admission, local-child participation, Field's four-ancestor scope,
both 256 limits and all-axis publication remain unchanged. This is not generic
composition, simultaneous real pages or full 466-node Demo support.

Direct owner tests distinguish positive intrinsic participation from warm
zero-work reuse, preserve seeded Geometry, exercise mode/Theme/scale/owned-Label
changes, repeated allocation refusal, reparent ABA and genuine foreign Label
boundary refusal. Foreign-boundary tests prove rejection/state preservation,
not a discriminating RED for pre-read authority; that ordering has structural
source proof. Explicit structural factory rebinding is counted separately;
no global Provider-outside-LCBS claim includes those Legacy operations.
Unknown cleanup fails stop; no ambiguous release retry is introduced.
Qualification: FreeBSD Debug/Release each pass canonical **127 / 1,465 / 144,715**,
Label **58 / 26,549** and density **23 / 2,728**; heap-boundary and CPU
accounting suites each pass 15 tests. All **54** steps pass: 44 ordinary
exit-zero steps and ten isolated About probes with expected exit 86.
Source/dependencies are preserved and owned Xvfb exits zero.
The initial focused-v1 attempt failed before compilation/tests with Xvfb's
"Cannot write display number to fd" startup error and a launcher assertion.
That failed receipt is not C1a acceptance. The failure exposed a single-read
framing defect: deterministic mocked RED proves that split digits/newline can
be accepted too early. Actual host fragmentation was inferred, not captured;
no raw frame bytes were logged. The bounded helper now waits for a complete
ASCII digits-plus-newline frame, at most 32 B, under one 20-second monotonic
deadline, retaining its owned cleanup protocol. Three pure mocked regressions
cover fragmented frames, malformed/EOF data and deadline cleanup, separately
from host validation. The corrected host observer-boundary suite passes 15 tests.
Final focused/full receipts and preserved failure: `build/tmp/dd08-intrinsic-leaf-cache-v1/qualified-v1/full-result.json`,
SHA-256 `029dbc33ff2af9df2468b89b3784a72ac3585953143a9761782f5415e8e47062`.
The six-step focused-v2 receipt passes, SHA-256
`34ae3773b83bb25df89aae9269931711918c967228f5a762e7e4fa5fd0d7aed5`.
Preserved focused-v1 failure SHA-256
`dc2898e63d6a3ef59058c74b7831acfc303c6e09bd3fd879717ebc56c0282594`
contains no executed test steps and Xvfb exit 1. The unit retains
`xvfb-pure-red-green.json` separately as mocked framing evidence.
Inherited About-dialog no-Geometry regression: canonical About coverage includes all 64 optional-content masks (including
the derived Website Hyperlink), and the Label suite registers four initial
prepare-failure cases. The full gate additionally runs five isolated About
probes per profile: retained/consumed × prepare/settle quarantine and child
boundary quarantine. Those ten processes intentionally succeed with exit 86
and the exact INITIAL_ABOUT_*_PASS marker, with failure markers absent; they
are not ordinary exit-zero tests. Their final result is part of the full
qualification above. This does not claim the separate native-height probe
or a repeat of the full Auxiliary SDK qualification.
Independent review and source/cleanup checks: independent production/test and documentation reviews found no remaining
mandatory issue; the current Window/View warm-order audit confirms child
boundary leases precede axis guards. These structural checks complement,
rather than replace, the frozen-source runtime qualification.
Linux exact `fa5928bc` passes all 54 steps, Debug/Release each
**127 / 1,465 / 144,708**, preserving clean same-SHA source/dependencies and
owned Xvfb exit zero. Archived receipt:
`build/tmp/dd08-intrinsic-leaf-cache-v1/linux-full-result.json`, SHA-256
`46cd898ebda62d748426cb65d67e784e734c37116ba4cf91bcd3740ce518b91c`.
This qualifies C1a, not the subsequent C1b source.
No current Widget-size, heap, CPU or native-frame improvement is claimed from
removing duplicate cache storage.

**Previous resume (superseded by C1b):** Qualify the exact C1a commit on Linux, then prove Field
intrinsic effective visibility with its unchanged four-intermediate-ancestor
bound and normalize inactive Box participation before generic composition.
Whole-root/container preflight retains ancestor-ABA authority; a visibility
walk alone is not a revision history. List model-consistency/row-presentation
ownership remains separate. DD-08 and independent acceptance gates stay OPEN.
No Nimf, Clair, Cim or third-party source change is part of this unit.

**2026-10-31 DD-08 C0: actual-arity Box Candidate storage — FreeBSD/Linux qualified.**
The existing limited Box Candidate replaces its fixed child-slot array with
actual-arity storage. Capture APIs, shape admission and both 256 limits remain
unchanged. [Layout §6.2](../architecture/layout-model.md#62-arrangement-hook)
owns stable-reference acquisition, durable ownership, buffer disposal and
uncertain-settlement retry rules; this is not generic composition admission.

**Evidence scope:** the same direct RootEndpoint/flat-Box fixture and observer
run at arities 0/1/30/256 before and after conversion. The maximum is 257
Widgets in that Box subtree, not a 257-node Window admission result. Baseline
slots are inline in the Candidate allocation, not an additional heap buffer.
After conversion, report the exact observed Candidate and vector allocation
leaves separately at capture/prepare/publication/settlement/disposal; neither
Ada designated payload nor summed requested bytes includes allocator overhead.
This is not Window-retained heap, RSS, CPU, native-frame or physical-input
acceptance. No allocator-OOM injection is claimed.

**Qualification:** FreeBSD Debug/Release each **127 / 1,464 / 144,437**; all **44** steps pass.
Same-fixture baseline: `build/tmp/dd08-box-arity-v1/baseline-v3/full-result.json`, SHA-256
`31591e1e5ecd6301c875bf28392fa6cf834aa4af949839e1818b0ecf8607b0e8`;
all 14 baseline steps pass. The same fixture/observer/collector then passes all
14 after-conversion steps in `after-v1/full-result.json`, SHA-256
`6fd683294d8bbd4d1353a6e67a0a2dba8969a8dc9419c164d017e699f899ebb9`.
Only the two Box.Prepared production files differ between those source manifests.
Earlier baseline-v1/v2 failures remain non-acceptance evidence.
Before/after Candidate and vector allocation leaves: both profiles report baseline Candidate designated/requested
**119,160 / 119,160 B**. After conversion, Candidate designated/requested bytes
are **408 / 440 B**; the 32 B difference is the observed controlled-allocation
charge, separate from Massif's estimated allocator overhead. At arities
**0 / 1 / 30 / 256**, vector requested bytes are **0 / 472 / 13,928 / 118,792 B**
and combined Candidate-plus-vector requested bytes are
**440 / 912 / 14,368 / 119,232 B**. Thus maximum arity costs **72 B more**,
not less, than the inline baseline. Slot storage remains live through settlement
and disappears only at disposal; final resource counters return to zero.
Exact immediate allocation origins exclude descendant Label/provider allocations
and zero-byte nodes; no inclusive ancestor totals are added. Validation:
`build/tmp/dd08-box-arity-v1/allocation-validation.json`, SHA-256
`745fbb624a1c1f3652fc62ac348b696e0391f59fe02e956bd3d6b3400307eaf5`.
The thirteen isolated semantic modes must qualify separately from baseline
memory observation: `normal0`, `normal1`, `normal30`, `normal256`,
`reject257`, `partial-capture`, `prepare-failure`, `retained-1/2/3` and
`consumed-1/2/3` via `--dd08-box-storage-contract-probe MODE`.
Each successful isolated mode exits 86; uncertain modes deliberately retain
quarantine and must not run against the old Box settlement implementation.
Whole diagnostic snapshots prove successful/refused repeated settlement does
no release work; ownership metadata, disposal refusal and committed scalars
remain checked. Results: all thirteen modes pass in both profiles as part of
Prepared Label **57 cases / 26,271 assertions**. Partial capture and later
Provider creation failure settle the acquired prefix; retained/consumed
first/middle/last child destruction failures preserve terminal ownership.
Native Debug/Release and full frozen-source receipts: density **23 / 2,728**, twelve heap-observer and fifteen
CPU-observer boundary tests per profile, native/Massif Window, Field Candidate
and Box Candidate probes, three native CPU trials, Demo and SDK/Theme/C ABI
gates all pass. Source/dependency preservation and owned Xvfb exit zero are
recorded by `build/tmp/dd08-box-arity-v1/qualified-v1/full-result.json`, SHA-256
`daf06bf4d27f2d20108667fb4e5952ae27c2ed0cd301f05a7cc50b6da72c871e`.
Linux exact `7af82149` passes all **44** steps; Debug/Release each
**127 / 1,464 / 144,430**, preserving clean same-SHA source/dependencies and
owned Xvfb exit zero. Receipt:
`build/tmp/dd08-box-arity-v1/linux-full-result.json`, SHA-256
`e0cc2fe80767e87133c7d5343d51e3be3ccece3e9d034e2a83ca7761521d70c0`.
This qualifies C0, not the later C1a source.
Independent production/ownership/test/evidence review: passed, including the one-off allocation validator's
exact-origin classifier, phase/snapshot hashes, source-manifest comparison and
settlement/disposal checks. No performance or whole-Window memory result is
inferred from the flat Box allocation measurements.
A successful memory-only baseline does not validate old Box retry semantics.

**Previous resume (superseded by C1a):** Qualify the exact C0 commit on Linux with the 44-step gate.
Then establish reusable intrinsic-only closure in the existing Box/Stack owners
before generalizing supported container composition and Scroll discovery under
the unchanged root budget. Keep List model-consistency/row-presentation
ownership separate; no required Clair/Cim change is identified.
Reusable composition/intrinsic-only closure and missing widget-owner contracts
still precede a measured full-Demo budget decision. Full 466-node Demo, DD-08
and independent DD-01–04/DD-07 acceptance gates remain OPEN. No Nimf, Clair,
Cim or third-party source change is part of C0.

**2026-10-31 DD-08 Unit B: bounded independent Scroll rows — FreeBSD/Linux qualified.**
The original Window can prepare one to seven independent existing Scroll/Bar
root Rows. Discovery, admission, capture, warm all-axis fencing and indexed
publication use the same bounded contract. Nested sidebar/known-page routes
remain limited to two Viewports; both 256 limits and static owner storage are
unchanged. The full 466-node Demo remains unsupported.
[Layout §6.2](../architecture/layout-model.md#62-arrangement-hook) owns the
publication and pre-read exact-boundary authority contract.

Review found and repaired the earlier two-Row helper's pre-read provenance gap.
The proof is structural: exact root identity/generation precedes private reads.
Cold/warm foreign Row, Viewport and Bar fixtures, where recorded below, establish
refusal/state preservation; they are not a discriminating RED demonstration of
the previous read. The last-owner capacity case uses the seventh Viewport's
horizontal axis while retaining its real vertical Bar lease; it is not a
literal last-vertical-axis saturation test.

**Qualification:** FreeBSD Debug/Release each **127 / 1,463 / 144,424**; all **34** steps pass.
Density passes **23 / 2,728** and Prepared Label **56 / 26,258** per profile.
The one/two/three/seven-owner and eight-owner refusal fixtures cover independent
Legacy root/child/axis parity, warm Reference counters, last-owner ABA/capacity,
cold/warm foreign boundaries, wrong Bar lease and seven-owner post-child
quarantine with no retry. Each profile also passes eight heap and fifteen CPU
observer boundary tests, native/Massif Window and Candidate probes, three native
CPU trials, Demo build and SDK/Theme/C ABI gates.
Frozen source and approved dependencies remain unchanged; owned Xvfb exit is
zero. Independent production, ownership, test and documentation reviews passed;
`git diff --check` is clean. The initial compile-only failure is retained under
`build/tmp/dd08-independent-rows-v1/focused-v1`; the corrected focused-v2 passes.
Receipt: `build/tmp/dd08-independent-rows-v1/qualified-v1/full-result.json`, SHA-256 `c9e7f32ad74c34aba60dba5909fb5a3cc7e2987e532c7671b531bba6ce127932`.
Linux exact `65e37484` passes all **34** steps and Debug/Release each
**127 / 1,463 / 144,417**, with clean same-SHA qualification. Receipt:
`build/tmp/dd08-independent-rows-v1/linux-full-result.json`, SHA-256
`31b68dbce5d2d073cddf4b48c01b06511fccbdcf391f9d2abeb0f469bbed20e5`.
This qualifies Unit B, not the later C0 production change.
The preceding Unit A commit `b57e7e1f` is independently qualified on both hosts;
its exact Linux receipt is recorded in its checkpoint below.
The earlier failed compilation receipt remains non-acceptance evidence.
No new timing, heap, native-frame or physical-input result is inferred from
the source change; any measured probe results above qualify only their stated
fixture and frozen source.

**Previous resume (superseded by C0):** Qualify the exact Unit B commit on Linux. Then record direct Box Candidate
0/1/30/256-arity storage with the same baseline fixture before compacting its
fixed child-slot array; retain the 256 capture ceiling and once-only uncertain
settlement ownership. This direct-Candidate evidence is not Window capacity.
Continue reusable candidate composition/intrinsic-only closure and missing
widget-owner contracts before measuring and justifying the full Demo budget.
List still needs Guiyom model-consistency and row-presentation ownership;
no required Clair/Cim change is identified. DD-08 and independent DD-01–04/DD-07
gates remain OPEN. No Nimf, Clair, Cim or third-party source is changed.

**2026-10-31 DD-08 Unit A: owner-index publication — FreeBSD/Linux qualified.**
Window's nested Scroll publisher now uses bounded owner-index arrays and proves
that borrowed stage ranges partition the admitted owners. Exact shape admission
still permits at most two Viewports. Single- versus dual-owner mutation order,
hidden axis no-ops, standalone Pair_Guard and existing quarantine are preserved;
[Layout §6.2](../architecture/layout-model.md#62-arrangement-hook) owns the contract.
No payload, timing or heap improvement is claimed; seven-pair admission is not
part of this refactor, and both 256 bounds remain unchanged.

**Qualification:** FreeBSD Debug/Release each **127 / 1,462 / 144,288**; all **34** steps pass.
Each profile passes density **22 / 2,592**, Prepared Label **56 / 26,258**,
eight heap and fifteen CPU observer boundary tests, native/Massif Window and
Candidate probes, three native CPU trials, Demo and SDK/Theme/C ABI gates.
Frozen source and approved dependencies are unchanged; owned Xvfb exit is zero.
Independent publication/failure review passed; `git diff --check` is clean.
Receipt: `build/tmp/dd08-owner-batch-v1/qualified-v1/full-result.json`, SHA-256 `fbae6fa5894349c13c0ed42f782f08a436e1c55b6be294251a054917c04d3805`.
Linux exact `b57e7e1f` passes all **34** steps and Debug/Release each
**127 / 1,462 / 144,281**, preserving source/dependency checksums and clean SHA;
owned Xvfb exit is zero. Receipt:
`build/tmp/dd08-owner-batch-v1/linux-full-result.json`, SHA-256
`66bc6b2b3de2a57034335507f69bdd47ae3275218832fbb85ba4e608c449437c`. The preceding hidden-page commit `f1470446` has its own
cross-host evidence in the checkpoint below; it does not qualify Unit A.

**Previous resume (superseded by Unit B):** Qualify the exact Unit A commit on Linux. Then Unit B: prove reusable
one-to-seven-pair transactions using the existing supported Row shape, including
stale refusal, last-owner pair capacity refusal and ownership settlement, before generic
composition/hidden closure and missing widget families. Only then measure and
justify the full 466-node Demo budget. List still needs an explicit Guiyom model-consistency and row-presentation
ownership contract; no required Clair/Cim change is identified.
Next-unit review found a pre-existing cold-admission provenance gap: the paired
Row helper reads future siblings before proving their exact root boundary.
Unit B must close that gap before extending the independent-Row gate; this
publication-only refactor does not claim to repair it.
DD-08 and independent DD-01–04/DD-07 gates remain OPEN. No Nimf, Clair, Cim or
third-party source edits are authorized by this unit.

**2026-10-31 DD-08 hidden real Progress page — FreeBSD/Linux qualified.**
The existing menu/sidebar/Stack route now accepts the sole real Progress
Column in either selected or hidden state, alongside Button placeholder pages.
Its eight-child page and thirty visible childless content Labels retain exact
topology. There are still only two Viewport pairs: sidebar and Progress.
This is not simultaneous Basics/Progress admission or the actual 466-node
Demo. Neither 256 bound nor the seven-slot owner capacity is increased.
[Layout](../architecture/layout-model.md#hidden-progressscroll-intrinsic-only-boundary)
owns the effective-visibility, measurement-only and ownership contract.

The original Window owns hidden Viewport/Box resources and preflights original
root and axis witnesses. Hidden intrinsic publication leaves all 49 page
rectangles and both page axes/manual Context unchanged. A bounded private
effective-visibility helper validates retained self, exact LCBS, generation
and ancestor provenance; the existing Field four-ancestor bound is unchanged.
Known-page discovery replaces the Basics-only assumption. Hidden Button-label
witnesses retain eleven slots with checked candidate-only writes and one reset,
rather than expanding per-Box storage to accommodate thirty Labels.

The regression reuses the selected test's exact Progress builder and compares
the enclosing Window with fresh Legacy results in both Skia and coherent
Reference lanes. Both an outer Label and an inner flat-content Label change
before the first hidden preparation, proving measurement publication before
Legacy can supply it. Selected-to-hidden-to-selected transitions preserve
previously nonzero page Geometry and independent Contexts. Reference tests
establish positive participation before warm zero-work assertions and calibrated
late axis, visibility and reparent ABA faults.

Theme/text-scale changes are also applied before Legacy comparison. Positive
Progress metric change and native Skia Label growth are distinct from the
Reference provider's fixed-size text geometry; Reference uses positive Compute
participation, not a fictitious font-size response. Final results for this
extension are recorded below, not inferred from the preceding focused run.

The reparent fault deliberately invokes the existing synchronous Legacy
factory-rebind path. Its Provider callbacks are counted separately only while
the two injected structural transfers execute. Prepared callbacks outside that
exact injection remain subject to the off-LCBS assertion and calibrated
positive Compute count. This is not a global claim that every Provider callback,
including Legacy structural rebinding, runs outside LCBS. Borrowed observers
are cleared before teardown; incomplete structural moves fail-stop rather than
retry uncertain cleanup.

Earlier hidden draft v1/v2 failures and quarantine evidence are preserved as
non-acceptance receipts. They exposed the selected-only Stack publisher guard
and inappropriate indexing of eleven Button-label witness slots by flat Labels.
The corrections validate the known owned page and actual Button candidates;
they do not raise admission or storage bounds. The pre-Theme v5 focused run
passed **22 cases / 2,561 assertions**; it does not qualify the later source.

**Final qualification:**
- Final Theme/text-scale focused run: **22 cases / 2,592 assertions**, PASS.
- FreeBSD Debug and Release: all **34 steps** pass; canonical suites each
  **127 suites / 1,462 cases / 144,288 assertions**, zero failures.
- Each profile passes density **22 / 2,592**, Prepared Label **56 / 26,258**,
  eight heap-observer and fifteen CPU-observer boundary tests, native/Massif
  Window and Candidate probes, three native CPU trials, Demo build and
  SDK/Theme/C ABI gates.
- Frozen source and approved dependency checksums remain unchanged; the owned
  Xvfb settles with exit zero. Independent code, failure-contract, test and
  documentation reviews passed; `git diff --check` is clean.
Receipt: `build/tmp/dd08-hidden-progress-v1/qualified-v1/full-result.json`, SHA-256
`9228e7a208c23a507d1e8f96d12357a8a70f0abfb84f444f2105515179c2b8a4`.
Linux exact `f1470446` passes all **34** steps and canonical Debug/Release
**127 / 1,462 / 144,281** each. Source/dependency checksums remain unchanged,
owned Xvfb exit is zero, and the target remains clean at that SHA.
Receipt: `build/tmp/dd08-hidden-progress-v1/linux-full-result.json`, SHA-256
`72898f81b0d7d48530ca528ef90ca33d7720bdf81a3484c2043ec2389673b377`.

The preceding owner commit `4ea56e94` is independently qualified on both hosts:
Linux all 34 steps and canonical Debug/Release **127 / 1,461 / 144,192** each,
receipt `build/tmp/dd08-scroll-owner-v1/linux-full-result.json`, SHA-256
`8211f272e79c4a41c09efe5eb2b8a2af14c5c6bd1be4cb9f90df05d95388b9c4`.
That result does not qualify this hidden-page source. This unit makes no new
heap, timing, native-frame or physical-input acceptance claim.

**Previous resume (superseded by Unit A):** Qualify this exact hidden-page commit on Linux, then generalize publication
through the existing Window owner indices while preserving current admission.
Prove reusable one-to-seven-pair transactions with the existing supported Row
shape, including whole-root preflight, ordered axis guards, stale refusal and
once-only settlement/quarantine. Only then extend generic composition and
hidden-measurement coverage, and complete the missing widget families before
measuring and justifying the full 466-node Demo budget. List support needs a
Guiyom model-snapshot/binding ownership contract; no required Clair or Cim
change has been identified. Do not edit Nimf, Clair, Cim or third-party sources;
report any concrete dependency-contract gap before proposing such a change.
Before admitting the full actual 466-node Demo, establish complete bounded
owner/discovery/publication support for its simultaneous real pages and
Viewport pairs, with explicit whole-root freshness, hidden measurement and
failure proofs. The present sole-real-Column/two-pair gate is not full-Demo
support. DD-08 and independent DD-01–04/DD-07 acceptance remain OPEN.
No Nimf, Clair or Cim source is changed.

**2026-10-31 DD-08 bounded Window Scroll owners —
FreeBSD/Linux Debug/Release verified; hidden/full Demo remain OPEN.**
One fixed-capacity Window-owned collection replaces the separate first/second
Scroll candidate fields. Capacity follows the existing seven-Viewport Scroll
guard constant. Box stages borrow contiguous first-index/count ranges and
direct Scroll stages borrow one index; neither owns candidate resources.
Current admission/publication still supports at most two Viewports and fails
closed above that count. No third-slot special case or new admission is added.

The owner count is reserved before fallible candidate creation. A partial
capture therefore remains visible to cleanup. Final-allocation corrective
recapture replaces the exact owned slot only after certain old-candidate
settlement/disposal; plans do not retain stale candidate aliases. Plans are
cleared before settlement, and slots/count are cleared only on certain release.
Unknown release retains the existing Window quarantine and is never retried
destructively. The normative contract is in
[Layout](../architecture/layout-model.md#62-arrangement-hook).

This is an ownership-representation change, not a performance or memory-reduction
claim. The historical 7,960 B Window payload belongs to the preceding layout.
Current pinned storage observations: both profiles report **9,072 B** designated
Window payload and **9,104 B**
requested allocation, versus 7,960 B and 7,992 B before. The fixed seven-slot
storage adds **1,112 B per Window** without a separate collection allocation.
For 0/1/64 Fields, whole settled requested heap changes from
351,439 / 356,091 / 646,899 B to 352,551 / 357,203 / 648,011 B.
Warm128 preserves resources and requested heap; the exact Window allocation
leaf is absent after destruction.
Container_Stage retained storage was not separately measured by these
Field-only Window fixtures.
Ada designated payload, requested allocation, vector capacity and RSS remain
distinct. No dynamic seven/eight-slot exhaustion result is claimed; existing
one/two-Viewport paths exercise the unchanged admitted shapes.

**Final qualification:**
All **34** FreeBSD steps pass. Canonical Debug/Release each pass
**127 suites / 1,461 cases / 144,199 assertions**.
Each profile passes Label_Presentation **56 / 26,258**, Default_UI_Density
**21 / 2,503**, native/Massif Window 0/1/64 and direct Candidate probes,
eight heap-boundary and 15 CPU-boundary regressions, three native CPU samples,
and Demo/SDK/Theme/C ABI gates. Existing one/two-Viewport selected/hidden,
stale-input and quarantine regressions pass without changed admission.
Source/dependency artifacts remain frozen and owned Xvfb cleanup succeeds.
Independent owner-index/failure/publication review finds no mandatory blocker.
The first temporary collector rejected the Release compiler clone frame;
its failure is retained. The corrected collector accepts that exact immediate
allocation-site frame under the same controlled-allocation prefix, never an
inclusive ancestor match.
Receipt: `build/tmp/dd08-scroll-owner-v1/validation.json`, SHA-256
`323fad7ad49198306c794bab804e88c704b1ae1862e0598703ed0cb693aabe55`.
Linux exact `4ea56e94` also passes all **34** steps and canonical
Debug/Release **127 / 1,461 / 144,192** each. Clean same-SHA checkout and
source/dependency preservation are verified.
Receipt: `build/tmp/dd08-scroll-owner-v1/linux-full-result.json`, SHA-256
`8211f272e79c4a41c09efe5eb2b8a2af14c5c6bd1be4cb9f90df05d95388b9c4`.

The preceding selected-page commit `c3697d38` has separate Linux evidence:
Linux exact `c3697d38` passes all **34** steps and canonical Debug/Release
**127 / 1,461 / 144,192** each, with clean same-SHA/source/dependency preservation.
Receipt: `build/tmp/dd08-progress-scroll-v1/linux-full-result.json`, SHA-256
`2be560879e82f430ec8198e5b19814b598f3957b479c3b965908fb871dedb2e4`.
Its result cannot qualify this newer
Window_Impl source. The selected 49-node page, direct thirty-Label Viewport,
independent manual Context, coherent Reference observer and Skia scalar-layout
contracts are preserved; no native-frame or physical-input acceptance is implied.

**Previous resume (superseded by the hidden-page checkpoint):** extend the
bounded Window plan for hidden Progress measurement-only publication, with
explicit flat-content measurement witnesses and unchanged hidden Geometry/axes.
Any extension beyond the current two-Viewport publisher needs its own complete
preflight, ownership and failure proof before admission changes. The full
466-node Demo remains a later gate, not an effect of seven-slot storage.
Both 256 bounds and independent DD-01–04/DD-07 acceptance gates remain OPEN.
No Nimf, Clair or Cim source is changed.

**2026-10-31 DD-08 selected 49-node Progress/Scroll page —
FreeBSD/Linux Debug/Release verified; hidden/full Demo remain OPEN.**
The exact visible Demo page can now prepare as the sole child of its original
Window. Its eight-child Column includes the independent manual horizontal Bar
and the final bilateral Viewport/vertical-Bar Row; the Viewport owns a Column
of thirty visible, childless Labels. The same flat content is supported by a
sole directly Window-owned Viewport. No admission budget was increased.

Existing Box/Viewport candidates retain their original resource ownership.
Box passes scalar measurement/constraints/allocation, and Window commits the
selected page under its original LCBS and one ordered two-axis Multi_Guard.
The manual Context remains independent and is never included in that axis
update. Direct Viewport publication retains its existing Pair_Guard route.
The normative bounded contract is in
[Layout](../architecture/layout-model.md#selected-progressscroll-prepared-boundary).

Regression coverage compares all 49 page node measures/rectangles and all three
Context values with fresh Legacy results, including warm reuse, bilateral
offsets, manual midpoint, actual Progress changes, resize and visibility
restoration. Direct-Viewport tests distinguish thirty Labels from 29/31,
hidden and nonleaf variants. Wrong vertical-Bar binding and late stale input
must leave committed scalar state unchanged. Final acceptance for these cases
is recorded below, not inferred from implementation or an earlier checkpoint.

The native Skia-text lane proves scalar layout equivalence and refusal, not
native-frame pixels or physical input. A separate coherent Reference-text
Runtime proves positive Provider participation before asserting warm zero-work
or injecting faults. The existing Label_Presentation Reference graphics/font/
profile implementation is extracted unchanged into a test-only package;
identities, counters and the deliberately non-drawing renderer stub are
preserved. No production dependency or Nimf/Clair/Cim edit is introduced.

Window retains its existing final-allocation corrective recapture. The
Reference test calibrates a complete cold preparation, then injects at its last
Compute and checks the same positive count and off-LCBS execution. The stale
result remains admitted for preparation but reports deferred publication with
layout pending and no committed scalar changes. An earlier fixture observed
Reference counters while using Skia text; its zero counters did not establish
Provider participation or fault injection and are rejected as evidence.
Borrowed observers are cleared before cleanup; failed setup or ambiguous release
does not retry cleanup or unwind live stack-owned providers. Earlier failed
test-driver/probe receipts remain non-acceptance evidence.

**Final qualification:**
All **34** FreeBSD qualification steps pass. Canonical Debug/Release each
pass **127 suites / 1,461 cases / 144,199 assertions**.
Each profile also passes focused Label_Presentation **56 / 26,258** and
Default_UI_Density **21 / 2,503**, eight heap-boundary and 15 CPU-boundary
regressions, native/Massif Window 0/1/64 and direct Candidate observations,
and three native CPU probe runs. No new timing or heap improvement is claimed.
Demo build and SDK/Theme/C ABI gates pass. Frozen source and dependency
artifacts remain unchanged; owned Xvfb cleanup succeeds. Independent combined
production/test/ownership review finds no mandatory blocker.
Receipt: `build/tmp/dd08-progress-scroll-v1/qualified-v1/full-result.json`, SHA-256
`16a8bf0c556ed99cb497330298e1e813ae46b5c541d98b9f532cb95f68bf78ef`.
Linux exact `c3697d38` passes all **34** steps and canonical Debug/Release
**127 / 1,461 / 144,192** each, with clean same-SHA/source/dependency preservation.
Receipt: `build/tmp/dd08-progress-scroll-v1/linux-full-result.json`, SHA-256
`2be560879e82f430ec8198e5b19814b598f3957b479c3b965908fb871dedb2e4`

**Previous resume (superseded):** qualify the selected-page commit on Linux,
then replace the fixed Window Scroll-owner slots with one bounded owner
collection and a matching
borrowed publication plan; do not add an ad hoc third slot. Preserve exact
provenance, once-only settlement and uncertain-release quarantine. Then qualify
hidden Progress measurement-only publication under its original enclosing
ownership before attempting the full 466-node Demo. The selected sole-page
result does not close either gate. Both 256 bounds and independent DD-01–04
reference-form/operator
and DD-07 native consumer acceptance remain unchanged and OPEN.

**2026-10-31 DD-08 compact Field geometry — Debug/Release verified
on FreeBSD and Linux; real Demo transition remains OPEN.**
Visible Field snapshots now retain a value vector of actual range boxes instead
of reserving 4,096 inline boxes. The aggregate 4,096-box limit, hidden
intrinsic-only variant, two-pass draw order and existing snapshot owner remain.
There is no separate allocation owner or publication-time vector copy.
The normative failure/lifetime contract is in
[Layout](../architecture/layout-model.md#62-arrangement-hook).

Both profiles produce the same Reference Provider heap observations:

| Observation | Before | After |
| --- | ---: | ---: |
| Empty visible snapshot Ada payload | 164,640 B | 824 B |
| Its requested allocation | 164,672 B | 856 B |
| 64 Fields: requested snapshot allocations | 10,539,008 B | 54,784 B |
| Actual 64-Field Window fixture: whole requested live heap | 11,131,123 B | 646,899 B |

Empty snapshots allocate no geometry buffer. The selected one-box Candidate
fixture requests a separate 48 B vector buffer, retained by the snapshot and
released at normal teardown. These are pinned requested allocations/designated
payloads, **not RSS, allocator arenas, native renderer/Skia memory or a universal
vector-capacity bound**. Both 128-call warm phases preserve heap and Provider
counts. Window vectors and the Window's 7,960 B payload are unchanged.

A separate Root_Endpoint/constant-Label fixture records 18 direct Candidate
phases. Its 7,088 B Candidate payload requests 7,120 B; initial publication
transfers the snapshot, selected replacement temporarily retains old and new
snapshots, settlement releases the retired snapshot, and disposal releases the
Candidate. Final fixture scope has no attributed Candidate/Field/snapshot/vector
allocation. These are normal-lifecycle observations, not per-Window Candidate
or heap-quarantine measurements. Baseline Python harnesses differ between
profiles, but compiled baseline source inputs match and every run pins its own
source/binary. Published-before-completion means ownership committed, not native
caret delivery or completed settlement.

A new second-range-query failure after one successful append preserves the
old published snapshot, retains private partial geometry and restores resource
baselines through one-shot settlement and fresh retry. Existing retained and
consumed main-layout quarantine cases now start with allocated selected geometry.
Independent review also repaired test-only callback/release/proof-cleanup
exception paths. Snapshot paragraph-release quarantine is structurally reviewed,
not injected heap proof; the provider fault is not allocator Append-OOM injection.

All **32** FreeBSD qualification steps pass: canonical Debug/Release each
**127 suites / 1,459 cases / 144,103 assertions**, focused 56 / 26,258,
eight heap-boundary and 15 CPU-boundary tests, native/Massif Window and Candidate
runs, Demo and SDK/Theme/C ABI gates. Native 256-Field warm caller CPU medians
are 253.066 / 134.529 us per call; no CPU speedup is claimed. Production
libraries export no test observer. Independent production/failure review passed.
Receipt: `build/tmp/dd08-compact-geometry-v1/validation.json`, SHA-256
`9698700f74173bf2535f1878c555ab9a7c8cab46ae5bf0e79a64bd9271d2db06`.
The first temporary driver misclassified a passing CPU-boundary test log;
the second campaign was cancelled for review fixes. Both failed receipts remain;
only `qualified-v3/full-result.json` is final acceptance.

Linux subsequently qualifies exact `f23df1f8`: all 32 steps pass, canonical
Debug/Release each pass **127 suites / 1,459 cases / 144,096 assertions**,
and native/Massif Window/Candidate observations and boundary regressions pass.
Source/dependency preservation and clean exact-SHA sync are verified.
Receipt: `build/tmp/dd08-compact-geometry-v1/linux-full-result.json`, SHA-256
`86b6adf631d7c037a857a51053d8e7fb3159096965981370e3ae684cf7620999`.

**Previous resume (superseded):** integrate the actual selected 49-node
Progress/Scroll page through its original Window publisher, keeping the manual
horizontal Context independent. Hidden Progress
and the full 466-node Demo follow as separate gates. Both 256 bounds remain;
DD-01–04 reference-form/operator and DD-07 native consumer acceptance remain
independent and OPEN.

**2026-10-31 DD-08 actual Window retained heap — FreeBSD Debug/Release
verified; Candidate lifecycle, compact geometry and full Demo OPEN.**
The opt-in `--dd08-window-retained-probe 0|1|64` creates one actual Window
with the Reference Provider, prepares and settles its Fields, performs 128
unchanged preparations, destroys the Window, finalizes Session/Runtime and
observes the end of the fixture's Ada object scope. It does not render a native
frame or claim Skia memory, direct Candidate/quarantine or long-duration proof.

Nine phase observations include eight synchronous in-process Massif snapshots
that retain disjoint allocation leaves
and their stacks. The installed optional Valgrind header/client request is linked
only into the test executable; `--vgdb=no` prevents external monitor injection.
Unavailable headers/platforms fail the opt-in observation explicitly, without
adding a production dependency. Snapshots occur outside LCBS. Scalar access to
a presentation requires the exact boundary and a fixture-proven live owner;
it must never be used to dereference an ambiguous-release owner.

Both profiles give identical settled and warm observations:

| Visible Fields | Snapshot Ada payload | Snapshot requested heap | Window Field vector |
| --- | ---: | ---: | ---: |
| 0 | 0 B | 0 B | 0 B |
| 1 | 164,640 B | 164,672 B | 16 B |
| 64 | 10,536,960 B | 10,539,008 B | 520 B |

The actual Window designated payload is 7,960 B in every case. No Field has
selection/preedit boxes: the large payload is the existing inline 4,096-box
geometry capacity, not useful range contents. Requested snapshot allocation
includes 32 B per controlled object beyond its Ada payload. These figures are
not native allocator arenas, resident memory or Massif's separate estimated
allocator overhead. Provider counters and heap categories are unchanged through
the 128 warm calls. Window vectors, Field objects and snapshots disappear after
Window destruction; the Session's cleared GC vector remains until the Session
Ada object leaves scope, then also disappears. Final whole-process requested
heap is 75,887 B with zero Fields and 75,907 B with one or 64 Fields; the extra
20 B is a process-once Cim condition. Runtime/provider/observer and unattributed
bytes remain explicit, not assigned to Window or called leaks. No Nimf, Clair
or Cim source is changed.

An earlier external `vgdb` monitor approach is rejected, not acceptance:
a standalone `/bin/cat` reproducer duplicated blocked input after a monitor
request, independently of Guiyom. Original failed receipts and the reproducer
remain under `build/tmp/dd08-retained-window-v1` and
`build/tmp/dd08-retained-vgdb-smoke-v3/result.json`. The maintained probe uses
no ACK protocol or external monitor. Owned process groups, cooperative
cancellation, source/binary freeze, output budgets and primary/cleanup failure
receipts are preserved; seven heap-boundary regressions cover parsing, native
path bounds, absent headers/platforms, cancellation during sealing and receipt
write failure. The existing 15 CPU-boundary regressions also pass.

FreeBSD canonical Debug/Release each pass **127 suites / 1,458 cases /
144,097 assertions**. All 22 qualification steps pass, including six fresh
native and six Massif process observations, focused Prepared, Demo and
SDK/Theme/C ABI gates. Production libraries export no heap-observer symbol.
Evidence: `build/tmp/dd08-retained-window-v1/validation-final.json`, SHA-256
`3fe27839966419ede4eca9ae576a88239d42988f6323e753acd1c12ace45fd52`.
The full receipt is `qualified/full-result.json` below the same directory.
Independent ownership/boundary review is complete. Linux subsequently qualifies
exact commit `05502406`: all 22 steps pass, including native and Massif 0/1/64
observations, and canonical Debug/Release each pass 127 suites / 1,458 cases /
144,090 assertions. Source/dependency preservation and clean same-SHA sync are
verified. Receipt: `build/tmp/dd08-retained-window-v1/linux-full-result.json`,
SHA-256 `361373ccfcbad039bd23e837110918d6bf143da94aee117f741862806b2ad35c`.

**Previous resume (superseded):** separately prove
direct Candidate capture/prepare/publish/settle/dispose/replacement and ambiguous
release accounting. Replace the measured empty inline geometry reservation with
owner-scoped storage only after reviewing that failure lifecycle, preserving the
4,096-box limit, hidden intrinsic-only path and quarantine ownership. Then stage
the real 49-node Progress/Scroll page and full 466-node Demo under the original
publisher. Both 256 bounds remain. DD-01–04 reference-form/operator gates and
DD-07 native consumer acceptance remain independent and OPEN.

**2026-10-31 DD-08 native caller CPU observation — FreeBSD
Debug/Release verified; owner-scoped retained heap and full Demo OPEN.**
The opt-in capacity probe now measures the calling native thread with
`CLOCK_THREAD_CPUTIME_ID`, through a small test-executable-only C boundary
using native clock IDs and `timespec` headers. It preserves zero elapsed CPU,
rejects clock failures/overflow and records the reported resolution separately.
The installed FreeBSD Ada execution-time package is unimplemented; no Clair
private API, production instrumentation or new runtime dependency is used.
Other target test bodies explicitly report unsupported; ordinary suites do
not invoke the opt-in observer.

Three runs per profile, each containing 128 calls per stage, give the following
median **caller CPU microseconds per call**:

| Root stage | Debug | Release |
| --- | ---: | ---: |
| 2 children, warm | 9.991 | 7.016 |
| 256 children, warm | 247.152 | 134.839 |
| 257 children, refused | 4.624 | 3.716 |

These are current-fixture CPU observations, including observer overhead,
not whole-application CPU, latency guarantees or an old-baseline CPU comparison.
Native `clock_getres` reports 1 ns; this is not measured accuracy.
Provider resource counts and zero warm work remain unchanged. Instrumented
Callgrind still passes (281,611,205 steady-phase instructions), but its CPU
samples are explicitly **ineligible for native CPU acceptance**.

The runner now owns the complete process group around its time/Valgrind
wrapper, defers termination signals during settlement, and preserves primary
and cleanup errors in terminal failed receipts. It refuses existing sample
outputs and verifies source/binary stability before PASS. Fifteen Python/native
boundary regressions pass, including a TERM-ignoring child after wrapper exit
and an actual signal during cleanup. The unsupported Ada body compiles with
warnings-as-errors; both production libraries have no test-clock symbol.

Canonical FreeBSD Debug/Release each pass **127 suites / 1,458 cases /
144,097 assertions**, plus focused Prepared and three repeated Session event
source probes per profile, Demo and all Ada SDK/Theme/C ABI gates. Evidence:
`build/tmp/dd08-observation-v1/validation.json`, SHA-256
`c7859a7e50625fa8077917cd8345f1e59e1fb33a3bb03235ea0a68f4d1309736`.
A final harness-only bytecode guard prevents source-tree import caches;
both native lanes, Callgrind and all 15 regressions were rerun. Its chained
receipt is `build/tmp/dd08-observation-v1/validation-final.json`, SHA-256
`640a391f46637e1f36127f0014528835a54e9415816ba03c92108ad15434de64`;
compiled Ada/C/GPR sources are unchanged from full qualification. Reproduce
the boundary/ownership regressions with
`python3 tests/test_dd08_window_capacity.py`.
Independent source and failure-ownership review is complete. A preliminary
campaign cancelled for the cleanup review fix is not acceptance.

The previous hidden-Field Linux campaign at `884642c6` passed its focused,
build and contract gates but failed one pre-existing Session event-source
timing assertion. Four event-loop opportunities can return before the actual
one-second recovery tick. That test now waits for a bounded monotonic deadline,
retaining its exact capture/status/cancelled-owner checks and adding diagnostics.
Production cancellation paths required no change. The original failed receipt
is retained as `build/tmp/dd08-hidden-field-v1/linux-original-failure.json`
(SHA-256 `08a8f4793f7473ecf05c71a74108ab28b4d0ab6cf3d11443492e01162a8ed9e5`).
Linux subsequently qualifies exact commit `41622d4a`: canonical
Debug/Release each pass **127 suites / 1,458 cases / 144,090 assertions**.
All 24 driver steps pass, including three Session and three native CPU probes
per profile, the 15 boundary regressions, focused Prepared and build/contract
gates. Source/dependency preservation and clean same-SHA synchronization
are verified. Receipt: `build/tmp/dd08-observation-v1/linux-full-result.json`,
SHA-256 `4e6beac8f42456d455fa2ece854d67cdd84880ed4014c879bfa8f0e58ed0175e`.

**DD-07 consumer audit, 2026-10-31:** read-only inspection shows Nimf's shortcut
List already uses automatic height and `preferred_visible_rows => 5`, not the
historical three-row/fixed-viewport sequence. Rows inherit default Label
typography; the consumer Theme changes only Expander metrics. Evidence:
`bin/nimf-settings/nimf_settings_page_view.adb:191–220,3006–3018`,
`nimf_settings_layout.adb:22–28`, `nimf_settings.adb:1225`, and consumer
`docs/roadmaps/settings.md:244–249,633–638`. Observed Nimf HEAD was
`df96e12c7404c95d23cf0a973ee898678dd90607`; this working-file audit does not
claim a clean or exact-commit checkout. Source migration is verified, while
native five-row/default-font/2x graphical acceptance is not established.
No Nimf files were changed.

**Previous resume (superseded):** measure actual Window settled/warm/teardown retained
allocations and designated snapshot payload, with separately labelled direct
Candidate lifecycle/quarantine evidence. Then stage the real 49-node
Progress/Scroll page and full 466-node Demo under the original publisher.
Both 256 bounds remain; DD-01–04 reference-form/operator gates and DD-07
native consumer acceptance remain independent and OPEN.

**2026-10-31 DD-08 hidden Field intrinsic-only repair — FreeBSD
Debug/Release verified; remaining DD gates OPEN.** A selected, locally
visible Field below a hidden parent could prepare a measurement-only
snapshot without a geometry variant, then write selection boxes into that
absent variant. The new isolated candidate regression reproduces the
original discriminant-check failure. Measurement-only preparation now
skips both range and caret geometry builders while preserving composed
text shaping, extents, paragraph ownership and scalar measurement.
Visible preparation and its 4,096-box limit are unchanged.

The four selected/composing and 1/4,097-provider-box cases prove positive
intrinsic measurement, unchanged prior nonzero allocation, current cache,
no draw commands and exact candidate/layout/reference settlement. They
use the existing Root_Endpoint fixture, not a new Window publisher, and
do not claim an activated native caret test. Semantic transaction attribute
validation still precedes capture; hidden measurement does not consume
those geometry offsets. Independent review also made fixture cleanup
clear its borrowed observer before any fallible release.

Final-source FreeBSD Debug/Release each pass canonical `rake test`:
**127 suites / 1,458 cases / 144,097 assertions**. The focused suite passes
**55 cases / 26,252 assertions** per profile; both profiles' Demo, Ada SDK,
Theme and C ABI gates pass. Source/dependency hashes and owned Xvfb
settlement are verified in `build/tmp/dd08-hidden-field-v1/validation.json`
(SHA-256
`3221dc0fa5b837b5a14227bc51ed69c1c176a40977f48c130ba2eee871625705`).
Linux qualification was pending at this checkpoint; the later `41622d4a`
qualification above includes this repair and preserves the initial failure.

**Previous resume (superseded):** acquire caller-task CPU and scoped retained-allocation
evidence before changing storage: actual Window settled/warm/teardown,
separately labelled direct-Candidate lifecycle/quarantine, and actual
snapshot payload/capacity. Do not equate Massif requested bytes or estimated
overhead with allocator arenas/RSS, nor root-fixture ownership with Window
vector retention. Then stage the real 49-node Progress/Scroll page and the
466-node Demo under the original Window; preserve both 256 admission bounds
until evidence justifies a change. DD-01–04 native reference-form/operator
gates and DD-07 consumer verification remain separate and OPEN.

**2026-10-31 DD-08 Field warm-cache scalar witnesses — FreeBSD
Debug/Release verified; retained-heap, CPU and full-Demo gates OPEN.**
The private Field freshness predicate already runs under an uninterrupted
exact LCBS on every production path. Its public enabled/focus-cue getters
only reacquired that same lease to read the two protected scalars. Reading
those identical fields directly removes the redundant leases without
removing lifecycle, current ancestry, generation, factory, Theme/scale,
revision, ownership or geometry checks. No cache, owner, resource, retry
path or admission budget is added.

Matched current-baseline A/B probes (three native runs per profile; 128
calls per stage) reduce the 256-Field median caller wall time from
**795.905 to 248.548 us in Debug** and **575.358 to 134.317 us in Release**.
Debug Callgrind's three steady phases fall from **908,998,500 to
281,608,525 instructions (-69.02%)**. These are caller wall time and
instrumented instruction counts, not CPU time or latency guarantees.
Exact 2/256 admission, 257 refusal, 4/512/514 Reference live layouts and
zero warm Provider work remain unchanged. Both independent 256 bounds
and the original Window publisher remain intact.

New regressions independently change enabled and same-target focus cue
while preserving layout/editor/activation provenance; stale caches reject
and fresh publication restores reuse. An existing nested Form test now
holds its required root LCBS across the direct Field cache assertion.
Independent review audited all production call paths and the final diff.
Matching-source canonical FreeBSD Debug/Release `rake test` each pass
**127 suites, 1,457 cases, 144,081 assertions**, plus both profiles'
Demo, Ada SDK interface, Theme boundary and C ABI gates. Build documentation
now matches the existing variant-specific C runtime SAL directories.
Linux subsequently passes the same canonical full and eight additional gates
at exact commit `cf3dc242`: **127 suites / 1,457 cases / 144,074 assertions**
per profile. Its clean fast-forward and dependency/source preservation are
recorded in `build/tmp/dd08-cache-scalars-v1/linux-sync.json` and
`linux-full-result.json` (receipt SHA-256
`d4023302943af0e2c3eafa159033690ac8a06a3766c82b8693dde49eca06356b`).
Evidence: `build/tmp/dd08-cache-scalars-v1/validation.json`
(SHA-256 **b1c195d2ab8513b4770d5a0eda5290567d0a4bcc5456914377b97df2b06d21a9**).
The first regression driver rejected a successful Debug run because it
expected an obsolete banner; its rejected receipt is retained separately.
Final acceptance checks the actual current Clair summary and process exit.

**Previous resume (superseded):** first close the discovered hidden measurement-only
Field selection/preedit geometry defect with an isolated regression.
Then measure caller-task CPU and owner-scoped retained allocations:
distinguish actual Window settled/warm/teardown memory from separately
labelled direct-Candidate capture/prepare/publication/settlement/quarantine.
A visible Field currently reserves the full geometry-box budget even for
an empty selection; measure actual designated payload and live allocations
before resizing it. Preserve failure-owned pending Layout slots, unknown
allocator/runtime bytes and ambiguous-release quarantine. Next stage the
real **49-node Progress/Scroll** page, including its independent manual
horizontal Bar and the Viewport's separate vertical Bar, under the original
Window and ordered Scroll guard. Full **466-node Demo Prepared**, DD-01–04
physical/fallback/fractional acceptance and DD-07 consumer integration
remain OPEN; Nimf/Clair source changes are outside this authorization.

**2026-10-25 DD-08 bounded instruction/heap attribution — FreeBSD Debug
complete; per-Window retained-heap and true CPU timing OPEN.** The existing
`--dd08-window-capacity-probe` now accepts an opt-in, **single-run**
`--profiler callgrind` or `--profiler massif` in the original
`tools/testing/dd08_window_capacity.py`. The native test still owns exactly
one Xvfb instance and rejects a failed process/server or stale profiler
output; profiles and SHA-256 receipts stay under `build/tmp/`. Callgrind
collects only the three **128-call steady measurement phases**, excluding
fixture startup and teardown. Massif separately observes the **whole fixture
lifetime** (including startup/cleanup) with at most 150 bounded snapshots.
These are test-only external diagnostics; no Guiyom runtime dependency,
production instrumentation, global owner or second Prepared publisher exists.

**Measured FreeBSD Debug Callgrind instruction attribution (Valgrind 3.27.1):**
three steady phases together executed **908,983,908 instructions**. Inclusive
`Text_Field.Prepared.cache_current_locked` accounts for **753,618,176
(82.91%)**, whole-root `label_root_eligible_locked` for **110,667,520
(12.17%)**, and direct-child revision witness comparison for **18,079,744
(1.99%)**. The native pthread mutex lock/unlock functions account for
15.09%/19.49% of these instructions; their work overlaps the inclusive
call paths and **must not be added** to the percentages above. The exact
`Boundary_Lifetime.validate_pin` path contributes **10.81%** (inclusive),
Theme capture **2.23%** and scale capture **0.23%**; those too overlap
parent calls. These are instruction counts from one controlled Debug fixture,
**not CPU-time measurements, latency guarantees or a per-Widget allocation
profile**.
The 256-Field warm stage dominates the fixture's work; the safe next target
is its existing ancestor/factory/Theme/scale/ownership cache checks, not
removing root provenance checks or revision fencing.

**Measured FreeBSD Debug Massif allocation snapshot:** the maximum among
120 snapshots is **3,707,344 bytes** (3,681,930 useful heap + 25,414 allocator
overhead). At that *single peak* the Text_Field Prepared candidate-create,
Text_Field object-create, and Field prepare call sites account for
**1,822,720 / 667,648 / 542,336 bytes** respectively; the Reference
Provider layout-create call site accounts for **78,128 bytes**. These are
profiled call-site bytes in the complete focused test, including transient
candidates, other Session/Window resources and 257-Field attachment; they
do **not** establish exact per-Window retained heap, Skia memory or a change
to the Window's static 2,048-byte revision witness. Preserve candidate
cleanup/quarantine obligations and both independent 256 limits.

**Repeatability / evidence:** matching-source FreeBSD Debug normal,
Release normal, Debug Callgrind-only and Debug Massif-only focused probes
**all pass** (2/256/257 admission and 4/512/514 Reference live-layout counts;
128 repeats per stage), with owned Xvfb and native process exit 0. Four
invalid profiler CLI configurations fail closed; an earlier Xvfb startup
handshake failure was excluded before running any test and a fresh invocation
passed. `build/tmp/dd08-window-hotspot/validation-final.json` records the
exact executable/source identities, per-run hashes, instruction/call-site
counts and heap snapshot, SHA-256
`28b9db491a8aac2f973340f72af811444b85c52df438f2236843dfad794b9cc1`.
The previously verified matching product sources at `f83d5712` retain the
full FreeBSD Debug/Release **122-suite / 1,383-case / 133,946-assertion**
passes. This task changes **only the opt-in test runner and roadmap**;
those full-suite passes are prior evidence, not newly re-executed tests.

**Exact next DD-08 resume:** isolate which of the per-Field
`prepared_ancestors_current_locked`, Theme/scale capture, factory,
`require_layout_ownership_locked` and boundary-lease checks dominates the
**256-Field** warm path, preserving the original same-LCBS provenance and
stale/ABA rejection. Acquire owner-scoped *retained* heap accounting across
candidate capture/settle, normal teardown and ambiguous-release quarantine,
using a verified platform-boundary observer without adding mutable global
Guiyom state. Separate this from static Widget size and external Skia font
memory. Only after evidence should an existing Window-owned buffer be
resized or the full-tree node budget reconsidered. Independently stage the
real **49-node Progress/Scroll** mixed page under the original Window and
ordered Scroll `Multi_Guard`; full 466-node Demo Prepared remains **OPEN**.

**2026-10-25 DD-08 single warm-cache Window admission — FreeBSD
Debug/Release verified; whole-Demo Prepared remains OPEN.** The original
`prepare_label_root_layout` checked the entire supported root twice on a
warm-cache hit: once before `prepared_root_current_locked` and again inside
its `captured_root_inputs_current_locked` witness. Both checks occurred under
the *same original Window LCBS* with no intervening external callback or
unlock. The warm path now uses the complete existing cached-root validation
first, avoiding the redundant full-tree walk; **every cache miss still runs
`label_root_eligible_locked` before private candidate creation/Provider work**.
Other callers of the root freshness guard remain unchanged. Whole-tree and
direct-root-child bounds remain **256**, and the original Window is still the
sole Prepared publisher (DCTR/LCBS/EBRA unchanged). No heap ownership, API,
extra mutex, retry path or new resource is introduced.

**Matched native evidence:** three separately owned-Xvfb Debug runs per
variant, each 128 actual Prepared calls per shape, show median caller wall
time per 256-Field warm-cache hit **870.006 -> 791.903 us (-8.98%)**;
2-Field warm hits **15.323 -> 14.191 us (-7.39%)**; 257-Field refusal
**4.550 -> 4.612 us** (no meaningful change). Changed-source Release
three-run medians are **10.623 / 579.814 / 3.744 us** for 2/256/257
children respectively; a matching Release pre-change rerun was not obtained
in this work unit, so no Release percentage improvement is claimed. All
focus probes accepted/refused the same roots, retained **4/512/514**
Reference layouts respectively, reported no new Provider resource work,
and had native/Xvfb exit 0. Full matching-source FreeBSD Debug **and**
Release `rake test` each pass **122/122 suites, 1,383 cases, 133,946
assertions**, zero failures/errors/diagnostics, with owned Xvfb exit 0.
Both profiles also pass `rake test-build`, `rake demo-build`,
`verify-ada-sdk-interface`, `verify-theme-boundaries`, and
`verify-c-api-abi` (eight extra gates). DWARF still reports **7,512-byte**
static `Window_Impl.Object`. The bounded A/B receipts, binary identities,
Xvfb exits and complete-regression SHA-256 receipts are verified in
`build/tmp/dd08-root-admission-after/validation-final.json`
(SHA-256
`748c20ef7f9604999ba17525b95d4e2c2c8f5373b1282c9832453ae7bc860e45`).
Timing is *caller monotonic wall time*, not isolated CPU cost; peak RSS
is a whole-process observation, not an exact per-Window allocation. Neither
additional native pixels/input nor non-FreeBSD acceptance is implied.

**Exact next DD-08 resume:** profile the remaining O(N) **direct Field
`cache_current_locked`** validation, root revision comparison and guarded
child provenance as separate costs (FreeBSD Callgrind is available for
bounded instruction profiling). Obtain independent per-Window dynamic
allocation/lifetime evidence for fixed revision witness, Prepared candidate
vectors and provider-owned typography, without conflating the Reference
Provider's two cached Field layouts with Skia heap. Keep both 256 ceilings
and exact 256/257 refusal, stale/ABA guard, no Provider work under LCBS,
post-publication quarantine and failure-atomic cleanup. Only then decide
whether to change the existing Window-owned revision storage or admission
ceiling; the 49-node real Progress/Scroll mixed page is the next staged
heterogeneous shape. Unsupported roots remain whole-root Legacy.

**2026-10-25 DD-08 direct-root capacity and cost probes — FreeBSD
Debug/Release automated-complete; whole-Demo Prepared OPEN.** The original Window now
independently bounds whole-descendant Prepared admission with
`MAX_PREPARED_NODES` and its immediate-root-child revision witness with
`MAX_PREPARED_ROOT_CHILDREN`. A direct-child precheck prevents out-of-range
witness capture; both bounds deliberately remain **256**, so previously
accepted root shapes and whole-root Legacy fallback remain unchanged.
The existing `Tests.Label_Presentation` exercises **256 direct hidden-inclusive
Text_Fields admitted** with unchanged warm-cache Provider work and **257 direct
Fields refused before candidate creation**, in both native profiles. The
new root-child check is independent of the whole-descendant counter; it does
not grant additional nodes or a second Window publisher.

**Matching-source evidence:** FreeBSD Debug and Release `rake test` under
separately owned Xvfb each pass **122/122 suites, 1,383 cases and
133,946/133,946 assertions**, zero failures/errors/diagnostics; Release
and its Xvfb both exit 0. Debug `rake test-build` passes, as do both profiles'
`rake demo-build`, `verify-ada-sdk-interface`, `verify-theme-boundaries` and
`verify-c-api-abi` (**8/8** extra gates). The first unowned-DISPLAY test
attempt suffered an XCB connection failure; it was superseded by the owned-Xvfb
full pass and is not product evidence. The FreeBSD Debug compiled DWARF records
**7,512 bytes** for `Guiyom.Widget.Window_Impl.Object`, including its
**2,048-byte** fixed 256-revision witness array (**27.26%** of the static
object); the constructed 466-node Demo has only **one immediate Window
child**. These are static type/constructed-tree facts, **not** heap high-water,
font retention, peak RSS, or CPU timings. The 256-direct-child accepted case
rules out blindly shrinking the fixed capacity to the Demo's count.
Source/object/log SHA-256 and independent size/suite extraction are in
`build/tmp/dd08-budget-split/capacity-evidence.json`, with per-profile
gate/exit logs and the Release Xvfb exit receipt in that directory.
No physical GUI input/pixels or other-platform acceptance is implied.

**Bounded native performance baseline (source `c2570421`):** with one owned
Xvfb, the opt-in `--prepared-label-probe` ran **three independent processes
per profile**; all six passed **54 cases / 26,230 assertions** and owned
Xvfb exited 0. Debug whole-test wall time was **12.077–12.131 s**, peak
process RSS **58,672–58,740 KiB**; Release was **9.072–9.480 s** and
**52,872–53,072 KiB**. Exact source/binary identities and six raw native
process receipts are in `build/tmp/dd08-budget-split/label-benchmark.json`.
This is a **whole-suite baseline**, not direct-child-only cost, per-Window
heap allocation, per-operation CPU, or a cross-profile performance claim.
Do not use it as evidence to change the capacities.

**2026-10-25 exact Window capacity cost/retention proof:** A new opt-in,
test-only `--dd08-window-capacity-probe` reuses the real two-Field/
256-Field/257-Field Prepared boundary scenario. It repeats each steady
Prepared reuse or pre-Provider refusal **128 times**, checks exact admission
and unchanged Reference Provider create/compute/destroy/release attempts,
live/peak layouts, paragraph resources and reference ownership, and asserts
no shaping callback occurs under LCBS. The repository-owned
`tools/testing/dd08_window_capacity.py` verifies a distinct live Xvfb and
its normal exit for **three native processes per FreeBSD profile**, enforces
exact stage records, bounds, log and executable/source identity, and fails
closed on a lost server. Four deliberately corrupted stage records are refused.

| Direct children | Debug median caller wall per operation | Release median | Reference layout count |
| --- | ---: | ---: | ---: |
| 2, warm Prepared | 15.690 us | 11.749 us | 4 |
| 256, warm Prepared | 889.690 us | 668.082 us | 512 |
| 257, admission refused | 4.666 us | 3.820 us | 514 |

The 257-refusal timing covers the **admission refusal only**, not subsequent
Legacy layout. The 256-child fixture retains **two Reference layouts per
Text_Field**; the 257th rejected child is still attached and owns its two
layouts. The repeated calls change no retained reference-layout or paragraph
counts and perform no Provider shaping/creation/destruction. The fixture
teardown's existing regression checks return live layouts, paragraphs and
Provider references to zero. The measured FreeBSD Debug DWARF `Text_Field.Object`
is **2,576 bytes** (256 objects = **659,456 static bytes**), versus the
Window's 2,048-byte revision array. These are distinct static object and test
resource facts, not Skia heap-use or a reason to weaken hidden-node budgets.

**Final matching-source gates:** FreeBSD Debug and Release separately owned
Xvfb `rake test` each pass **122/122 suites, 1,383 cases, 133,946/133,946
assertions**, zero errors/failures/diagnostics and native/Xvfb exit 0;
both `rake test-build` pass. Six retained focused trials (three/profile) pass
with normal test/Xvfb exits and matching immutable source/binary identities.
`build/tmp/dd08-window-capacity-probe/validation-final.json` owns exact
per-trial samples, process peak RSS, static type sizes, and SHA-256 evidence
(receipt SHA-256 `2bb3e609f80c00d6b894c2df006751a7b7444261e5f481d142d1e371ac4b1c49`).
The time values are **whole caller wall time**, not task CPU; the current
FreeBSD GNAT rejects `Ada.Execution_Time`, and no OS-specific CPU shim was
introduced. Process RSS is a whole-test high-water observation, **not**
per-Window heap. A separate concurrently running `rake test` was discovered
and left untouched; these are observational timings, not an isolated
latency guarantee. No production layout owner, protocol or admission bound
changed, and no physical input/pixel or other-platform acceptance is claimed.

**Exact next DD-08 resume:** retain both **256** limits. Establish a genuine
per-Window allocation/retention measurement (distinguishing static Widget,
legacy Text_Field layouts, Prepared candidates and native typography), plus
caller CPU measurements using a verified available platform boundary. Profile
which of the existing O(N) root admission and freshness passes dominates the
256-child warm-cache path; a variable-length, existing Window-owned revision
witness is justified only if it materially saves resources without allocating
under unsafe locks, weakening 256-child support, ABA checks, failure-atomic
capture or ambiguous-release quarantine. Do not enlarge the 466-node full-Demo
admission from a static count alone. Next stage the real 49-node Progress/Scroll
mixed page only after this bounded lifetime/CPU/heap plan is demonstrated;
unsupported page roots remain whole-root Legacy. Preserve the original Window
publisher and ordered seven-Viewport Multi_Guard (14 axes).

**2026-10-25 DD-08 real Demo tree/budget inventory — FreeBSD
Debug/Release evidence complete; whole-Demo Prepared still OPEN.**
The actual *constructed* Guiyom Demo, captured once immediately after
`build_window` and before the event loop, has **466 descendants of the
Window (including the main-layout Column), 101 shell nodes, 365 nodes
inside its 12 Stack pages, maximum depth 9, and seven distinct
Scroll_Viewports (14 Context axes)**. The largest direct child set is
30, in the Progress/Scroll viewport content Column. Exactly one
Stack page (Overview) is selected; 11 page roots are hidden. These are
actual owner-tree measurements, not estimates or page-source token counts:

| Stack page | Nodes | Viewports | Major unsupported or special ownership |
| --- | ---: | ---: | --- |
| Overview | 10 | 0 | Nine direct Labels; existing DD-08 shape |
| Basics | 20 | 1 | Selected/hidden log Viewport and vertical Bar; existing DD-08 shape |
| Text Editor | 7 | 0 | Frame -> Column -> Text_Editor |
| Selection | 33 | 0 | Combo, Expander, custom DnD targets, radio/check/switch |
| Progress/Scroll | 49 | 1 | 30-Label content Column; independent manual horizontal Bar |
| List | 7 | 0 | List_View owns the vertical Context leased by its Bar |
| Images | 23 | 1 | Image, Image_Button and Flow inside Viewport |
| Layouts | 56 | 1 | Nested Grid/Form/Stack/Split_Pane and Scroll |
| Menus/Dialogs | 28 | 1 | Menu_View and Menu_Item_View within Scroll |
| Theme | 66 | 1 | Row(View,Bar), Expander, and mixed controls |
| Tab View | 46 | 0 | Tab_View and dynamically managed page descendants |
| Framework | 20 | 0 | Existing bounded Label/Button/Row shape |

The seven Viewport paths from the main-layout root are:
shell `1.2.1.1`; Basics `1.2.2.2.11.1`;
Progress/Scroll `1.2.2.5.8.1`; Images `1.2.2.7`;
Layouts `1.2.2.8`; Menus/Dialogs `1.2.2.9`;
Theme `1.2.2.10.1`. The existing production
`Guiyom.Widget.Scroll.Prepared.Multi_Guard` successfully acquired
**all seven actual pairs together** while the original Window LCBS was
held and observed all 14 distinct axes without changing state.
The Demo contains **six Scroll_Bars**, only four of which accompany
Viewport rows; Progress/Scroll's horizontal Bar leases the
application-owned manual Context and List's Bar leases the List_View's
Context. Their ownership must not be confused with a Viewport pair.

An opt-in, Demo-only `--dd08-tree-audit` path captures fixed-size
scalar tree data under the existing LCBS, verifies exact target
generation/parent/lifecycle and the all-axis guard, releases authority,
then prints one bounded record. The test runner uses an exclusively
owned Xvfb and verifies parent indices, sibling ordering, page
partitions, root-tag identity, selected/hidden state, node/depth
ceilings, per-page kinds and Viewport paths. It rejects seven deliberately
corrupted records, including same-count tag drift against an exact
pinned constructed-tree digest. Each Debug/Release snapshot has the same
**SHA-256 topology digest**:
`eb9166393c6fd9071f2b78dd233655fc0d0985600ccaff3c8c13ea2dbde1dcee`.
The audit's **1,024-node/64-depth/7-Viewport** limits are diagnostic
ceilings only; they do **not** change Window admission or authorize
layout publication. This is a construction-time inventory, *not* a
claim about runtime-mutated List_View/Tab_View or physical pixels.

**Final matching-source verification:** FreeBSD Debug and Release
`rake demo-build` and separately owned Xvfb live-Demo inventories
each pass, with normal app/Xvfb exits. Both normal Demo startup
smokes remain alive for three seconds without errors. Each inventory
checks 466/101/365 nodes, twelve exact page partitions, 7 Viewports/
14 guarded axes, and refuses 7 deliberately malformed records. The
Debug/Release inventory digests match. The full Debug and Release
`rake test` suites separately pass **122/122 suites, 1,383 cases and
133,946/133,946 assertions**, with zero failures, errors or
diagnostics and zero test/Xvfb exit codes. Independent SHA-256
verification covers the **four changed implementation/audit files**,
both Demo binaries, both test binaries and the inventories, build,
test, Xvfb and smoke logs with **zero hash mismatches**.
Evidence directory:
`build/tmp/dd08-real-demo-inventory-20261025/`.
Receipt: `validation-final.json`
(SHA-256 **00ca514c5d75ec80a58245df0b0b34fa30834ac7ec123a7bef2a6dbaf13d5d0f**).
No native physical input/pixel or other-platform acceptance is claimed.

**Exact next DD-08 resume:** Preserve the original Window-only
prepared publication, DCTR/LCBS/EBRA and the existing 1–7-pair guard.
The actual 466-node initial Demo exceeds the current
`MAX_PREPARED_NODES = 256` gate by **210 nodes**. At this inventory
checkpoint, the same constant also allocated a 256-entry *root-child revision array in every Window*,
although that array stored only direct root children. The newer
capacity-scope checkpoint above separates the two without changing either
limit. Before changing a budget, measure both scopes independently
and establish bounded object-lifetime, retained typography and
per-operation CPU/memory costs with tests near and beyond each limit.
A 512-node candidate budget would cover the initial 466 with only
46 slots of headroom; do not assert it covers runtime-mutated
List/Tab/menus or extreme scale. Prefer a proven, owner-local resource
plan over speculative virtualization or a second manager. Then stage
the **real 49-node Progress/Scroll page** as the next precise
heterogeneous candidate graph: direct Column + 30 visible Labels,
Row with an application-owned horizontal Scroll_Bar (no Viewport
pair), and Row(Viewport(Column), vertical Bar). Prove selected/hidden
measurement-only publication, constraints and cross-axis ABA,
all-axis last-revision saturation, exact Bar leases, failure and
post-child/pre-root quarantine before enabling Window admission.
Unsupported Text_Editor, DnD, Flow, List_View, Menu_View, Tab_View
and other shapes remain **whole-root Legacy** until independently
owned, failure-bounded candidates are complete. Do not weaken
the 256-node or other admission gate in this inventory step.

**2026-10-25 DD-08 hidden complete Basics dual Scroll —
original Window measurement-only publication complete; full Demo OPEN.**
The existing 11-child Basics Column can now remain hidden in its
bounded 2–12-page Stack while the original Window publishes the
sidebar Scroll and the complete Stack graph under the same root LCBS.
Window alone retains the second log Scroll_Viewport.Prepared candidate;
its new measurement-only mode owns the direct Label typography and
immutable Scroll inputs but never arranges the hidden Viewport. Box/Stack
forward only its exact scalar measurement/constraints and publish the
hidden Row and vertical Bar without a Geometry write. The Bar, Label
and Viewport have separate measurement-only cache witnesses, explicitly
invalidating their ordinary arranged/presentation cache modes.

A single ordered four-axis Multi_Guard preflights both candidate pairs.
The hidden pair's exact captured extents are passed back unchanged so
both hidden Context axes, offsets and revisions are untouched; only
the arranged sidebar axes may change. The original Window publishes
all children and its root once, callback-free. The full hidden-inclusive
256-node admission, checked Bar-to-vertical-Context lease, deep Label
revisions, theme/scales and both pairs' value/revision witnesses gate
every publication and warm-cache reuse. No Box, Stack, new lock,
global cache or application author obtains an additional publish role.

**Final matching-source verification:** FreeBSD Debug and Release
`rake test` under separately owned Xvfb each pass **122/122 suites,
1,383 cases, 133,946/133,946 assertions**, zero failed assertions,
errors or diagnostics, with normal test and Xvfb exits. Focused
Default_UI_Density passes **19 cases, 2,407/2,407 assertions**.
Demo builds pass **2/2**, and Ada SDK/Theme/C ABI gates **6/6**.
Independent SHA-256 verification covers **18 changed source/test
files**, both test binaries, both Demo binaries, focused/full/gate
logs, every owned Xvfb log, and the isolated fault log with
**zero mismatches**.
Focused DD-08 covers first-hidden and selected/hidden/selected Legacy
parity; exact hidden Row/Viewport/Label/Bar Geometry preservation;
deep hidden Label and Bar mutation; cross-pair revision A/B/A;
wrong-axis Bar lease rejection and restoration; warm-cache Provider
reuse; and selected or hidden post-child/pre-root failure quarantine.
The isolated hidden-root fault probe exits 86 and preserves the
hidden Scroll pair even after terminal Window quarantine.
Receipt: `build/tmp/dd08-hidden-basics-20261025/validation-final.json`
(SHA-256 **6004bb4869f1fc836136417e12c1677b2df311c4ff25619da7576a865c97f810**).
Physical/native pixel and other-platform
acceptance are **not** claimed.

**Exact next DD-08 resume:** The Demo's roughly **466 hidden-inclusive
Widget nodes** exceed the current 256-node Window admission budget,
and its actual **seven Viewport pairs** and eleven other heterogeneous
Stack page roots are not yet admitted. First inventory full Demo page
topologies/parent leases and determine a mathematically bounded
owner-local resource plan; preserve the original Window authority,
DCTR/LCBS/EBRA and a single bounded all-axis preflight. Extend only
exact supported page stages; unsupported trees remain whole-root
Legacy, never a partially committed prefix. Separately finish
nested last-axis revision-saturation (including a Bar-leased Context),
late deep Label/Bar retirement, ambiguous resource-release
quarantine, corrective-width failure and stress/performance gates.
Collapsed/animating Expander and physical/native input/pixel gates
remain OPEN. No speculative virtualization or second Window owner.

**2026-10-25 DD-08 selected complete Basics dual Scroll —
original Window four-axis publication complete; hidden Basics OPEN.**
The original Window now exclusively owns the sidebar navigation
Viewport and the **selected** Basics Column's eleventh
Row(Scroll_Viewport(Label), vertical Scroll_Bar), each with its own
retained candidate and the same Window LCBS. Exact parent/child,
Bar-to-vertical-Context lease, full hidden-inclusive 256-node admission
and every Box/Stack/Menu/Label witness precede staging. Both immutable
Scroll measurements and constraints feed the existing Box/Stack scalar
solver; changed selected child allocation requires exclusive recapture
and exact measured-envelope parity. One ordered four-axis
`Multi_Guard` preflights revisions and capacities, commits both pairs,
then Window publishes all Widgets and its root without a second
publisher. Warm cache matches both axis pairs together. The existing
unguarded Box/Stack interfaces still refuse an external Scroll.

**Final matching-source verification:** FreeBSD Debug and Release
`rake test` with separately owned Xvfb each pass **122/122 suites,
1,383 cases and 133,932/133,932 assertions**, with no failures,
errors or diagnostics; both test and Xvfb processes exit 0.
Focused Default_UI_Density passes **19 cases, 2,393/2,393
assertions**. Both Demo builds pass **2/2**, and Ada SDK/Theme/
C ABI gates pass **6/6**. Independently checked SHA-256 receipts
cover **all seven changed source/test files**, both test binaries,
both Demo binaries, the focused/full/gate logs and the fault log
with **zero hash mismatches**.
A separate selected-Basics post-child/pre-root fault probe confirms
that uncertain publication terminally quarantines the original Window
and refuses retry (isolated exit 86). The focused test covers the
selected log Row/Viewport/Label/Bar and all ancestors against Legacy,
warm-cache Provider reuse, deep log Label revision, cross-pair A/B/A,
wrong-axis Bar lease, and selected/hidden/selected A/B/A fallback.
The SHA-256 receipt is
`build/tmp/dd08-selected-basics-window-20261025/validation-final.json`
(SHA-256 **8a02e42c0383d6c670db97a7785672e6ad9a2af46d8a5b8acf88d51ad1c3cfe2**).
No physical/native pixel, input or
other-platform acceptance is claimed.

**Exact next DD-08 resume:** The **hidden** eleven-child Basics page
still chooses whole-root Legacy before Prepared Provider work.
Implement its Viewport/Label/Bar measurement-only witness and
cache without Geometry, Scroll Context or caret updates even after
prior selection; keep its owned Bar's ordinary Geometry cache invalid.
Reuse the same Window-only candidate/axis authority, never create
a hidden independent publisher. Prove selected/hidden transitions
including deep hidden Label and Bar mutation, cross-axis offset A/B/A
and last-axis saturation, late retirement, failed/ambiguous release,
and post-child/pre-root terminal quarantine for both modes.
Investigate width-corrective recapture failures and multiaxis geometry
preflight. Keep unproven shapes whole-root Legacy. Separately address
the approximately 466-node full Demo against the 256-node budget,
the seven-Viewport root and physical/native and other-platform
acceptance; no speculative virtualization is authorized.

**2026-10-25 DD-08 complete Window-root-bound Basics dual-Scroll
scalar proof — verified; Window nested publication OPEN.**
Without introducing a new layout owner, the already bounded
Box/Stack candidate hierarchy now propagates `allow_basics_log`
through the exact original `Column(Menu, Row(sidebar, Stack))`
root and forwards the second nested `Scroll_Viewport(Label)`'s
immutable constraints, measured result and selected Row allocation.
The first sidebar Viewport and second Basics log Viewport retain
separate `Scroll_Viewport.Prepared` candidates under the **same
Window LCBS**, with exact immediate parent and boundary leases.
The manual root-bound candidate proof verifies the complete
Menu/main/sidebar/Stack measured envelope against Legacy for
both hidden and selected Basics and validates both candidates'
freshness and both axis revision pairs under **one Multi_Guard**.
The existing Bar candidate now has an explicit measurement-only
mode that can be current without a Geometry allocation, commits
measurement without changing Geometry, never validates the ordinary
Geometry cache from that measurement-only publication, and rejects
an ordinary publication attempted in the wrong mode. The ordinary
Box/Stack publisher continues to veto an unapproved external
Scroll **before any child Widget writes**.

**Final matching-source validation:** FreeBSD Debug and Release
`rake test` with separately owned Xvfb each passed **122/122
suites, 1,383 cases, 133,918/133,918 assertions**, zero
failures/errors/diagnostics and normal test/Xvfb exits. The focused
Default_UI_Density run passed **19 cases, 2,379/2,379 assertions**.
Both Demo builds **2/2**, Ada SDK/Theme/C ABI gates **6/6** pass.
The final five focused/full/gate logs, six changed source/test
files, both test and Demo binaries independently matched their
SHA-256 entries with **zero mismatches**; receipt:
`build/tmp/dd08-nested-main-stack-20261025/validation-final.json`
(SHA-256 **cd15918b48d0cc530f360344ee4489304759922b479935398c4ba84100ceb6a5**).
No physical/native pixel, real input, or other-platform
acceptance is inferred.

**Exact next DD-08 resume:** this root-bound candidate proof does
**not** open the Window's default Prepared admission. Integrate
the second deeply nested log candidate into the existing Window
`Container_Stage` / `prepared_second_scroll` ownership and
settlement (not a second Window publisher). Extend exact
`label_root_eligible_locked` admission with checked hidden-inclusive
parentage, Bar-to-vertical-Context lease and the 256-node bound.
Capture both candidates under the one Window LCBS. Prepare the
log's scalar measurement before Box/Stack preparation; correct
a changed **selected** log allocation with the existing exclusive
candidate recapture and compare its measured envelope before
publishing. For a **hidden** page, publish Viewport/Label/Bar
measurements and cache witnesses without any Context or Geometry
write, including when an older selected Geometry exists. Validate
both axis pairs and all child/parent revisions under the original
LCBS; acquire one four-axis `Multi_Guard`, preflight every axis
and commit only the axes belonging to actually arranged Viewports.
Then publish every candidate and final Window root in one
callback-free transaction, complete/settle after the locks, and
terminally quarantine any ambiguous post-child failure or release.
Add selected/hidden A/B/A, cross-pair offset ABA, last-axis
revision exhaustion, late deep Label/Bar retirement, wrong-lease,
failed-release and post-child/pre-root fault tests. Until those
gates pass, the actual eleven-child Basics root must still choose
whole-root Legacy. The roughly 466-node full Demo and all seven
Viewports remain separate OPEN gates.

**2026-10-25 DD-08 actual Basics Stack log Row —
deep borrowed-scalar stage complete; full page publication OPEN.**
The existing bounded Stack/Box candidates now recognize the exact
eleventh child of the real Basics Column only under an explicit internal
`allow_basics_log` staging flag: a visible Row whose first child is a
Scroll_Viewport with one direct Label and whose second child is
the Scroll_Bar leased to that Viewport's vertical Context. The
separately retained Scroll_Viewport.Prepared candidate enforces its
bilateral Scrollable axis policies during capture.
The other ten children retain their previous exact shape, size,
parentage and owned child candidates. The full path
`Stack.Prepared -> Box.Prepared(Column) -> Box.Prepared(Row)` carries
a **borrowed scalar** Scroll measurement and constraints and can
derive selected final allocation. No new Context, provider owner,
planner, Window publisher, lock, global cache or public API is added.

This stage does **not** grant publication. A Scroll-bearing Stack/Box
candidate explicitly rejects ordinary publication before any sibling
Widget write; hidden and selected measurement have no Scroll-axis or
Geometry side effects. Existing Window calls omit the opt-in flag,
so a full eleven-child Basics page is still rejected for Prepared
before Provider work and uses whole-root Legacy. The original
two-direct-Row four-axis commit and every already admitted shape
are unchanged.

**Matching-source verification:** FreeBSD Debug/Release owned-Xvfb
`rake test` each pass **122/122 suites, 1,383 cases and
133,903/133,903 assertions**, zero failures/errors/diagnostics and
normal test/Xvfb process exit. Focused Default_UI_Density passes
**19 cases, 2,364/2,364 assertions**. It proves hidden/selected
Legacy Stack measurement parity, final Row allocation handoff,
updated hidden deep Label text, wrong-axis Bar rejection and
absence of Scroll/Geometry writes, as well as a mandatory
pre-publication veto. The prior four-axis Window commit,
ABA and post-child terminal quarantine tests remain passing.
Both Demo builds pass **2/2**, and Ada SDK/Theme-boundary/C ABI
gates pass **6/6**. Independently rechecked SHA-256 receipts cover
all **five changed source/test files**, both unit-test binaries,
both Demo binaries and five focused/full/gate logs with **zero
hash mismatches**. The exact receipt is
`build/tmp/dd08-basics-stack-log-20261025/validation-final.json`
(SHA-256 **daec03a182ff5bfc491ee51d5330515083751b39d905acd1b25c8a0eb044d94c**).
No physical-display pixel, physical input or other-platform
acceptance is claimed.

**Exact next DD-08 resume:** connect this opt-in scalar path to the
*original* Window-owned Menu/main/sidebar + Stack hierarchy, rather
than enlarging standalone Widget publication. Window must capture
the nested log Viewport as its **second** exclusive retained Scroll
candidate, verify Bar-to-vertical-Context and exact ancestor
lifetime/revision/visibility, stage the log immutable measurement
*before* the enclosing Stack/Box solver, obtain its selected
Row allocation and perform width-corrective recapture off LCBS.
For hidden Basics pages, retain Label/Viewport/Bar **measurement-only**
witnesses without Geometry, scroll-axis or caret updates. Before
any publication, revalidate both candidate trees and root under
the original LCBS, match/preflight the distinct **four** Context
axes with one Multi_Guard, then commit axes and all Widgets
as one Window operation. Cover hidden/selected switch A/B/A,
cross-pair offset ABA, last-axis saturation, late deep Label and
Bar mutation, wrong leases, canceled/ambiguous release and the
post-child/pre-root quarantine. Keep default whole-root Legacy
until all these gates pass. The common hidden-inclusive
**256-node** Window budget remains; ~466-node full Demo,
seven-Viewport complete graph and physical/native pixels remain OPEN.

**2026-10-25 DD-08 two direct Window Scroll/Bar Rows —
bounded four-axis commit complete; whole Basics Demo OPEN.**
One Window now exclusively owns up to two exact direct root
Row(Scroll_Viewport, Scroll_Bar) candidates. Both Scroll_Bars must
retain their own Viewport's vertical axis; a single Row keeps the
previous path. Separate retained Box and Scroll.Prepared candidates
are captured under the same Window LCBS, measured off LCBS and
corrected for any final-width difference through exactly owned
candidate recapture/settlement. A two-Row Window preflights all
four distinct Scroll Context value/revision and geometry-capacity
witnesses under **one** ordered Multi_Guard before any write, commits
axis geometry once, then publishes both candidate Widget graphs and
the original Window root without a second publisher, callback or
Provider work under held locks. The warm cache also validates all
four published axis witnesses together. A partial root publication
failure terminally quarantines its Window.

**Final matching-source verification:** FreeBSD Debug and Release
`rake test` under independently owned Xvfb each pass **122/122
suites, 1,382 cases, 133,893/133,893 assertions**, zero failures,
errors or diagnostics, with both test processes and Xvfb servers
exiting 0. Final focused Default_UI_Density passes **18 cases,
2,354/2,354 assertions**; its isolated four-axis root-fault probe
also exits successfully and its own Xvfb server exits 0.
Comparisons prove the first Row's constrained/sidebar Grid
content and second Row's bilateral direct Label against Legacy
measurement, Geometry and all four axes, cross-pair offset A/B/A,
deep Label revision, warm-cache without Provider work,
wrong-second-axis Bar pre-Provider refusal and post-child/pre-root
terminal Window quarantine/retry refusal. Existing seven-pair
Scroll.Contract guard tests cover last-pair revision exhaustion,
duplicate/over-budget refusal, lock ordering and competing-axis
writer exclusion. Both Demo builds pass **2/2**, and Ada SDK/
Theme-boundary/C ABI gates pass **6/6**. All **six changed
source/test files**, two unit-test binaries, two Demo binaries
and five focused/full/gate logs independently match the SHA-256
receipt `build/tmp/dd08-dual-scroll-20261025/validation-final.json`
(SHA-256 **013fff262b4d1b7d1e18a064a95c6d6d202fe35d8e20d964dc4ca24b5c41ac7f**);
**zero hash mismatches**. Automated testing does not establish
physical/native pixels, input or other-platform acceptance.

**Exact next DD-08 resume:** extend the existing Stack/Box/Window
candidate ownership to the actual selected or hidden **eleventh
Basics Column child** Row(Scroll_Viewport(Label), vertical Scroll_Bar),
while retaining the previous ten-child Basics prefix. The real
Menu/main/sidebar Scroll is the first axis pair; the nested log
Scroll must be the second, captured and measured with its exact
parent, Bar lease and sibling witness. Hidden Stack pages may
retain text measurement but **must not write Scroll Context or
Widget Geometry**. Integrate immutable external Scroll measurements
and corrective recapture into the existing Box/Stack staging,
then use the *same* original Window LCBS and one two-pair guard
for full-root preflight, publication and ambiguity-safe settlement.
Prove selected/hidden parity, selection A/B/A, both axes A/B/A,
late deep Label/Bar mutations, wrong leases, bounded resource
release and post-child failure before broadening admission.
The Window remains bounded by **256 hidden-inclusive nodes**;
the approximately **466** full-Demo nodes, remaining mixed pages
and **seven Viewports**, physical/native pixel and other-platform
acceptance all remain separate OPEN gates.

**2026-10-25 DD-08 actual Basics bilateral log Scroll(Label) —
single-Viewport Prepared completed; full Demo OPEN.**
The existing Window owns a bounded direct Row(Scroll_Viewport(Label),
Scroll_Bar) where the Viewport has **both axes Scrollable**, exactly one
built-in visible Label child and a Bar retained on its own vertical Context.
Scroll_Viewport.Prepared uniquely owns the Label.Prepared candidate and
reuses the old immutable Scroll projection and Window-root publication;
the Window retains the original LCBS and one existing Multi_Guard axis pair.
No Provider work or callbacks occur under the root LCBS/axis guard, and
no new state owner, global mutex, planner, independent publisher or public
transaction API was introduced. Inner Label measurement is prepared
under unbounded constraints and only the Window's final commit publishes
Widget Geometry and guarded Scroll axes. Label/Viewport/parent cleanup
retains their existing ambiguous-failure quarantine ordering.

**Final matching-source verification:** FreeBSD Debug and Release owned-Xvfb
`rake test` each pass **122/122 suites, 1,381 cases, 133,882/133,882
assertions**, zero case failures, runtime errors or diagnostic failures;
both test processes and owned Xvfb servers exit 0. Final focused
Default_UI_Density passes **17 cases, 2,343/2,343 assertions** and its
independent Xvfb exits 0. Tests prove Legacy measurement, Geometry and
both-axis parity, deep Label revision, warm cache, horizontal/vertical
offset ABA, wrong-axis Scroll_Bar pre-Provider rejection and independent
post-child/pre-root terminal Window quarantine, preserving prior
Overview/Framework/Basics-control fault cases. Both Demo builds pass
**2/2**, and Ada SDK/Theme-boundary/C ABI gates pass **6/6**.
All **seven changed source/test files**, two unit-test binaries, two Demo
binaries and five focused/full/gate logs independently match the SHA-256
receipt `build/tmp/dd08-basics-log-20261025/validation-final.json`
(SHA-256 **62197b9ede92ef8739760a91ca0d533347ba7170f02698157422d216d734b86c**);
**zero hash mismatches**. No real-display pixel, physical input or
other-platform acceptance is claimed.

**Exact next DD-08 resume:** the *full* Basics Stack Column still has
**eleven children**: the previously admitted ten-control prefix plus the
now-independently-admitted log Scroll/Bar Row. The remaining problem is
**Window owner-complete two-Viewport integration**, not another Scroll
primitive: under the one original Window LCBS, admit both sidebar and
Basics log candidates with exact parent/Bar Context witnesses, arrange
selected and hidden Stack page measurements without hidden Scroll axes
or Geometry writes, supply nested Box's immutable measured Scroll result,
perform any final-width corrective recapture off LCBS, then acquire one
`Scroll.Prepared.Multi_Guard` over both distinct pairs (four axes).
Reject stale/cross-axis ABA, saturated last revision, unsupported topology
and ambiguous release *before* writing any child, and permanently
quarantine ambiguous post-child publication. Maintain the current
256-node hidden-inclusive limit; the approximately 466-node, seven-
Viewport complete Demo and physical/native pixel acceptance remain open.

**2026-10-25 DD-08 Basics control-prefix — FreeBSD Debug/Release automated-complete; full Demo OPEN.**
The sole Stack-owned Column may now match the first ten direct children of
real `build_basics_page`: six Labels, a two-Button Row, two Text_Fields and
one Hyperlink, in their original child order. The actual eleventh child
contains another Scroll_Viewport/Scroll_Bar axis pair and is **not** admitted;
appending it must reject the entire Window before Provider work. Hidden
Text_Fields retain their own measured paragraph inputs but publish no
Geometry/caret/native-cursor effects. Hyperlink's private Label and the
nested Button labels publish measurement-only under existing Box/Stack holds;
no new owner, lock, planner, global state or second Window publisher exists.
The full graph remains bounded by Window's existing 256-node budget.

**Final matching-source evidence:** FreeBSD Debug/Release full owned-Xvfb
`rake test` each pass **122/122 suites, 1,380 cases, 133,870/133,870
assertions** without failures, errors or diagnostics; native processes and
owned Xvfb servers all exit 0. Focused Default_UI_Density passes **16 cases,
2,331/2,331 assertions**. Both profiles prove hidden Legacy measurement/
Geometry parity, field/link/deep Button revision, warm cache, selection ABA,
the real Basics Scroll/Bar log Row's whole-root pre-Provider refusal/recovery,
and an independent post-child/pre-root terminal Window quarantine while
retaining the Overview/Framework fault probes. Demo builds pass **2/2**;
Ada SDK, Theme boundary and C ABI gates pass **6/6** across the profiles.
All **15 changed source/test files**, both test binaries, both Demo binaries
and five full/focused/gate logs independently match
`build/tmp/dd08-basics-controls-20261025/validation-final.json`
(SHA-256 **a88f65545027a50f844042be3a181202ae8ce046c2c9a391b46f46acf1909292**);
there are zero hash mismatches. These automated tests do not establish
real display pixel or physical input/other-platform acceptance.

**Exact next DD-08 resume:** design and prove the original Window-owned
bounded **second Scroll axis pair** needed by the complete Basics page's
eleventh log Row, including one Multi_Guard stable lock order, all-axis
revision/capacity preflight before any writes, hidden measurement without
Scroll Context or Geometry commits, ambiguity-safe resource settlement and
cross-axis/selection ABA. Keep the current ten-child prefix as a separate
verified shape until all eleven children and both Viewports are proven
together. Next reconcile the roughly **466** full-Demo nodes against the
current **256**-node Window budget and all seven full-Demo Viewport pairs
without widening guards prematurely. Other mixed pages, native pixels/input
and extreme-scale tests remain separate open gates.

**2026-10-25 DD-08 Framework-shaped Column Stack page —
FreeBSD Debug/Release automated-complete; full Demo OPEN.**
The original 2–12-page Stack now admits at most one exact built-in Column
page: either the prior Overview shape (1–9 visible direct Labels) or the
actual Framework shape (11 children: eight Labels, Buttons at positions
4 and 7, and a last Row containing exactly three Buttons). Other pages
remain direct Buttons. Stack owns the Column Box.Prepared, which owns the
Row Box.Prepared and every private Button/Label stage; the original Window
LCBS and single Scroll-axis guard still own the only root publication.
Hidden Column, nested Row, Buttons and Labels receive intrinsic measurement
without Geometry writes. Deep inner-Label revisions, parent/generation,
selection ABA, theme/scale and ownership are checked before every commit
or warm-cache reuse. An unsupported fourth Row Button or second nested Row
refuses the *entire* Window before Provider work; removing it restores
Prepared admission. The original Overview post-child/pre-root Window
quarantine probe is retained, with a separate Framework-specific probe.
No new global state, transaction API, scheduler, solver, lock or owner exists.

**Final matching-source evidence:** FreeBSD Debug and Release full
owned-Xvfb `rake test` each pass **122/122 suites, 1,380 cases,
133,825/133,825 assertions**, zero failures/errors/diagnostics; both
native test processes and owned Xvfb servers exit 0. Final focused
Default_UI_Density passes **16 cases, 2,286/2,286 assertions**.
The original Overview and separate Framework post-child/pre-root
quarantine probes each prove terminal refusal without retry. Demo
builds pass **2/2**; Ada SDK, Theme-boundary and C ABI verification
pass **6/6** across Debug and Release. All **ten** changed source/test
files, two unit-test binaries, two Demo binaries and five final
focused/full/gate logs independently match SHA-256 receipt
`build/tmp/dd08-framework-20261025/validation-final.json`
(SHA-256 **dc55459f54b2be2f5b766ae9ff360d86155dc54fcf555d4c7b98a19d77fcd267**);
verification reports zero mismatches. These checks do not establish
physical native input, pixel correctness or other-platform acceptance.

**Exact next DD-08 resume:** select and prove another *actual* Demo
mixed page shape beyond Overview and Framework. Preserve hidden-inclusive
Legacy parity, complete descendant retention and revision witnesses,
allocation-dependent correction, bounded release and root-quarantine
before widening admission. The current Stack still permits only one
bounded Column page among direct Button siblings; the real Demo's other
heterogeneous Column/Scroll_Viewport page roots remain whole-root Legacy.
Reconcile the approximately **466** full-Demo nodes against Window's
**256**-node limit and all **seven** Viewport axis pairs under the original
ordered Window Multi_Guard, including cross-axis ABA and failure preflight.
Collapsed/animating Expander, ambiguous deep release, extreme-scale stress
and physical native/pixel gates remain independently open. No second
publisher or application transaction is authorized.

**2026-10-25 DD-08 real Demo page-root inventory — next gate.**
`demo/guiyom_demo_pages.adb` `build_all` attaches twelve roots:
Overview (Column), Basics (Column), Text Editor (Column), Selection (Column),
Progress/Scroll (Column), List (Column), Images (Scroll_Viewport),
Layouts (Scroll_Viewport), Menus/Dialogs (Scroll_Viewport),
Theme (Row containing Scroll_Viewport and its bound vertical Scroll_Bar),
Tab View (Column), Framework (Column). A fresh 2026-11-01 constructor audit
corrects the historical Theme root-kind description: eight direct Column roots,
three direct Scroll_Viewport roots and one Row root, not twelve Column roots.
The recorded Theme66 remains historical census evidence, not a freshly verified
count under this source-only correction. Exact Demo source
`8a12ccb05e1fca38defb29645548bc6fcd51ce6d1b5102342233b75b170ec7ae`,
lines 2639–2650 and 2814–2820, assigns Theme_Page the Row shell. This does not
revise the historical whole-root466/content365 counts or qualify Theme admission.
Basics also nests a log Scroll_Viewport in a Row;
Progress/Scroll also nests a Scroll_Viewport. The earlier Overview-shaped
Label-only Column is one exact bounded proof, not a basis for increasing
the admitted page count without examining each complete descendant tree.
Viewport-root pages need separate existing Scroll candidate ownership and
all-axis preflight. Revalidate the seven-Viewport estimate against the entire
attached graph before assigning axis slots.

**Exact next implementation gate:** prove one additional actual Column-root
page shape with complete descendant ownership and hidden measurement-only
publication, allocation correction and stale/deep ABA rejection. Unsupported
mixed Rows, Text_Fields, Hyperlinks, Frames and Scroll trees remain whole-root
Legacy. Reconcile all twelve roots and Window's 256-node budget with the
full graph before claiming whole-Demo Prepared. This inventory is source
inspection only; no new native test acceptance is claimed.

**2026-10-24 DD-08 Overview-shaped Column Stack page -
FreeBSD Debug/Release automated-complete; full Demo OPEN.**
Stack.Prepared admits one **direct Column with 1–9 visible Label leaves**
replacing a Button among its existing 2–12 pages; all other pages are
Buttons. Nine direct Labels (including an empty Label) match the real
Demo **Overview** page's immediate topology, but the test fixture does
not instantiate the full Demo or its other eleven complex Columns.
Stack exclusively holds the selected/hidden Column Box.Prepared candidate.
The existing Box.Planning handles Column intrinsic measurement and
selected-page Geometry. A hidden Column is still measured with original
loose constraints, including every Label, but publishes no child/Column
Geometry or ordinary geometry cache. Its owner-local measurement-only
witness checks full Label revisions, visibility, scale, theme, LCBS
generation and parent. The existing Window LCBS and single Scroll-axis
Multi_Guard pair own the whole-root publication. Neither a second
solver/lock/state manager nor application-facing transaction is added.

**Evidence:** attached Window root with Menu, six settled Expander
groups, sidebar Scroll/Bar and twelve Stack pages compares every
hidden-inclusive Widget measurement/Geometry against Legacy, including
the Overview-shaped Column of nine Labels and an empty Label. Focused
Default_UI_Density passes **16 cases, 2,245/2,245 assertions**:
hidden Label mutation, selected Column, selection A/B/A, hidden warm
cache, last Expander title revision, Scroll ABA, unsupported nested
Row refusal before Provider work, removal/recovery and thirteenth
page/sibling refusal. The isolated post-child/pre-root fault probe
selects a Column(Label x2) at page 12 and proves terminal Window
quarantine without retry. Final matching-source FreeBSD Debug and
Release complete Xvfb suites each pass **122/122 suites,
1,380 cases, 133,784/133,784 assertions** with no failures,
errors or diagnostics; both Demo builds pass **2/2** and Ada SDK,
Theme and C ABI gates **6/6**. All nine changed source/test files,
two unit-test binaries and two full logs match independent SHA-256
receipt at build/tmp/dd08-column-20261024/validation-final.json
(SHA-256 95129b542f8678f8e5a424f97247ef29da8148d17d88d279d225d62b3a6e8adb).
Owned Xvfb servers exited. This is not physical GUI or pixel acceptance.

**Exact next DD-08 resume:** extend the same Stack-owned Box.Prepared
measurement-only stages from the one direct-Label Column to multiple
real Demo Columns (Overview, Basics, and further pages). First
inventory each page's direct Widget tags and nested Viewports, and
admit only shapes for which every hidden descendant can be measured
and lifecycle-held without Geometry writes or a second publisher.
Prove exact parent/child/provider constraints, allocation-dependent
corrections, late deep revision/selection ABA and ambiguous child
release before increasing admission. Whole-root Legacy remains
mandatory for unsupported mixed/nested page trees. The real Demo's
~466 hidden-inclusive nodes exceed Window's 256-node budget; its
seven Viewports exceed the single guarded axis pair. Establish a
measured bounded lifetime/resource plan, original Window-owned
ordered 1–7-pair Multi_Guard preflight, cross-axis ABA detection,
late constraints correction and terminal failure quarantine before
claiming complete Demo Prepared publication. Stable collapsed
Expander support, extreme-scale stress, and physical native/pixel
acceptance remain open.

**2026-10-24 DD-08 bounded 12-Button Stack page contract -
FreeBSD Debug/Release automated-complete; actual twelve-Column Demo OPEN.**
The existing Box-owned Stack.Prepared candidate now accepts **2–12**
direct Button pages instead of exactly two. Its fixed 12-slot
provenance records the exact count, active child and each page's own
and inner-Label revisions; all hidden pages still receive their
original loose-constraint typography measurement, but only the
selected visible Button receives Geometry. The original component-
wise maximum measure, staged Box recomposition, whole-root Window
LCBS publication and prior one-pair Scroll guard are unchanged.
Each child candidate settles before the held Stack and ancestor
Box; ambiguous settlement quarantines the original Window, without
partial publication, retry or new owner. No extra allocator,
transaction, lock or global cache was added.

**Validation and failure evidence:** the attached Window case now
composes all six real-sized navigation groups (6/5/6/8/6/2
Buttons), the final theme Button, Menu, Scroll/Bar and a **twelve-
Button content Stack**, including all hidden Button/Label
descendants. Legacy-vs-Prepared complete Widget-tree measurement/
Geometry, last-page selection, selection A/B/A, hidden page-11
typography mutation, axis ABA, animation fallback, last Expander
title revision, thirteenth direct page refusal (no Provider work),
subsequent recovery and unsupported navigation sibling all pass.
The existing isolated post-child/pre-root Window failure probe
also selects page 12 in a twelve-Button Stack; it proves terminal
Window quarantine without destructive retry. The old two-Button
Label_Presentation regression now exercises twelve valid
hidden-inclusive pages and refuses the thirteenth before shaping.
FreeBSD focused Xvfb: Label_Presentation **54 cases,
26,230/26,230 assertions**; Default_UI_Density **16 cases,
2,236/2,236 assertions**. Matching-source FreeBSD Debug/Release
full Xvfb suites **both pass 122/122 suites, 1,380 cases,
133,775/133,775 assertions**, zero failures/errors/diagnostics;
Demo builds **2/2** and SDK/Theme/C ABI tasks **6/6** pass.
All **five** changed source/test files, both test binaries and
both full logs match independent SHA-256 evidence in
build/tmp/dd08-stack-20261024/validation-summary-final.json
(SHA-256 321345999d03dff8df315a1b71534cedd959dc9457632c17791746027e7a1f86).
Both owned Xvfb servers were reaped. These checks do not establish
native physical input or pixel acceptance.

**Exact next DD-08 resume:** the real Demo Stack's twelve page
roots are **heterogeneous Columns**, not twelve Buttons. The
bounded Button-only candidate is intentional evidence for count,
hidden typography, selection and lifetime; it does **not** admit
real Column pages, arbitrary page content or the full Demo root.
Define and prove hidden-Column measurement-only candidate stages
that retain every page's descendants yet never write hidden
Geometry; extend the single Window owner to every supported
content page without a second layout commit. Before admitting the
real seven-Viewport, approximately 466-node graph, establish a
measured bounded allocation/retention plan beyond the existing
256-node admission ceiling and one ordered 1–7-pair Multi_Guard
with cross-axis all-or-nothing preflight, stale constraints
correction and terminal failure quarantine. Start with one exact
Column page and its hidden sibling while retaining whole-root
Legacy for all unrecognized page types, then widen only with
evidence. Validate revision saturation, scale/ABA stress,
ambiguous child release and native/other-platform acceptance
separately.

**2026-10-24 DD-08 bounded six-group sidebar navigation -
FreeBSD Debug/Release automated-complete; whole 466-node Demo
OPEN.** The single Window-owned exact root now accepts
Column(Menu_Bar, Row(sidebar-shell Row(Scroll_Viewport(
navigation Column), vertical Scroll_Bar), two-Button Stack))
where navigation is **one to six** settled, expanded
Expander groups, each with one title Label and one
1–8-Button content Column, followed by a final Button.
This includes the Demo's six group lengths **6/5/6/8/6/2**
and its theme toggle. Expander.Prepared retains the title
Label candidate and frozen theme/animation/geometry witness;
the original Scroll candidate's Box.Prepared owner separately
retains each Expander content Column and all Buttons.
The Box stage composes title and content measurements without
a second solver or independent child commit. The original
Window LCBS, exact Bar-to-Viewport Context lease, one-pair
Multi_Guard, guarded root publication and owner-local
failure quarantine remain unchanged. Collapsed/animating
groups, extra nodes, other content types and unsupported
subtree shapes still reject the entire Prepared root before
shaping, not just an Expander subgroup.

**Regression/validation:** the attached Window
Default_UI_Density scenario exercises one and six
expanded groups, all **hidden-inclusive Widget nodes**
(Menu headers, Expander titles, Buttons, their labels,
both Stack pages and the outer containers) against
Legacy Geometry/measure, narrowed allocation, provider-
free warm cache, axis offset A/B/A, a sixth-group title
mutation, an extra unsupported sibling, collapsed/active
animation refusal and re-expanded recovery. The existing
isolated root-fault probe now covers this navigation
composition, proving that a failure after child/axis
commit but before Window publication quarantines rather
than retries. FreeBSD Debug focused Xvfb passes **1/1
suite, 16 cases, 2,225/2,225 assertions**. Matching-
source FreeBSD Debug and Release full owned-Xvfb tests
each pass **122/122 suites, 1,380 cases,
133,760/133,760 assertions**, with zero failed suites,
assertions, errors or diagnostics. Both Demo builds pass
**2/2**; Ada SDK/Theme/C ABI tasks pass **6/6**.
All twelve modified/new source/test files, both binaries
and both full logs match independent SHA-256 evidence in
build/tmp/dd08-nav-20261024/validation-summary.json
(SHA-256 6e16be6b8a813eb805f7eaca4c8bfb34367352276b3f16cb6ad081749ba99592).
Both owned Xvfb servers were reaped. These tests do not
establish native pixel or physical-input acceptance.

**Exact next DD-08 resume:** extend the same Window root
candidate to the actual twelve-page Stack, including
hidden pages, while keeping all unsupported page layouts
on whole-root Legacy. The full Demo has seven Viewports
and approximately 466 hidden-inclusive nodes; its
current 256-node admission budget and one-pair Window
guard cannot yet own the complete graph. Before widening
admission, define and verify one bounded lifetime/
allocation plan, all 1–7 pairs in the original stable-
order Multi_Guard, cross-axis final preflight, late
constraints correction, no partial publication and
failure quarantine. A separate stable collapsed-Expander
measurement/admission path and uncertain title-release
fault injection remain necessary; actively animating
Expander roots still use Legacy. Validate full Demo
navigation/Stack/native acceptance and scale/ABA/revision
saturation, rather than assuming this six-group pilot is
whole-Demo Prepared completion.

**2026-10-24 DD-08 bounded main-area sidebar Scroll root -
FreeBSD Debug/Release automated-complete; real 466-node Demo
remains Legacy.** Window now
accepts one exact hidden-inclusive root:
Column(Menu_Bar, Row(sidebar-shell
Row(Scroll_Viewport(Column(2x3 Button Grid)), vertical Scroll_Bar),
Stack(two Buttons))). The existing Box.Prepared candidate owns the
three nested Box levels and Stack/Bar Widgets; Window continues to own
the separate Menu and Scroll candidates. Exact root admission checks
the complete parent/tag/visibility/factory/generation/revision graph
and Bar-to-Viewport vertical Context lease before Provider work.
The first candidate passes Scroll's frozen scalar measurement and
original child constraints through the Box chain; final Scroll
allocation is resolved by the existing Box.Planning stages, without
a new solver or mutable state owner. A different final width causes
off-LCBS Scroll re-capture and corrective content measurement.
The intrinsic Viewport measurement remains the original
pre-allocation value, distinct from its corrected child rectangle.
Any changed scalar envelope, stale ancestor, mismatched Bar lease or
axis revision blocks the entire root before publication. The Window
then publishes Menu, Box ancestors/Stack, Bar, Scroll subtree/axes and
Window through one LCBS and one existing Multi_Guard pair. The
original direct root Row/Scroll and unrelated routes remain intact.
No application-facing transaction contract is introduced.

**Failure/acceptance evidence:** one new attached Window
Default_UI_Density case checks exact Legacy Geometry and measurement
across eleven representative Widgets, one hidden-inclusive two-page
Stack, warm-cache with no additional Provider computations, Scroll
offset A/B/A, a page selection change and a same-tag Scroll_Bar
deliberately bound to the horizontal axis. The latter fails
whole-root admission without Provider work or partial Scroll writes.
The existing isolated post-child/pre-root commit fault probe now
also covers Menu/main/sidebar Scroll and proves terminal Window
quarantine without destructive retry. FreeBSD focused
Default_UI_Density passes **1/1 suite, 15 cases, 2,202/2,202
assertions**, zero failures, errors or diagnostics. Matching-source
FreeBSD Debug and Release full Xvfb tests each pass **122/122
suites, 1,379 cases, 133,737/133,737 assertions** with no
failed suites, assertions, errors or diagnostics. Both Demo builds
pass **2/2**, and the Ada SDK, Theme and C ABI verification tasks
pass **6/6** across the two profiles. All seven exact changed
source/test files, both test binaries and both native gate logs
match their SHA-256 records under
build/tmp/dd08-main-scroll-20261024/validation-summary.json
(SHA-256 35b30b0a1923fa9769eb0cabe80ee1e78bd99bbb6d61cb3bb622ff9dde375986).
Both owned Xvfb servers were reaped. Native pixel/physical input,
other-platform and whole-Demo acceptance are not implied.

**Exact next DD-08 resume:** keep the single Window LCBS/commit
owner and extend the bounded capture/measure/projection plan to
the real sidebar navigation Column and Expander subtree, then
the complete 12-page Stack (including hidden pages) while
preserving measured legacy parity and all resource-release
quarantine obligations. The real Demo currently contains seven
Scroll_Viewports, requiring one sorted 1–7-pair Multi_Guard for
all axes at once, and approximately 466 nodes against the existing
hidden-inclusive 256-node budget; do not merely lift the limit
without a measured, failure-bounded resource plan. Incomplete
subtrees must continue through whole-root Legacy rather than
partial Prepared publication. Retest extreme-scale/concurrent
ABA, revision saturation and native acceptance separately.

**2026-10-24 DD-08 Window-owned exact sidebar Scroll/Bar atomic
root - FreeBSD Debug/Release automated-complete; full Demo
remains OPEN.** For the first bounded
Window shape Row(Scroll_Viewport(Column(2x3 Button Grid)),
Scroll_Bar) as its **sole direct root child**, Window owns the
original Box candidate, a separate nested Scroll candidate and
one original root LCBS. Exact admission also proves that the
second sibling is a vertical Bar retaining a lease on the
first sibling Viewport's actual vertical Scroll Context, not an
equal-valued or unrelated horizontal Context. The original
Scroll.Prepared identity comparison reads retained state only;
it introduces no global registry, lock, task, manager or
new SDK surface. The Box retains its original children and
publishes the Bar/Row only through a guarded Window-specific
variant; standalone Box/Viewport publishing still refuses
this nested shape. Direct-Window Scroll and unrelated Box,
Form, Grid and Menu routes remain unchanged.

**Publication and failure model:** the ordered Window
candidate prepares the initial Scroll measurement off LCBS,
passes one exact constraints witness into existing Box.Planning,
and obtains the final Viewport rectangle. If it differs,
Window settles the first Scroll candidate *off LCBS*,
recaptures/reprepares the true-size candidate, and checks that
its resulting viewport envelope matches the previously
allocated Box. A mismatched envelope rejects the whole
prepared root, without incremental Widget or axis writes.
Uncertain intermediate candidate settlement is terminal
Window quarantine; the outer cleanup path does not retry
a potentially consumed ownership release. For a fresh
root, Window takes its LCBS once, rechecks all retained
Widget/axis/bar witnesses, acquires one pair of its existing
1–7-pair Multi_Guard, preflights both axis geometries/revisions
and publishes Bar, Row, Column/Grid/buttons, Scroll axes and
Window Geometry as one callback-free root commit. Axis
mutexes and root LCBS are released before completion/
settlement. Unexpected post-child/pre-root failure uses
the preexisting terminal quarantine. Warm-cache reuse
revalidates exact Bar lease, Box child metadata, nested
Viewport contents and both axis revisions.

**Regression:** the new attached Window fixture captures
Legacy Row/Viewport/Column/Grid/six-button/Bar geometry
and both Scroll snapshots at a narrowed real child width
and nonzero vertical offset, compares them against the
prepared publication, checks unchanged warm cache,
forces Scroll offset A/B/A then repeats parity, and
rejects a same-shape Bar intentionally bound to the
horizontal axis before any partial commit. The existing
isolated common-root fault probe now also injects a
failure after child/Scroll axis publication but before
root commit for the sidebar Scroll/Bar and confirms
quarantine prevents re-publication without falsely
claiming resource rollback. Debug focused Xvfb
Default_UI_Density passes **1/1 suite, 14 cases,
2,192 assertions**, including four successful isolated
fault subprocesses. Matching-source FreeBSD Debug and
Release owned-Xvfb complete suites each pass **122/122,
1,378 cases, 133,727/133,727 assertions**, with zero
failed suites/assertions, errors or diagnostics.
Demo builds pass **2/2**, and Ada SDK/Theme/C ABI verification
tasks pass **6/6** across profiles. The original twelve
modified source/test files, two test binaries and both
full gate logs match independent SHA-256 records in
build/tmp/dd08-window-nested-20261024/validation-summary-final.json
(SHA-256 af2d8957e5f339c9bc18a65f9ea460c2968a95e12412d8e8d801bda329ce0d1f).
All owned Xvfb servers were reaped. Native pixel, physical input
and other-platform acceptance remain separate gates.

**Exact next DD-08 resume:** migrate this proven sole
Window-owned Row to the supported sidebar-shell Row
beneath the existing main-area Column(Menu_Bar,
Row(sidebar-shell, page Stack)) without multiplying
independent subtree commits. Extend the current Window
candidate's borrowed owner/parent and axis vector so
all admitted Scroll Viewports share one 1–7-pair
Multi_Guard. Verify every Scroll_Bar binding and the
complete hidden-inclusive Widget graph under one root
LCBS, with scalar measurement/late allocation across
nested Box ancestors, final all-axis preflight,
legacy parity, warm-cache reuse and failure quarantine.
Do not admit real navigation Expanders, twelve pages,
the 466-node Demo beyond the 256-node bound, other
unsupported owners or native hardware acceptance
before separately proven. This narrow complete root
is **not** whole-Demo Prepared admission.

**2026-10-24 DD-08 nested Scroll scalar handoff -
FreeBSD Debug/Release automated-complete; Window atomic commit
OPEN.** The existing Box.Prepared now captures one explicitly enabled
exact visible Row(Scroll_Viewport, Scroll_Bar), with the Viewport at
position one, and retains its ordinary child holds. It never owns
the independently captured Scroll_Viewport.Prepared candidate.
The Box exposes only value-level child constraints, accepts one
frozen Viewport measurement with an *exact constraints witness*,
and uses its original Box.Planning to derive the Viewport's final
rectangle. Stage mismatch, repeated measurement supply and a
premature normal Box publication reject before any Widget/axis write.
The Scroll candidate now composes its viewport intrinsic measure
and size policy entirely from captured inputs, and compares its
captured rectangle against the Box-computed final rectangle. A
narrower final width requires a new off-LCBS Scroll preparation;
the old candidate cannot silently be reused.

**Regression/failure evidence:** the new Default_UI_Density case
uses the real Row(Scroll_Viewport(Column(2x3 Button Grid)), Scroll_Bar)
fixture with padding, spacing and grow weight. It compares the
Box's scalar Viewport allocation against Legacy, proves that the
initial wider candidate is unsuitable, then recaptures the final
width and checks legacy-corrected Column/Grid Geometry and
Viewport measurement parity. A mismatched child measurement
constraint, double supply, standalone Box publish and parent Row
A/B/A all reject; no partially changed Widget geometry is
observed. FreeBSD Debug focused: **1/1 suite, 13 cases,
2,182 assertions**. Matching-source FreeBSD Debug and Release
Xvfb full rake test each passes **122/122 suites, 1,377 cases,
133,717/133,717 assertions**, with no failed suites/assertions,
errors or diagnostics. Both Demo builds pass **2/2**; Ada SDK,
Theme and C ABI verification tasks pass **6/6** across both
profiles. Both owned Xvfb servers were reaped. The SHA-256
receipts independently verify all five modified source files,
both test binaries and both native gate logs under
build/tmp/dd08-sidebar-scalar-20261024/validation-summary.json
(SHA-256 a362ed403ab8bad69aac20d819806e37126e045453af3276913f974b49888d58).
This is scalar staging, **not** Window publication or completed
whole-Demo Prepared layout.

**Exact next DD-08 work:** extend the original Window-owned
bounded root candidate/ordered container plan to retain the
separate nested Scroll candidate alongside its Box candidate,
with original parent, lifetime, axis and Scroll_Bar-to-Viewport
context witnesses. Compose the corrected content measurement
against final Box allocation; if the final-width remeasurement
changes Box's derived rectangle, re-stage the entire candidate
off LCBS or reject to whole-root Legacy without writing anything.
Under one Window LCBS, acquire the existing bounded 1–7 pair
Multi_Guard, verify all root/descendant and axis ABA/revision
witnesses and *all* candidate geometry admissibility, then commit
every child/axis and the root once before releasing locks and
running completion callbacks. Test warm-cache, native-sized
Legacy parity, overflow/negative/revision-saturation veto,
concurrent mutation and ambiguous release quarantine.
The current 256-node limit, actual Expander navigation Column,
12 hidden-inclusive Stack pages and 466-node real Demo remain
outside this candidate-only slice. Do not add a second
transaction, mutable global owner, or per-subtree publication.

**2026-10-24 DD-08 nested sidebar Scroll candidate parent/lifetime
stage - FreeBSD Debug/Release automated-complete; Window nested
publication OPEN.** The existing
Scroll_Viewport.Prepared capture records an explicit actual immediate
parent and child position under the original effective root LCBS;
the specific Row/Box topology must be validated separately by Window
admission before publication.
Its direct-window mode still requires the Viewport as the sole direct
root child. The nested candidate records exact parent position,
layout revision and factory/lifecycle checks and uniquely retains
both Viewport and parent Row. A nested parent hold is settled only
after every descendant and Viewport obligation succeeds; an uncertain
release preserves the upstream Row hold and is never retried.
The original paired Scroll snapshot/revision and the candidate's
nested Grid/Column preparation are reused without a new solver or
owner. **Nested publish is explicitly barred** by the existing
candidate's paired-axis gate until one Window owns the entire tree
and the already implemented bounded Multi_Guard is connected.
No nested candidate may perform an independent axis/Widget commit.

The new Default_UI_Density fixture uses a real
Row(Scroll_Viewport(Column(2x3 Button Grid)), Scroll_Bar), capturing
the sibling position under its true Row and measuring the nested
candidate off LCBS. It verifies fresh capture, complete readiness
without publication, both Widget lifetime holds and their exact
return to baseline, rejection of parent revision changes and
parent A/B/A, vertical Scroll offset A/B/A, unsupported sibling
position and fresh recovery. FreeBSD Debug focused
Default_UI_Density: **1/1 suite, 12 cases, 2,175 assertions**;
matching-source FreeBSD Debug and Release owned-Xvfb rake test
each passes **122/122 suites, 1,376 cases, 133,710/133,710
assertions**, zero failed suites, assertions, errors or diagnostics.
Both Demo builds pass **2/2**, and Ada SDK, Theme and C ABI
verification tasks pass **6/6** across both profiles.
All owned Xvfb servers were reaped; exact three-source,
test-binary and native-log SHA-256 receipts match
build/tmp/dd08-sidebar-parent-20261024/validation-summary.json
(SHA-256 7a3f10d2050e958c7d2b3749cf0f18e3f92c669a8134dd189edd73c7fb40edc7).
The real Demo sidebar is not this Grid fixture: it retains
Expander/navigation Column and a twelve-page content Stack.

**Exact DD-08 continuation:** implement a two-phase,
width-correct scalar Scroll content measurement and late allocation
from the enclosing Box.Prepared sidebar-shell Row. Do not reuse
root-sized constraints as final child constraints: the existing
legacy Viewport performs a corrective measure when its constrained
width changes. The Window, not Box.Prepared, must own the Scroll
candidate; Box keeps only an external scalar measurement/allocation
slot to avoid a cyclic package/resource owner. Stage the bound
Scroll_Bar alongside the Viewport, then under the one Window LCBS
acquire the existing 1–7 Viewport Multi_Guard, preflight every
Widget and axis witness/geometry and commit all supported descendants,
axis states and final Window geometry as one callback-free publication.
Prove full Legacy geometry parity, warm-cache behavior, ABA and
ambiguous-release quarantine before admitting nested Scroll.
Only then address actual sidebar Expanders, hidden-inclusive twelve
pages, 466 descendants versus the current 256 cap, and native/cross-
platform acceptance. Whole Demo remains Legacy until complete.

**2026-10-24 DD-08 coherent seven-Viewport Scroll axis guard -
FreeBSD Debug/Release automated-complete; nested sidebar Prepared
still OPEN.** The measured Demo has seven independent
Scroll_Viewports (14 Context axes). The original Scroll.Prepared
two-axis Pair_Guard cannot be acquired sequentially for multiple
Viewports: overlapping Window publishers would have no single global
Scroll lock order or all-axis admission. Instead the existing
Scroll.Prepared owner now provides a bounded one-to-seven-pair,
no-allocation task-affine Multi_Guard. Each borrowed Context must remain
alive through guard release; all identities and duplicates are validated
**before any mutex is acquired**. Up to 14 exact state mutexes are
locked in one strict address order, regardless of caller Viewport or
horizontal/vertical pair order, and unlocked in the captured reverse
order. The guard snapshots each immutable state+revision and checks the
complete batch against expected values, detecting any axis ABA.
Geometry publication preflights both extents for each of 14 axes and
all owner-local revision capacities before changing even the first,
preserving no-op semantics, with no observer callbacks, global lock,
extra task,
independent Scroll state or new SDK API. The original single-Viewport
Pair_Guard path is unchanged.

**Regression/failure evidence:** new Scroll_Contract fixture uses the
full seven pairs in reverse order and verifies coherent snapshots,
14-axis geometry publication/revisions, equal-value no-op,
A/B/A offset rejection, negative last-pair value rejection,
last-axis saturated revision rejecting earlier valid changes,
duplicate Context identity before lock acquisition, eight-pair
budget refusal, empty-set refusal, duplicate acquire/release errors,
automatic release after exception and exclusion of a concurrent
offset writer. Matching-source FreeBSD Debug and Release owned-Xvfb
rake test each passes **122/122 suites, 1,375 cases,
133,702/133,702 assertions**, with zero failed suites, assertions,
errors or diagnostics. Both Demo builds pass **2/2**; Ada SDK, Theme
and C ABI checks pass **6/6** across the two profiles. All owned Xvfb
servers were reaped. Exact three-source/test-binary/native-log and
consumer-gate SHA-256 receipts are saved in
build/tmp/dd08-multi-scroll-20261024/validation-summary.json
(SHA-256 7c3eb859f2ba06af7f843a2e97e482d7823c30bc7c8c1eef9204f58b4f1f6e08).
Native pixel/physical input and other-platform acceptance are not implied.

**Current safety boundary:** this is the required Scroll owner guard
for a future Window-wide candidate, **not** Window integration itself.
Scroll_Viewport.Prepared still requires a single direct
Window-owned Viewport; a nested sidebar Scroll and the twelve-page
content Stack still force the whole Demo through Legacy. No
subtree-by-subtree publication or independent axis commits were
introduced.

**2026-10-24 guard handoff:** validated nested parent/position capture,
lifetime ownership and a Row(Scroll_Viewport(Column/Grid), Scroll_Bar)
candidate-only fixture are now covered by the latest checkpoint.
The exact uncompleted handoff is width-correct Box scalar measurement,
late Viewport allocation and Window-owned 1–7 paired-axis root commit;
real navigation Expanders, hidden pages and the 466-node Demo remain
outside Prepared admission.

**2026-10-24 DD-08 bounded Menu/main-area Row/sidebar-shell/two-page
Stack composition - Debug/Release automated-complete; full Demo root
OPEN.** In the directly Window-owned Column(Menu_Bar, main-area Row),
the second Row may now contain one
visible sidebar-shell Row with two directly supported leaves and one
exact two-Button Stack. This is the measured Demo's immediate main-area
topology, **not** its actual sidebar Scroll_Viewport or twelve-page
content Stack. The existing Window alone owns the full-root
publication authority; each Box retains its own nested Box candidate,
the nested Stack uniquely retains its Buttons and owned Labels, and the
Window still retains the independent Menu_Bar candidate. There is no
separate root transaction, extra lock or parallel layout solver.
A single witnessed exact-shape predicate bounds third-level Box
admission and warm-cache reuse to this Menu/main Row shape only.

**Measurement and failure model:** the Stack prepares both Buttons
(including the hidden one) once outside LCBS, then composes its saved
intrinsic envelope against the later nested Box constraints using only
values; no repeated Provider work. All descendants and final Window
Geometry/measure/pending state publish only after whole-root
lifecycle, revision, generation, factory, theme/scale and retained
candidate freshness validation. Unknown Label release in the nested
Stack quarantines the Stack/main Row/Column/Window ancestry, with no
destructive retry; an independently safe sidebar-shell sibling may be
settled. Unsupported nested Scroll, an unsupported page shape or a
third outer Column child rejects *the whole root* before Provider work.

**Automated regression:** a directly Window-owned three-level
Menu/main-area fixture checks full Legacy/Prepared geometry and
measurement parity for ten tracked main-area nodes and all eight
Menu nodes, warm-cache reuse without Provider recompute, selected
page 1 to page 2 and back, hidden-page mid-Provider revision ABA,
fresh whole-root recovery, and unsupported nested Scroll/third-child
fallback. Existing direct/nested Menu checks are retained. Two new
isolated retained/consumed resource-release-failure processes verify
the nested Stack lifetime chain and no later destructive retry.
Matching-source FreeBSD Debug and Release Xvfb full rake test each
passes **122/122 suites, 1,374 cases, 133,687/133,687 assertions**
with zero failed suites, assertions, errors or diagnostics. Both
Demo builds pass **2/2** and Ada SDK, Theme and C ABI gates pass
**6/6**. All six direct/nested/main retained/consumed quarantine
subprocesses pass within both profiles; each owned Xvfb is reaped
after its complete gate. Exact eight-source hashes match the built
test binary and native log receipts in
build/tmp/dd08-main-area-20261024/validation-summary.json
(SHA-256 8d6d5bed718f24e2dde3ac3dfbed0c9128e25783f79419181b8e5cf1eca55519).
Native pixel/physical input or cross-platform acceptance for the new
scaffold is **not** established by this Xvfb gate.

**Exact next DD-08 work:** admit the *actual* sidebar-shell
Row(Scroll_Viewport(Expander/navigation Column), Scroll_Bar) with its
paired axis evidence, and compose it into the existing Window
owner-complete candidate. The live Demo also has a **twelve-page
hidden-inclusive Stack** and **seven Scroll_Viewports**; it still
exceeds the **256-node** bound at **466 Window descendants**.
Before whole-root admission, establish deadlock-free multi-Viewport
axis locking, every hidden page's measurements, exact ownership for
currently unsupported Expander/Flow/Tab/DnD and other page Widgets,
and measured bounded resource accounting. Never publish partial
subtrees or bypass LCBS/DCTR/EBRA. Native pixel/physical-input,
other-platform acceptance and generic Legacy subtree rollback remain
OPEN.

**2026-10-24 DD-08 Window-owned outer Column -> exact first Menu_Bar
Prepared bridge - both-profile automated-complete; whole Demo root
OPEN.** The Window now admits one directly owned visible
Column containing one or two direct children, with the first an exact
Menu_Bar -> Row -> three Menu_Item_View/Label pairs (eight Bar nodes).
The Window uniquely retains the Menu_Bar candidate; Box.Prepared retains
the Column and ordinary child hold and accepts only the Bar's immutable
measure plus final allocation rectangle. Existing Box/Menu scalar
planners govern both Legacy and Prepared. Three Label resources prepare
off LCBS; the sole Window LCBS validates and publishes the entire root
and its final Window state. Separate Menu snapshots/popup Window are
unchanged. No extra lock, mutable global state, public API, independent
root solver or application transaction was introduced. The root Box
warm-cache path explicitly validates the nested Menu and sibling; Scroll
capture is not widened to admit Menu trees.

**Regression and failure evidence:** the direct eight-node and nested
Column/Menu/one-Label sibling fixtures compare Legacy and Prepared
Geometry and measured values, verify no Provider operations under
Window LCBS, zero recompute/create on warm cache, mid-Provider sibling
ABA refusal with fresh retry, and hidden Menu header and third Column
child fallback before Provider work. Both direct and nested retained/
consumed Label-destruction subprocesses pass, preserving the complete
Menu/Row/Header/(Column)/Window lifetime chain without a destructive
retry. FreeBSD focused Debug Label_Presentation passes **1 suite,
54 cases, 26,212 assertions**, zero failures. Matching-source full
FreeBSD Debug and Release Xvfb rake test each passes **122/122 suites,
1,374 cases, 133,673/133,673 assertions**, no failed suites, cases,
assertions, errors or diagnostics. Both Demo builds pass **2/2**;
Ada SDK, Theme and C ABI verification passes **6/6** across profiles.
All four direct/nested retained/consumed quarantine subprocesses pass
inside both full suites. The owned Xvfb server was reaped after each
profile. Matching source (eight production/test files) and exact
test-binary/native-log SHA-256 receipts are stored at
build/tmp/dd08-nested-menu-20261024/validation-summary.json
(SHA-256 cbff18df8a7c23c33b659bb90039e6f305b959fd82095094debbfea5285ebcd8).
No native Menu_Bar pixels/physical input or other-platform acceptance
is claimed by this Xvfb matrix.

**2026-10-24 continuation:** the bounded main-area Row/sidebar-shell
Row/two-Button Stack stage is now the current checkpoint above.
The live Scroll/Bar/sidebar Expander tree and twelve-page content Stack
are still OPEN, as are seven paired-axis witnesses and resource budgeting.
Do not mistake this bounded scaffold for whole-Demo Prepared admission.

**2026-10-23 DD-08 exact direct Window Menu_Bar eight-node Prepared
bridge - automated-complete; outer Demo root OPEN.** One sole directly
Window-owned Menu_Bar now admits an exact visible inner Row with three
visible Menu_Item_View headers and one Label per header. Menu_Bar and
Menu_Item_View share one pure scalar Planning owner each with their
original Legacy on_measure/on_arrange. The existing Box.Planning drives
the row. Only three Label.Prepared stages shape text (off LCBS);
Window owns the sole durable Menu_Bar candidate. It exclusively retains
Menu_Bar, Row and each Header, while each Label stage uniquely retains
its Label and typography. The full eight-node Geometry, measurements,
and final Window pending state publish under **one existing Window
LCBS**, only after exact root/child identity, lifecycle, generation,
revision, factory, theme and scale checks. Warm-cache reuse also rejects
retiring, reparented or text-Provider-rebound Row, Header and Label nodes. Menu_Bar's Snapshot and
separate popup Window remain wholly outside the layout candidate and
continue to use existing Menu_Bar/Window ownership. No speculative
plugin, additional lock, application transaction, public SDK/API or
second layout arithmetic authority was introduced.

**Focused regression and failure models:** a real Window-owned eight-node
fixture compares each Legacy and Prepared measured result/Geometry,
checks Provider operations happen outside Window LCBS, warm-cache reuse
with no repeated shaping, mid-Provider sibling text ABA and fresh
whole-root recovery, and hidden-header refusal before Provider work.
The shared scalar fixture verifies capped border, finite-width
measurement, zero/narrow allocation and logical (scale-independent)
dimensions. Two separate retained/consumed resource-destruction
subprocesses demonstrate that an uncertain Label release leaves
Header, Row, Menu_Bar and Window lifetime holds quarantined, with no
destructive retry. Direct Menu_Bar is now a bounded Prepared root;
**the real Demo's Menu_Bar is inside an outer Column**, so the full
466-node, seven-Scroll Demo still selects whole-root Legacy.

**FreeBSD validation:** both Debug and Release final-source Xvfb
rake test passes **122/122 suites, 1,374 cases, 133,664/133,664
assertions**, no failed suites/assertions, errors or diagnostics.
Both isolated Menu_Bar retained/consumed quarantine subprocesses
pass in the full suites. Ada SDK, Theme and C ABI gates **6/6**,
Demo builds **2/2**, and prior-path Form/fallback/Scroll/titled-Scroll
XCB scale/DPI matrix **32/32** all pass. All 32 receipts have matching
binary, test source, supervisor source and native log SHA-256; exact
test/gate/source provenance is in
build/tmp/dd08-menubar-20261023/final-validation-summary.json
(SHA-256 129e51ae061048c4ad3333b3649538902cee7ee17e53b1bfebc1935b8b2b9eb3).
The XCB matrix covers previously admitted shapes, **not** native
Menu_Bar pixels/physical input; those and other-platform acceptance
remain open.

**2026-10-23 handoff completed 2026-10-24:** the nested
Column/Menu_Bar composition is now covered by the bounded current
checkpoint above. The full 466-node Demo remains whole-root Legacy;
the exact next work is the main-area/sidebar/Stack owner and multi-
axis atomic-publication extension, not repeating Menu capture.

**2026-10-23 DD-08 actual twelve-page Demo runtime census -
automated-complete; whole-root Prepared admission OPEN.**
A temporary, non-SDK Ada child of Widget was compiled with the real Demo
builder under owned FreeBSD Xvfb. It traversed the initialized Widget
children under one root LCBS after build_window, without running an event
loop or altering the Demo/source tree. The main layout contains **466
Widgets (467 including Window)**, **30 exact runtime tags**, and has
**9 levels of descendants** below the main layout. The entire content
Stack contains **366 Widgets** (the Stack itself plus all 12 page
subtrees); the twelve pages total **365**, including hidden pages.
The page counts in declared order are: Overview 10; Basics 20; Text
Editor 7; Selection 33; Progress/Scroll 49; List 7; Images 23;
Layouts 56; Menus/Dialogs 28; Theme 66; Tab View 46; Framework 20.
Further owner samples: Menu_Bar subtree 8, main-area Row subtree
457, sidebar Column subtree 87. Selecting Framework instead of
Overview leaves the root at **466** and content Stack at **366**.

**Independent architectural blockers:** current Window Prepared
admission has a fixed **256-node hidden-inclusive cap**, exceeded by
**210** before even counting the Window. It also does not admit the
outer Menu_Bar/Menu_Item_View composition, sidebar Expanders, Flow,
Text_Editor, List_View, Demo Tab_View, Menu_View/Separator and the
custom DnD Boxes; some other instances exceed the exact supported
nested-shape limits. The Demo has **7 Scroll_Viewports**, so the
existing single two-axis Scroll pair guard cannot be used as the
sole simultaneous axis witness for a whole-Demo root. All twelve
hidden content pages must still be measured by the existing Stack,
not discarded to manufacture admission. A larger numeric bound,
single active-page shortcut or subtree-by-subtree Prepared commit
cannot solve these ownership and atomicity gaps.

**Verified census provenance:** 30 tag counts sum to 466; 12 per-page
counts sum to 365; 1 main Column + 8 Menu_Bar-subtree + 457
main-area-subtree = 466. Test-only code, compiled probe, full native
run, and hashes are stored in
build/tmp/dd08-full-demo-census/validation-summary.json
(SHA-256 a3741486d69a697f7c28e76f5a82f87df108fa54084cb27cbb6f4973160c9495).
The probe intentionally exits its isolated process after measurement;
it is a structural census, not pixel/input or teardown acceptance.
All production source remains unchanged since commit 0fbcc54f.

**Post-census resume:** direct Menu_Bar and first-child nested
Column/Menu_Bar have now been staged as bounded Window roots (see the
latest current checkpoint). Full Demo remains Legacy because the
main-area/sidebar and hidden pages, other Widget owners, node
budget and seven Scroll axes still lack one owner-complete candidate.
Resume at the main-area Row/sidebar/Stack, not at this census.

**2026-10-23 DD-08 exact Layouts Scroll_Viewport -> eleven-sibling Column
bridge - automated-complete; whole Demo Window root OPEN.**
A directly Window-owned, horizontally Constrained / vertically Scrollable
Scroll_Viewport now admits the same exact ordered eleven-child Layouts
Column previously validated directly under Window: title, Frame(Column/Label),
Row of three Buttons, two-Label Column, Form(Label/Text_Field/Combo_Box),
2x3 Button Grid, Stack-controls Row, hidden-measuring two-Button Stack,
Split title, horizontal and vertical two-Button Split_Panes. The existing
title/2x3-Grid Scroll route remains admitted without behavior changes.
This reproduces the real Layouts page **inside a standalone Window fixture**,
not the entire Demo Window tree.

**Authority/ownership:** one existing Window LCBS and both paired Scroll
axis revisions guard the same whole-root callback-free commit, including
all descendant Geometry, Scroll extents/offset and final Window state.
The Scroll candidate retains Viewport; an independent Box.Prepared retains
Column and all non-Form descendants; one Form.Prepared uniquely retains the
nested Form and its cells. Frozen Box/Form planning supplies the constrained
width/unbounded height intrinsic measure and content-rect projection before
the original Form allocation pass. No additional planner, mutex, application
transaction, mutable global state or public API was added. The unchanged
hidden-inclusive 256-node admission, exact parent/visibility/lifecycle,
generation, child/theme/scale and split-divider revision witnesses protect
the original whole-root fallback boundary. Text_Field's standalone cache
now validates three intermediate ancestors for this Scroll->Column->Form
route, still under the exact boundary. Uncertain Form resource release
quarantines parent Box/Column/Viewport holds; neither cleanup nor publication
is retried across that uncertainty.

**Regressions:** direct and Scroll-wrapped fixtures compare **38 Widget
Geometry and measure results** with Legacy. The Scroll-wrapped case checks
vertical overflow, zero horizontal offset, scrolled content origin at
offset 16, zero Provider compute/create work on warm cache, ABA on both
Scroll axes, Grid/Form/Frame/Stack/Split/hidden-depth mutation and
retirement/preflight refusal, and recovery after stale candidates.
Two isolated retained/consumed Form-cell teardown subprocesses verify
the complete Window->Scroll->Column->Form hold chain remains quarantined
without retry. The previous direct Layouts and Scroll-Grid/title failure
regressions remain exercised.

**Matching-source FreeBSD evidence:** Debug and Release Xvfb rake test
each pass **122/122 suites, 1,371 cases, 133,653/133,653 assertions**,
no failures, errors or diagnostics. Ada SDK, Theme and C ABI checks
**6/6** and Demo builds **2/2**; existing prior-path XCB Form, fallback,
untitled Scroll and titled Scroll scale/DPI matrix **32/32**, with source,
binary and native log SHA-256 receipts validated in
build/tmp/dd08-scroll-layouts-20261023/final-validation-summary.json
(SHA-256 b6ac62f3c08b1c74b2bb8f8289832a8197c1555caadf3a3449a3d9252f9eb86d).
This native matrix is *not* pixel/physical-input acceptance of the
eleven-sibling Layouts Scroll.

**Next DD-08 work moved to the census/resume above:** the actual Demo's
outer Column(Menu_Bar, main-area Row(sidebar Scroll/Bar, 12-page Stack))
requires additional owner-complete stages, more than 256 accounted
nodes, and multiple coherent Scroll-axis witnesses. The real full
Demo is still Legacy; this Scroll-owned Layouts milestone alone
does not grant whole-Demo Prepared publication.

**2026-10-23 DD-08 contiguous Layouts eight-sibling Stack bridge -
automated-complete; entire Demo root OPEN.** The immediately Window-owned
Column Box.Prepared now exclusively retains an exact visible Stack with
two Button children alongside the existing title, Frame(Column/Label),
three-Button Row, two-Label Column, two-row Form(Label/Text_Field/Combo_Box),
2x3 Grid and Stack-controls Row. Stack.Prepared owns the two Button/Label
candidate lifetimes without an additional lock, package-global state or
reverse Box dependency. It measures **both** Buttons even while one is hidden
with legacy Stack loose child constraints, max component-wise natural envelope
and parent size-policy composition. Only the selected visible child receives
relative allocation/Geometry; the hidden Button publishes measurement only,
leaving its old Geometry untouched. Exact selection, both Button/Label
revisions, visibility, generation and theme/scale guard freshness/warm cache
reuse under the original hidden-inclusive 256-node whole-root preflight.
No Provider callbacks or releases occur under LCBS, and the Window still
publishes the final root Geometry/measure/pending state in one validated
commit. Wrong/third hidden child, nested Stack or deeper Form/Box shapes
remain whole-root Legacy. Both retained and consumed uncertain Stack/Label
release keep Stack and parent Box holds quarantined, without retry.

**Specific regression:** the bounded fixture now has the actual Demo
Layouts *first eight direct siblings*, tracking **31 public Widget nodes**.
It compares every node's Legacy and Prepared Geometry/measure, verifies
hidden Button measurement without arrangement, first/second selection,
unchanged warm cache reuse, Stack selection A->B->A and hidden Button
content ABA, unrelated Grid/Frame/Form ABA, fresh recovery, an extra hidden
Stack Button rejected before any Provider work, shared 256-node
hidden-inclusive admission, later Provider create failure and deep Grid
Button retirement. Two additional isolated Box-owned Stack resource-failure
probes (retained/consumed) pass; prior Box/Grid/Frame/Form/Scroll failure
cases remain in the full suite.

**Matching-source FreeBSD verification:** Debug and Release Xvfb
rake test each pass **122/122 suites, 1,369 cases, 133,595/133,595
assertions**, with zero failed suites, assertions, errors or diagnostics.
Ada SDK/Theme/C ABI checks **6/6**, Demo builds **2/2**, native XCB prior
Form/Legacy fallback/untitled and titled Scroll scale-DPI regressions
**32/32** (scales 1,2; text DPI 96,144). All 32 receipt source/binary
and native log hashes were independently verified. Evidence:
build/tmp/dd08-stack-20261023/validation-summary.json,
SHA-256 d94457c349796fe247770f2e1c57312cdaae46fd6a13e660592f6a74b88b7a86.
The XCB cases are **prior-path regression only**, not native pixel/input
acceptance of the newly admitted eight-sibling Layouts shape.

**Exact next DD-08 resume:** the ninth Layouts sibling is an ordinary
title Label (already supported); the tenth and eleventh siblings are the
horizontal and vertical Split_Pane. Inspect their current two-child
measurement, min/size constraints, split-offset/drag revision, allocation,
theme/scale and lifetime invariants; admit only the exact bounded Demo
shape under the existing directly Window-owned Box candidate. Preserve
whole-root freshness/ABA, one child-resource owner, no callbacks under LCBS,
ambiguous release quarantine, and Legacy geometry parity. Do not reimplement
split arithmetic or add another Window layout scheduler/transaction.
Subsequently prove the page Scroll viewport and *actual outer*
Window/Menu_Bar/sidebar Scroll/content Stack graph, including the content
Stack's **twelve measured pages (hidden pages included)**; this fixed
two-Button Stack candidate does not admit it. Native pixels/input,
other-platform acceptance and generic Legacy subtree atomicity remain OPEN.

**2026-10-23 DD-08 real Layouts contiguous six-sibling Form bridge -
automated-complete; entire Demo root OPEN.** A sole directly Window-owned
Row/Column Box.Prepared now admits **one visible direct Form sibling** beside
its supported Label, Frame -> Column/Label, Row, Column and exact 2x3 Grid.
The existing Window-owned Form candidate vector exclusively retains the
Form and its Label/Text_Field/Combo_Box cells; Box.Prepared does not depend
on Form.Prepared, own its resources or add a parallel Form solver. Under the
original whole-root 256-node hidden-inclusive preflight, the Window captures
the exact child-parent/boundary witnesses, prepares Form natural/finite-width
measurement first, supplies only the immutable result to Box.Planning, then
hands the actual Box-computed allocation back for Form's original final
column/cell pass. Candidate freshness, Form membership/row roles, revisions,
retirement and theme/scale witnesses gate one Window LCBS publication of all
children before the root Geometry/measure/pending commit. Form resources
settle **before** their parent Box; either retained or consumed ambiguous
Form destruction quarantines Window and leaves the parent's lifetime hold
intact. No public API, Protocol transaction, second mutex/state or
Form.Prepared <-> Box.Prepared dependency cycle was introduced.

**Exact regression:** the synthetic sole Window child Column now matches
the *contiguous real Demo Layouts title -> Frame(padded Column/Label) ->
three-Button Row -> two-Label Column -> Form(two Label/value rows with
Text_Field and Combo_Box) -> 2x3 Button Grid* prefix. All **25 tracked
public nodes** match Legacy geometry and measurements, including cache reuse,
off-LCBS Provider callbacks, Grid/Frame/Form revision ABA despite restoring
scalar values, fresh recovery, an unsupported hidden second Form or third
nested Frame Box before any Provider operation, shared hidden-inclusive
256-node refusal, injected later Provider creation failure and deep Grid
Button retirement. Two **new** independent-process Window-owned Form
retained/consumed destruction probes pass, verifying no retry and no parent
Box release; all existing nested Box, Frame, Grid, Form and Scroll fault
probes remain in the full suite.

**Matching-source FreeBSD verification:** Xvfb Debug and Release rake test
each pass **122/122 suites, 1,369 cases, 133,585/133,585 assertions**,
zero failed suites, assertions, errors or diagnostics. SDK, Theme, C ABI
**6/6**, Demo builds **2/2**. Native XCB prior Form/Legacy fallback/
untitled Scroll/titled Scroll scale-DPI regression **32/32** across the
matching Debug/Release test binary and source hashes, but **not** physical
pixel/input acceptance of this new six-sibling path. Receipts and hashes:
build/tmp/dd08-form-box-20261023/validation-summary.json
(SHA-256 f23fe1a1e977556448691ecc89e5c37e6db30da01358c9336a2cd45c17657a30).

**Exact next DD-08 resume:** in the actual Layouts page, the seventh
Stack-controls Row can already be owned by the immediate Box. Its eighth
Stack must *measure all of its children including hidden pages* to preserve
the stable envelope, but arrange only its selected visible child. Inspect
Stack's existing scalar planning, selection/generation and lifetime model;
identify the smallest bounded Window/Box-owned Prepared staging boundary
for that **next contiguous prefix**, with one owner per child resource,
full 256-node whole-root admission, theme/scale and selection ABA,
provider-failure recovery, ambiguous release quarantine and Legacy parity.
Do not skip hidden pages or claim partial publication. Subsequently admit
the remaining title and two Split_Panes, then the actual page Scroll,
outer Menu_Bar/sidebar Scroll and twelve-page root Stack (whose hidden pages
must also be measured) before declaring the real Demo Prepared.
Physical XCB pixels/input, Linux/Windows/macOS acceptance and generic
Legacy subtree rollback remain OPEN.

**2026-10-23 DD-08 real Layouts Frame -> Column bridge -
automated-complete; intervening Form and actual Demo root OPEN.**
The existing directly Window-owned Row/Column Box.Prepared exclusively
owns an exact visible **Frame -> one Row/Column -> supported leaves**
nested candidate as another bounded sibling alongside the already
admitted direct Grid. Frame.Prepared now owns the Frame's original
theme/border/size-policy scalar constraints, revision/ABA and one
retained immediate-child witness; its parent Box.Prepared alone owns
the nested Row/Column Box.Prepared candidate and its live typography.
The Frame derives pure inner constraints and allocation from the same
Frame scalar arithmetic used in Legacy layout. All candidate preparation,
measurement and post-publication completion run outside LCBS; the Window's
original hidden-inclusive **256-node whole-root** admission, ordered
publication, callback-free LCBS root commit, and terminal quarantine
rules remain unchanged. This uses no Frame.Prepared -> Box.Prepared
dependency, separate solver, shared transaction API, mutable global
state, second lock, or Protocol primitive.

**New specific regression:** the prior synthetic sole Window Column now
includes the *real Demo* Frame -> padded Column -> Label structure,
followed by a three-Button Row, two-Label Column and an exact 2x3
Button Grid, with a title Label first. Legacy geometry/measurement parity
covers all **20 tracked** Widget nodes; warm reuse, Grid row-weight ABA,
Frame-inner-Column same-valued spacing ABA, and deep Button retirement
reject stale root publication while Provider callbacks remain off LCBS.
An unsupported hidden third Box inside the Frame's Column and a hidden
Form sibling each reject the entire Prepared root **before** Provider
creation or compute, without partial publication. The shared 256-node
admission includes the extra Frame Column plus hidden siblings and
private Button/Label descendants. A later Grid Provider creation failure
also leaves existing root/child Geometry and resource counts intact,
with a fresh explicit recovery pass. Two *new* isolated Frame/Box
retained/consumed destroy failures preserve uncertain nested candidate
and parent holds with no retry; prior nested Box/Grid/Scroll faults stay
in the canonical tests. The actual Layouts page includes an intervening
Form and additional siblings, so **no real Demo root is declared Prepared**.

**Matching-source validation:** owned FreeBSD Xvfb Debug and Release
full tests each pass **122/122 suites, 1,369 cases and 133,581/133,581
assertions**, zero failed suites/assertions/errors/diagnostics, including
new Frame/Box fault subprocesses. Native XCB 32 combinations and SDK/
Theme/C ABI/Demo build final source gates are tracked in
build/tmp/dd08-frame-box-20261023/validation-summary.json
(SHA-256 eb73d72d0b6d62645b19c58e6df8bc0d24c34895404e3e17c4bc7deeed1f0f9d).
The matched-source XCB 32/32 receipts cover prior Form/Legacy fallback/
Scroll paths, **not** new physical Box/Frame/Column pixel/input
acceptance. SDK/Theme/C ABI **6/6** and Demo builds **2/2** pass.
Physical pixel/input and non-XCB native acceptance remain OPEN.

**Exact next DD-08 resume:** the actual contiguous Layouts page prefix
requires **title -> Frame(Column/Label) -> Row -> Column ->
Form(Label/Text_Field/Combo_Box) -> Grid** in one sole Window Column
fixture before outer Window/Row/sidebar Scroll/Stack migration.
The Form remains unsupported when it is a Box sibling because
Form.Prepared already depends on Box.Prepared for Form-cell Boxes.
Do not introduce a reverse Box.Prepared -> Form.Prepared dependency.
First identify the smallest cycle-free *existing owner* or bounded
scalar handoff that can stage this one Form sibling, preserving Form's
distinct constraint projections, one owner for each child resource,
whole-root 256-node and revision/ABA checks, ambiguous cleanup and the
original Window final LCBS commit. Fail all unsupported deeper Form/Box
trees before Provider work. Then prove Legacy parity, predecessor
preparation failure, deep retirement, warm cache and release quarantine
before considering the Demo's still-open Menu_Bar, sidebar Scroll,
all-pages-measuring Stack, split panes, generic Legacy subtree rollback,
native pixels/physical input and other-platform acceptance.

**2026-10-23 DD-08 directly Window-owned Box -> Grid composition -
automated-complete; actual Demo mixed Form/Frame and Stack bridge OPEN.**
An existing Window-owned Row/Column Box.Prepared now exclusively owns a
direct exact 2x3 Button Grid.Prepared candidate in **any bounded direct
sibling slot (1..256)**, alongside independently owned Labels, exact
Frame -> Label, immediate Row/Column and supported controls. Grid.Prepared
retains all six Button/Label descendants and their typography resources;
the parent Box alone determines its allocation, then Grid stages its cells
off LCBS, and the existing Window publishes all children under its original
root LCBS before committing root Geometry. Ordered child capture, complete
revision/ABA and retirement witnesses, the shared 256-node **hidden-inclusive**
full-root budget, ambiguous release quarantine and no-retry obligations are
preserved. Form-owned and deeper Box Grid children stay ineligible: their
different staged constraints are not silently approximated or measured early.
No Form.Prepared/Box.Prepared or Frame.Prepared/Box.Prepared package cycle,
second planning engine, new mutex/state, Protocol transaction
or public application API was introduced.

**Exact bounded demonstration:** one synthetic sole-Window-child Column
contains title Label, exact Frame -> Label, three-Button Row, two-Label
Column and a fifth-sibling 2x3 Button Grid (the *same real Demo sibling
kinds*, but **not** its complete six-sibling prefix: the actual Frame has
a nested Column and an intervening Form). Reference Provider tests prove
legacy vs prepared Geometry and measurements for every root, container
and direct child, warm cache reuse, off-LCBS callbacks, Grid row-weight
ABA during unrelated Label shaping, unchanged whole-root publication and
fresh recovery, hidden unsupported Form preflight/fallback, and deep
Grid Button retirement without Provider retry. 230 extra hidden direct
Labels bring the whole topology to 258 nodes while the Column still has
only 235 direct children: admission rejects the *Grid descendants* before
any Provider operation. Injected second Layout creation failure after the
title candidate and inside the Grid leaves previous geometry and resource
counts unchanged, with fresh explicit recovery. Process-isolated Box-owned
Grid retained/consumed destruction failures **2/2** preserve exact Grid
and Box lifetime holds and never retry uncertain cleanup. Previous nested
Box, Grid, Scroll and Form failure models continue in the full suite.

**Final verification:** owned Xvfb FreeBSD Debug/Release full rake test
each pass **122/122 suites, 1,369 cases, 133,575/133,575 assertions**,
zero failed suites/assertions/errors/diagnostics; exact source build and
new Grid candidate quarantine probes pass in both profiles. Existing
native XCB display-scale/text-DPI regression **32/32** across the two
profiles remains passing (these native receipts cover prior Form/fallback/
Scroll paths, **not** a new live-Window Box/Grid pixel/input acceptance).
Ada SDK, Theme, C ABI checks **6/6**, Demo builds **2/2**.
Evidence: build/tmp/dd08-box-grid-20261023/validation-summary.json
(SHA-256 38dee019a3b2555e6d22d76d4888642dfb44d3e700d0a2bad0070e9b2f4657b3).

**Exact next DD-08 resume:** use the just-admitted Box-owned Grid owner
as the stable component and address the *earlier* Layouts siblings:
real Frame -> Column -> Label and the Form with Text_Field/Combo_Box
currently invalidate the whole-Box candidate. Identify one cycle-free
shared owner/staging boundary using existing Window, Frame, Form and Box
packages, with scalar constraints and unique child lifetime settling;
prove whole-root Legacy parity, prior-child prepare failure, full
256-node preflight, ABA/retirement and ambiguous release in a Window/
Column fixture of the **contiguous actual title -> Frame -> Row ->
Column -> Form -> Grid** prefix. Do not claim a partial prefix as
whole-root publication. Only after that can the actual nested
Window/Column/Row/sidebar Scroll and all-page-measuring Stack bridge
be considered. Generic Legacy rollback, native pixels/input and
other-platform physical acceptance remain OPEN.

**2026-10-23 DD-08 real Demo host audit and titled Scroll resource-failure isolation -
automated-complete; real Demo Prepared root OPEN.** The actual
demo/guiyom_demo.adb Window contains a main Column with a Menu_Bar and
main Row. That Row contains the sidebar-shell Row (a separately owned
Scroll_Viewport -> sidebar Column and a Scroll_Bar) and the content Stack.
The Stack owns twelve page Widgets, selects Overview initially, and
measures *all* children including hidden pages for its stable envelope.
The Layouts page itself is a Scroll_Viewport -> Column with **eleven**
ordered mixed siblings: a title Label, Frame -> Column -> Label,
three-Button Row, two-Label Column, Form with Text_Field/Combo_Box,
2x3 Button Grid, Stack-controls Row, Stack, another title Label,
and two Split_Panes. This is a source-inspected actual host topology,
not a newly admitted Prepared candidate.

Existing Box.Prepared supports only one nested Row/Column owner;
Scroll_Viewport.Prepared owns only the exact sole-Window-child
Constrained/Scrollable Scroll -> Column -> optional Label plus 2x3
Grid shape. Window's shared admission still refuses Menu_Bar and
Stack, and the Demo sidebar Scroll cannot be treated as that root
shape. Skipping hidden Stack pages would change its envelope and
violate the root publication contract. Thus the **real Demo remains
whole-root Legacy**, and deepening Box alone or publishing a partial
prefix as a successful root is not a valid DD-08 completion.
No production Widget, owner, API, lock, task, or Protocol transaction
was added during this bounded audit.

The prior exact titled Scroll candidate had one unproven ambiguous
release: its title Label.Prepared owns independent paragraph resources
after the nested Grid owner. Canonical Reference Provider tests now
exercise **eight process-isolated failure modes**: original Grid and
new *title* candidate- or Window-owned releases, each retained or
consumed. The title fault is injected on the final seventh
candidate-owned Layout destruction, not the total fourteen live
Widget/candidate layouts. All four added title modes preserve the
original failure: candidate failure retains its exact Viewport/resource
lifetime and refuses settlement or disposal retries; Window-owned
failure quarantines the whole Window and refuses further root work.
No Provider operation is repeated after the ambiguous failure,
and shaping callbacks run outside LCBS. Original Grid release
gates remain unchanged.

**Matching-source FreeBSD validation:** owned Xvfb Debug and Release
rake test each pass **122/122 suites, 1,368 cases and
133,560/133,560 assertions**, zero failures/errors/diagnostics.
Native XCB display/text-scale receipts pass **32/32** across
profiles, Form, mixed Demo Legacy fallback, untitled and titled
Scroll/Grid. Ada SDK, Theme and C ABI verification pass **6/6**;
Demo builds pass **2/2**. Additionally, the **actual Demo**
Debug/Release binary each creates the named native X11 Window
and keeps its event loop alive until intentional test termination;
the owned Xvfb is reaped. This is **startup evidence only**, not
Prepared root admission, pixel/input acceptance or graceful
shutdown proof. Exact source, binary, native-log and receipt hashes:
build/tmp/dd08-demo-host-20261023/validation-summary.json
(SHA-256 82d39a70eaf06799f46c98b79e4ac21ca9007364419ba6e0d07da6bef13b5ec1).

**Exact next DD-08 resume:** choose one *actually present* bounded
heterogeneous child boundary in the Layouts page, initially the
Column-owned 2x3 Button Grid alongside its earlier Frame, Row and
Form siblings; test what its existing Grid.Prepared owner can capture
without a Box -> Form dependency cycle or inventing a second solver.
Start by proving whole-sibling admission, constraint projections,
hidden-inclusive 256-node budgeting, revisions and ABA, deep
retirement, ambiguous cleanup, and failure-before-root publication
on a synthetic **sole Window/Column** host of that exact fragment.
Only then consider bridging the real outer Window Column/Row,
sidebar Scroll and all-pages-measuring Stack; do not claim the
real Demo is Prepared until the entire root and all hidden pages
are validated and can be committed under one original LCBS
boundary. Full Demo migration, generic Legacy subtree rollback,
native pixels/physical input and non-XCB acceptance remain OPEN.

**2026-10-23 DD-08 bounded nested Box.Prepared ownership -
automated-complete; actual mixed Demo host OPEN.** Existing Box.Prepared
now captures exactly one further Row/Column Box.Prepared child, both under
Window and inside an existing Form cell. The outer Box is the sole candidate,
typography-resource and retained-lifetime owner for that immediate child:
it sequences preparation, allocation, freshness, publication, completion
and settlement. Window retains final-root commit authority and the original
256-node hidden-inclusive admission. Third Box levels, nested Form-in-Box,
unsupported widgets and unproven Demo shapes are rejected before Provider
work. No Box/Form cycle, second layout owner, new lock, global state,
scheduler, public transaction API or speculative Guiyom.Protocol type was
introduced. Original paired Scroll guard and whole-root Legacy fallback
remain intact.

**New verified composition/failure cases:** one Window hosts
Form -> Row -> Column -> Frame -> Label alongside independent
Column -> Row -> Button. Both nested stages match Legacy geometry and
warm cache, survive independent changes, same-valued spacing ABA and
reversed root sibling order, reject hidden nested Form or third Box
without partial publication and recover a fresh candidate. The
Reference Provider Form/Box tester now admits the supported second Box,
rejects a hidden third level with no Provider create/compute, and
retire-tests the second Box *during* an off-LCBS compute callback: the
Window defers the prepared root with unchanged previous Geometry.
A separate process injects failure after nested-child publication
before root commit, proving terminal Window quarantine and no retry.
Further process-isolated retained and consumed typography destruction
failures prove the original Box retains uncertain nested lifetime and
refuses a second settlement/disposal or Provider call. Existing
Form/Grid/Scroll resource, lifetime and revision gates remain in the
canonical suites.

**Matching-source FreeBSD evidence:** owned Xvfb Debug and Release
rake test each pass **122/122 suites, 1,368 cases and
133,556/133,556 assertions**, zero failures/errors/diagnostics, exit 0.
Native XCB **32/32** focused receipts pass in both profiles at display
scales 1/2, text DPI 96/144, for direct Form, mixed-Demo Legacy fallback,
untitled Scroll/Grid and titled Scroll/Grid. Each receipt checks real
backend/scales, exact test source and binary hashes, exit 0 and owned
Xvfb reap without cleanup errors. Ada SDK, Theme, C ABI verification
**6/6**, Demo builds **2/2**. Evidence:
build/tmp/dd08-nested-20261023/validation-summary.json
(SHA-256 949956148c7682c0154568f37f23d33c4df2813d56f6a0f6af72d2d9d680e69a).

**Exact next DD-08 resume:** examine the actual Demo
Window -> main Column -> Row -> content Stack admission boundary,
then identify the smallest *existing* Prepared owner capable of one
contiguous Layout/Frame/Row/Scroll prefix among the eleven mixed Layouts
children. Admit nothing until exact parentage, revision/ABA, retirement,
resource ambiguity, bounded depth/work, callback-free commit and
whole-root rejection can be proved. The real Demo host, arbitrary
Stack/Form/Box trees, isolated title-resource ambiguity, Legacy subtree
rollback, physical pixel/input and non-XCB native acceptance remain
**OPEN**. GUI applications still use ordinary Widget APIs with no
transaction begin/commit.

**2026-10-22 DD-08 Window-owned ordered candidate staging —
automated-complete; nested heterogeneous child ownership OPEN.**
After the shared 256-node hidden-inclusive structural admission gate,
Window_Impl now captures an ordered **non-owning** root-child
container plan. Its bounded entries record exact Window child position,
pointer and input revision plus a borrowed candidate pointer for each
supported Box, Form, direct Grid, or Scroll_Viewport. Existing
Box.Prepared, Form.Prepared, Grid.Prepared and
Scroll_Viewport.Prepared candidates remain sole lifetime and typography
resource owners. No separate ownership graph, allocator, manager, global
state, lock, task, public API or Guiyom.Protocol package was introduced.

The same plan dispatches all four root-container **off-LCBS preparation**
and **under-LCBS freshness checks** in actual root sibling order. Box,
Form and direct Grid also use its single callback-free unpaired
publication path; Scroll publication retains the existing task-affine
paired-axis mutex guard and Window root commit. Box/Form post-publication
completion uses the same plan, outside LCBS. The Window explicitly
clears borrowed candidate aliases **before** any candidate settles or
disposes, including uncertain release paths; durable original owner
slots still retain ambiguous resources for Window quarantine. Planning
arithmetic remains with the existing child owners, including
Box.Planning; no competing layout solver was added.

**New composition fixture:** one Window with a Form-owned
Row -> Frame -> Label and an independent Column -> Button proves
both owner stages can commit against legacy geometry, reuse warm
cached presentation, rebuild after separate sibling edits, reject an
unsupported hidden nested Form inside the Row without partial root
Geometry publication, recover fresh admission, and accept **reversed
Column/Form root order** with the same owners. Existing Reference
Provider mid-compute Form/Scroll ABA, retirement, resource-failure,
revision-capacity, and ambiguous-release/quarantine suites remain
in the full regression. No generic arbitrary-tree transaction is
claimed, and this deterministic composition fixture does not
claim an injected Provider callback of its own.

**Final-source evidence:** FreeBSD Xvfb Debug and Release each pass
**122/122 suites, 1,367 cases, 133,537/133,537 assertions** with
zero errors, failures or diagnostics. Native XCB passes **32/32**
(8 titled Scroll, 8 untitled Scroll, 8 mixed-Demo whole-root Legacy,
8 Form; display scale 1/2 and text DPI 96/144 across two profiles).
Receipt source/binary/log SHA-256, observed XSETTINGS scale, host
exit 0, reaped Xvfb and no cleanup errors are verified. Ada SDK,
Theme boundary and C ABI verification **6/6**, Demo builds **2/2**,
isolated post-child/pre-root Window quarantine probes **4/4**.
Evidence: build/tmp/dd08-composable-stage-20261022/validation-summary.json
(SHA-256 feeb18514d7d240d0ba3d156c8c7cee690b66389893dfcab3301550ee81074af).

**Exact next DD-08 resume:** move the same child-stage sequencing
and lifetime/provenance witness into **one nested existing owner**
(e.g. Box.Prepared or Form.Prepared) without a cyclic
Box.Prepared -> Form.Prepared dependency, and prove one
heterogeneous nested composition with stale/retirement/ABA,
ambiguous resource cleanup and no-partial-publish. Keep bounded
depth/work and the original Window LCBS/paired Scroll guard.
Unproven nested Form-in-Box, actual Demo
Window -> Column -> Row -> Stack with eleven mixed Layouts children,
title-resource ambiguity, pixels/physical input and non-XCB
native acceptance remain OPEN. Do not introduce a common Protocol
type without demonstrated reuse across owners.

**2026-10-22 DD-08 shared bounded Window descendant admission —
automated-complete; composable Prepared candidate stages OPEN.**
Window_Impl now shares one bounded structural descendant admission path for
direct and Form-owned Row/Column/Frame leaves, Form cells, and both direct
and Scroll-owned 2x3 Grid Button/Label descendants. Exact parentage,
root LCBS generation, factory, lifecycle, revisions and **one total
256-node budget including hidden descendants** are checked before
candidate capture; Grid children are counted once even when reached
through Scroll. The earlier duplicated per-shape admission loops and
repeated leaf-tag lists have been removed. The Window still owns all
admission and final commit authority; existing Box/Form/Grid/Scroll and
leaf Prepared candidates retain their exclusive resource and lifetime
ownership. No new package, task, lock, cache, global mutable state,
DCTR/EBRA authority, SDK/C API or app transaction API was introduced.

No extra subtree shape was silently admitted. In particular,
Form.Prepared currently owns Box.Prepared child candidates, but
Box.Prepared does not own Form.Prepared candidates: hidden nested
Form under a Form-owned Box **must** select whole-root legacy before
Provider work rather than be cast as a leaf or assigned a resource
without a proven owner. Direct/mixed Form-owned Box/Frame and
Window-owned Scroll/Column/Title/Grid paths share the new validation
while retaining their old exact parent and topology constraints.
New regression cases assert no Provider create/compute, no geometry
changes and no partially published root for unsupported hidden
Form-in-Box and extra Scroll Column sibling. Existing Form frame
relocation/hidden/ABA/retirement/256-versus-257 budget, direct Grid,
Scroll two-axis ABA and release quarantine tests remain in the full
suite.

**Final-source verification:** FreeBSD Xvfb Debug and Release each
pass **122/122 suites, 1,366 cases, 133,529/133,529 assertions**,
zero failures, errors or diagnostics; native XCB scale acceptance
**32/32** (8 titled Scroll, 8 untitled Scroll, 8 mixed-Demo legacy
fallback, 8 Form, display scales 1/2 and text DPI 96/144 across
both profiles), with owned Xvfb reaped, native exit 0 and exact
source/binary/log hashes. Ada SDK/Theme/C ABI checks **6/6** and
Demo builds **2/2** pass. Receipt:
build/tmp/dd08-child-plan-20261022/validation-summary.json
(SHA-256 17970f3f6cc21857915aeb5c7fe6d16924b6392c41658427b8f732b9a51f43f7).

**Exact next DD-08 resume:** complete one *candidate ownership and
staging* seam, beyond this admission-only traversal: remove a real
duplicated Window child capture/prepare/commit decision using existing
Prepared owners and the common Box.Planning scalar value solver.
Test at least one supported Form-owned Box/Frame composition and
one nested Scroll/Grid composition across fresh/stale, retirement,
resource failure, paired-axis ABA and whole-root publication gates.
Do not introduce cyclic Box.Prepared -> Form.Prepared dependencies or
claim a general recursive layout before ownership and callback-free
commit can be proved. All unproven trees, including the real
Window -> Column -> Row -> Stack host with eleven mixed Layouts
children, remain whole-root legacy. Isolated ambiguous title-resource
cleanup and independent physical/native input/pixel/other-platform
acceptance remain OPEN.

**2026-10-22 DD-08 common Window-owned Prepared publication gate —
automated-complete; generic subtree planning remains ACTIVE/OPEN.**
Application callers do not manage layout transactions. The existing
Window_Impl owner now has one LCBS-protected captured-root provenance
guard reused by paint-cache freshness and post-Provider publication,
and one final root measure/Geometry/pending commit reused by all
currently admitted direct and nested Scroll candidates. Nested
Scroll additionally retains its existing task-affine two-axis guard.
The direct Grid/Box/Form/leaf and Scroll child publishing branches
still own their widget-specific candidates and resource accounting:
no speculative Protocol helper, global state, new lock, task, queue,
public API or alternative Window execution owner was added.

**Failure-model closure:** the Window records when *any* child
publication begins, not only the Scroll branch. Unexpected failure
after that point quarantines Window and retains uncertain candidate
ownership; it never settles or retries a partly committed root as
ordinary stale work. Four isolated exit-86 probes (direct Grid and
Scroll/Grid, Debug and Release) inject a fault after descendant
Geometry publication but before Window root commit. All prove old
root Geometry, changed descendant Geometry, terminal quarantine and
no second publication. Test-only injection is owned by the exact
Window and uses no mutable package/global state. Expected pre-commit
revision/Theme/lifecycle rejection remains retryable only under the
existing fully prevalidated candidate contracts.

**Final-source validation:** FreeBSD Xvfb Debug and Release each pass
**122/122 suites, 1,366 cases and 133,525/133,525 assertions**,
zero failures, errors and diagnostics. Native XCB scale receipts
**32/32** pass (8 titled Scroll, 8 untitled Scroll, 8 mixed-Demo
legacy fallback, 8 Form; display scale 1/2, text DPI 96/144, both
profiles). All XCB receipts validate true backend, observed scales,
host exit 0, reaped Xvfb, empty cleanup errors, matching source,
binary and log SHA-256. Ada SDK/Theme/C ABI verifiers pass **6/6**,
Demo builds **2/2**, isolated fault exits **4/4**.
Evidence: build/tmp/dd08-generic-publication-20261022/validation-summary.json
(SHA-256 af3e8934bd3914406e92bc827f6bc65ff33ab824533f14aac92a32fceefd6690).

**Still OPEN:** Legacy Widget.arrange can mutate some descendants
before a later child fails, although an incomplete root paint is
withheld. These paths are **not generically transactional** and must
not be advertised as such. Exact eligible tree shapes still use
separate Window dispatch and concrete Prepared candidate stages.

**Exact next DD-08 resume:** establish the smallest bounded
composable prepared **child plan** using existing Window, Box/Form,
Grid and Label candidate owners. Replace one real redundant
shape-specific eligibility/capture/dispatch decision (not an invented
type universe), with explicit child position, generation, complete
resource ownership and measure constraints; demonstrate one mixed
Box/Form composition and one Scroll case, stale ABA/retirement,
prepared-resource ambiguity and no-partial-publish. Preserve
legacy fallback for unproven trees and the 32 native XCB regression
controls. Only after common composition is tested consider extracting
a genuinely shared operation to Guiyom.Protocol. The actual Demo
Window -> Column -> Row -> Stack and eleven mixed Layouts children,
title cleanup isolation, physical pixel/input and other-platform
native acceptance remain separate OPEN gates.

**2026-10-22 DD-08 bounded titled Scroll root — automated acceptance
complete; actual Demo host/contiguous prefix OPEN.** The previous
sole-Window-child Constrained/Scrollable Scroll_Viewport -> Column ->
2x3 Button Grid candidate additionally admits exactly one **visible direct
title Label preceding** that Grid. Both children are captured with exact
position/count, generation, revision, factory, theme, geometry and paired
Scroll witnesses under the original Window LCBS. The existing Label.Prepared
candidate exclusively retains/shapes the title off LCBS; the existing
Grid.Prepared candidate owns its six Button/Label cells. Box.Planning
measures both children and commits their rectangles under the same final
Window LCBS and paired Scroll guard. Candidate/Window resource quarantine
is unchanged; no global state, backend branch, new task or SDK change.

The actual Demo Layouts Column has **11 ordered children**:
title Label, Frame with nested Column/Label, three-Button Row,
two-Label Column, Form with Text_Field/Combo_Box, 2x3 Button Grid,
Stack-control Row, Stack, second title Label, and two Split_Panes.
Moreover the page Scroll_Viewport is **not** a sole Window child:
the Demo hosts it below Window -> main Column -> main Row ->
content Stack. The title+Grid fixture is a bounded synthetic shape
taken from actual sibling types; it does **not** admit the mixed
page or its Window host graph. All unsupported orders, invisible
title and extra siblings remain whole-root legacy.

New Reference/Xvfb test verifies title/Grid/Column geometry and paired
Scroll extent/offset parity with legacy under padding and spacing,
cache reuse, title mutation, offset ABA, Grid weights, hidden-title
rejection and three-child fallback. The existing mid-Provider vertical
and horizontal Scroll ABA, fourth resource creation failure and deep
Button retirement suite also runs with the title candidate present.
Opt-in native XCB prepared-scroll-title-grid mode exercises
independently observed XSETTINGS display/text scales, real Window
construction, painting/Clip, resize, offset ABA, title mutation,
Grid mutation and legacy geometry parity without modifying Demo.

**Final-source validation:** FreeBSD Xvfb Debug and Release each pass
**122/122 suites, 1,365 cases, 133,523/133,523 assertions**, zero
failures, errors or diagnostics. Exact native XCB title+Grid **8/8**,
untitled Grid **8/8**, mixed-Demo legacy/Form controls **16/16**;
all **32/32** individually owned Xvfb receipts pass across display
scale 1/2 and text DPI 96/144 in both profiles, with independently
observed XSETTINGS, native exit 0, Xvfb reaped, no cleanup errors,
and matching source, binary and output SHA-256.
Ada SDK interface, Theme-boundary and C ABI verification pass **6/6**,
and Demo Debug/Release builds pass **2/2**.
Evidence: build/tmp/dd08-title-grid-20261022/validation-summary.json
(SHA-256 067f8dcece8dab5e40d41d7caa7740f4a76672b035f0d4ab7013d1be14234a30).
Native tests inspect actual window/backing and Clip commands, not pixels.
Previous Grid release-failure isolation is retained, but a distinct
ambiguous **title** resource release requires its own isolated gate.

**Exact next DD-08 resume:** capture proof of the
actual Window host graph and active Stack page before extending
Prepared eligibility. Reuse Window/Box/Frame/Stack ownership; do not
invent a parallel Window layout engine or silently skip hidden page
resources. Work from the *contiguous* title -> Frame -> Row prefix
and outer Column/Row/Stack bridge, with a finite whole-tree budget
and failure closure, each shape independently accepted before
changing the next. First isolate an ambiguous titled-Label resource
release before adding other siblings. Full Demo migration and
non-XCB/physical input remain OPEN.

**2026-10-22 DD-08 exact prepared Scroll root failure isolation —
automated-complete; mixed Demo sibling admission OPEN.** The bounded
Window -> Constrained/Scrollable Scroll_Viewport -> one Column ->
2x3 Grid/Six Buttons with owned Labels now has deterministic
Reference Provider failure injection on its *real Window prepared
publication entrypoint*. A one-shot Provider compute observer changes
the vertical Scroll offset and restores it (ABA), or changes and
restores the horizontal Scroll line step. Both stale candidate
generations are refused in their entirety under the original Window
LCBS/paired Scroll guard; the prior committed Window, Viewport, Column,
Grid, six cells and both axis snapshots remain unchanged. A fourth
nested Layout creation failure leaves the same committed geometry and
live resource count intact, and one later fresh pass succeeds. Logical
retirement of a deep sibling Button during first-Label shaping rejects
all nested publication and keeps later ineligible whole-root admission
closed. Provider callbacks are observed *outside* the Widget LCBS.

A separate bounded pair-guard fixture sets the **exact existing
Viewport vertical Scroll state** to its final nonwrapping revision,
captures a fresh narrower viewport, and proves unchanged full Widget
geometry when the paired geometry preflight refuses publication even
though captured axis values/revisions still match. The existing test-only
revision setter now admits exactly one validated active self-observer
with no in-flight notification, in addition to its original observer-free
fixture; it rejects any competing or retiring observer and preserves
its exact restore obligation. This is a pre-publication candidate
authority check, not a claim of a native revision-exhaustion event.

**Four isolated subprocess receipts** inject a failed nested text-layout
release both *before deallocation* and *after consumption*, at both the
unpublished Scroll candidate and already-published Window cleanup
boundary. They prove retained Grid/View lifetime authority, stored
failure provenance, terminal no-retry/no-dispose in the candidate
case, and Window-level prepared-layout quarantine/refused subsequent
admission after publication. Test-only Window getter reads the existing
quarantine bit; no production runtime owner, retry queue, global state,
public SDK or C ABI changed. Ambiguous resources intentionally survive
until isolated process exit rather than unsafe Ada frame teardown.

**Final-source verification:** FreeBSD Xvfb canonical Debug and Release
each pass **122/122 suites, 1,364 cases, 133,497/133,497 assertions**,
zero errors, failures or diagnostics. SDK interface, Theme-boundary and
C ABI verifiers pass **6/6** across the two profiles. Exact native XCB
prepared Scroll accepts **8/8**, and the independent Form/mixed-Demo
legacy control matrix **16/16**, all four combinations of display scale
1/2 and text DPI 96/144 in both profiles. All **24/24** native receipts
confirm test exit 0, owned Xvfb reaped, empty cleanup errors and
source/binary/log SHA-256. All four quarantine probes produce the
required isolated exit 86 and exact mode witness. Evidence:
build/tmp/dd08-scroll-fault-20261022/validation-summary.json
(SHA-256 fa237d817c0573bb2e4827a6060ce360153bfa12b2be5d8dd24e9f625c786ead).

**Exact next DD-08 resume:** inspect the *actual* Demo Layouts
Scroll_Viewport -> Column sibling types, ordering, size policies and
owner constraints. Admit only the smallest independently proven
bounded Column sibling combination, with one full-tree lifetime and
revision witness, off-LCBS Provider staging, callback-free
Window/paired-Scroll publication, failure/quarantine closure and
legacy whole-root fallback for every nonadmitted shape. Start with
deterministic reference fixture and native scaled acceptance before
claiming a Demo migration. Generic/nested Scroll, human physical
wheel/keyboard acceptance, live scale transition on one Window,
pixel oracle and other-platform native testing remain OPEN.

**2026-10-22 DD-08 exact Scroll prepared native XCB acceptance —
automated-complete; isolated failure-injection gate OPEN.** The
Window -> Constrained/Scrollable Scroll_Viewport -> one Column ->
2x3 Grid with six Button/owned Label leaves now has opt-in native
XCB acceptance that runs separately from the old Form and mixed-Demo
fallback. A real native Window and production Session Event_Source
automatically publish the exact prepared root; no synthetic resize
or explicit test-only preparation supplies success. Each native
acceptance checks independently observed XSETTINGS display/text scale,
native physical backing extent, completed paint, current prepared
cache, six Grid cell rectangles, vertical overflow and nonzero
offset, Scroll ABA invalidation, exact viewport Clip/Save/Restore
commands, live client resizing, Grid weight and Button text edits,
and full descendant geometry parity after legacy remeasurement.

**New reproduced defect and structural correction:** an otherwise
idle XCB Session accepted Window.request_client_size(420x150) and
stored requested revision 1, but never published the Display command:
its actual Window/client/render target stayed at 600x110 until
the native test's 12-second deadline. Artificially invalidating an
unrelated Widget woke the Session and caused that pending native
resize to complete, proving an ingress-to-processing-opportunity gap.
Session.append_command now signals the *existing* Session Queue on
successful transfer to the control command channel; it adds no
synthetic Widget event, second owner, queue or background task.
The Session event callback alone continues to publish the DCTR
producer. Failure to signal after admission is logged without
revoking the already-owned command. The same test now completes
without any unrelated invalidation.

**Final-source evidence:** FreeBSD Xvfb Debug and Release canonical
rake test each pass **122/122 suites, 1,362 cases,
133,479/133,479 assertions**, with zero errors, failures or
diagnostics. Each profile passes Ada SDK interface, Theme-boundary
and C ABI verification. Independent native XCB validation passes
**24/24 receipts**: 8 exact prepared Scroll cases (display scale
1/2, text DPI 96/144, two profiles) plus 16 existing native
Form and unsupported mixed-Demo legacy-fallback controls.
Every retained receipt verifies host exit 0, Xvfb reaped,
empty cleanup errors and source/binary/log SHA-256. Evidence:
build/tmp/dd08-native-exact-scroll-20261022/validation-summary.json
(SHA-256 0a0db8801079542c583cba422af73bd0cdc031298130369b06e7aff3b0e41154).
Native checks inspect the render target and emitted Clip commands,
not pixel output; they do not establish a live scale transition,
physical wheel interaction, or another platform.

**Previous failure-isolation resume:** implement *isolated* fault tests for
the exact prepared Scroll root: change either Scroll axis during
off-LCBS Provider preparation; retire a Grid-owned descendant
mid-stage; inject retained and already-consumed resource release
failures; reject saturated geometry revisions *before* partial
root publication; and prove post-publication Window quarantine
does not retry or advertise success. Preserve the independently
verified 24-scenario native matrix and fully automatic
XCB request wakeup. Only after these checks should independently
proven Column siblings be admitted toward the mixed Demo. General
Scroll/Grid, physical user input, pixel-level screenshot and
other-platform native acceptance remain OPEN.

**2026-10-22 DD-08 exact Window-owned Scroll_Viewport -> Column ->
2x3 Grid prepared publication — Reference/Xvfb automated-complete;
native scaled exact-root acceptance and mixed Demo admission OPEN.**
Only the exact sole visible root, horizontally Constrained and vertically
Scrollable Scroll_Viewport with one Column, one visible 2x3 Grid and six
Buttons/owned Labels can enter the new Window prepared lane. The
original Grid.Prepared capture now admits one checked expected parent
separate from the Window LCBS; its owned child resources, staged
measurements, layout planning, allocation and completion are reused
for nested Grid. The Scroll candidate captures the Viewport/Column,
Box spacing/padding/grow policy, exact tree identity, Theme/scale,
layout revisions and paired revisioned Scroll.Context snapshots.
Nested Grid exclusively owns Grid/Button/Label retains: duplicate
ancestor candidate leaf holds were removed.

Outside LCBS, the existing scalar Box/Grid solvers compute the bounded
Column preferred measure, Grid rectangle, six Button allocations and
scroll content/clip projection. Window rechecks full topology and
nested publication readiness under the original root LCBS, then
acquires the task-affine paired Scroll guard. A failed pair-revision
or geometry-capacity check vetoes the **entire** publication; a
successful callback-free transaction commits nested children,
Column, Viewport, two Scroll geometry axes and Window root before
releasing either lock. All Provider stages and durable candidate
cleanup stay off LCBS. Once-only resource/quarantine behavior remains
with the existing Window and Grid owners. Prepared paint cache reuse
requires fresh Window/tree/Label witness, Theme/scale and both
Scroll.Context generations/revisions. Viewport drawing continues to
emit its existing clip; no additional clip state, global, queue,
task, SDK/C ABI, or general nested prepared admission is introduced.

The new Reference/Xvfb Window integration case proves legacy parity
at nonzero vertical offset (16), viewport dimensions/extent/clip,
six Button geometries, cache reuse, offset ABA and Grid-weight
mutation rebuilding, Column padding/grow parity, and mixed-Column
whole-root fallback. The prior capture test also checks once-only
off-LCBS preparation, stale pair publication refusal and deep owned
Label retirement; the original direct Grid and full existing suites
remain covered. Final-source FreeBSD **Debug and Release** each pass
**122 suites, 1,362 cases and 133,479 assertions**, zero failures,
errors and diagnostics. Both profiles pass Ada SDK, Theme-boundary and
C ABI verifiers. Native XCB **16/16** scaled checks pass (8 maintained
mixed Demo Grid/Scroll legacy-fallback and 8 Form controls at display
scale 1/2, text DPI 96/144, both profiles); all sixteen receipts
prove host exit 0, reaped Xvfb, no cleanup errors and exact test/log
SHA-256. Evidence:
build/tmp/dd08-nested-grid-stage-20261022/validation-summary.json
(SHA-256 82907f37340c2527352d35de8ede4436abba07e0a79a327480acb845b86a683b).

**Previous pre-native DD-08 resume:** add opt-in **native XCB acceptance for
this exact newly prepared sole Scroll root**, including scaled
clip/offset/resize and real paint, independently of the maintained
mixed-Demo fallback matrix. Extend the bounded failure test matrix
with mid-Provider-preparation Scroll offset ABA, child retirement,
failed nested resource release (both consumed/predestructive states),
pre-publication geometry-capacity failure and post-publication
Window quarantine with verified no retry/partial success. Only after
that evidence, incrementally admit independently proven Column
siblings for the actual Demo, preserving whole-root fallback.
General/mixed Scroll, full Demo migration, human physical input and
other-platform native acceptance remain unclaimed.

**2026-10-22 DD-08 Scroll.Context two-axis revision/guard gate —
automated-complete; Window Scroll prepared publication OPEN.** The
existing Scroll Context Shared_State now advances a checked, non-wrapping
64-bit change revision for each effective offset, relative movement,
line-step and geometry/offset-clamp commit, with strict no-ops for equal
normalized values and zero displacement. An implementation-only
Scroll.Prepared Pair_Guard acquires both exact state mutexes in stable
address order, is task-affine and automatically releases on exception,
and observes two axis values/revisions as one fixed-size snapshot.
Guarded set_geometry_pair preflights both axis extents and revision
capacity before a callback-free dual-state commit. The single-axis
set_geometry reuses its scalar commit helper; no parallel Scroll state,
runtime registry, queue, observer or new public SDK/C ABI was introduced.

The prior 15-node capture-only Window -> Scroll_Viewport -> Column ->
Grid/Buttons/Labels candidate now captures and compares paired
observations, rejecting offset ABA that restores the same visible
value. Deterministic tests cover no-op revisions, offset/line-step ABA,
viewport shrink/clamp, invalid second-axis geometry with unchanged first,
near-exhaustion in one axis blocking both commits, duplicate/reentered/
wrong-context guard rejection, exception unwinding and a competing
writer blocked until guard release. The guard also checks exact task
ownership on observation, geometry publication and release. The
actual mixed Demo Layouts Column still fails whole-root admission; the
guard is not held through a Window prepared root commit yet, and
the legacy Scroll offset/clip/paint route remains authoritative.

Final-source FreeBSD Xvfb **Debug and Release** canonical runs each
pass **122 suites, 1,361 cases and 133,445 assertions** with zero
errors/failures/diagnostics. Both profiles pass Ada SDK, Theme-boundary
and C ABI verification. Independent native XCB scale checks pass
**16/16**: 8 Demo Grid/Scroll whole-root legacy-fallback and 8
Form controls at display scale 1/2, text DPI 96/144 and both
profiles. All receipts prove host exit 0, reaped Xvfb, empty cleanup
errors and matching test source/log SHA-256. Evidence:
build/tmp/dd08-scroll-pair-20261022/validation-summary.json
(SHA-256 ce0fab27ab026073439615d119bba74a9b0a04e11b2a036429ffc29523b16083).

**Previous paired Scroll guard resume:** connect the existing Window LCBS and
paired Scroll guard only for a fully validated, bounded exact
Scroll_Viewport -> Column -> 2x3 Grid prepared root. Extend the Grid
candidate's allocation/factory/parent contract for that nested role
and add immutable Column measurement/allocation with fully captured
child identities, visibility, Theme/scale and nested Label resources.
Stage Provider work off LCBS, reacquire Window LCBS and the Scroll
pair guard to reject revision/ABA, lifetime and geometry races before
callback-free complete-root + two-axis Scroll publication. Settle all
owned resources after both locks are gone and test forced preparation,
publication and teardown failures. Preserve the whole-root legacy
fallback and the real mixed Demo exclusion until per-profile,
native-scaled offset/clip and failure acceptance passes. Generic
Scroll/Grid, the complete Demo and human/other-platform acceptance
remain unclaimed.

**2026-10-22 DD-08 exact Scroll_Viewport/Column/Grid immutable capture
and legacy projection — automated-complete; prepared Window Scroll
publication remains OPEN.** The actual Demo Layouts page includes a
vertically scrollable/horizontally constrained Scroll_Viewport whose
Column contains Frame, Row, Form, 2x3 Grid, Stack and Split_Pane siblings;
it is not a single Grid/Column composition. The maintained native fallback
also has one title Label and 32 additional Labels in the Column.
Neither is admitted by the new capture-only gate.

The bounded capture-only Scroll_Viewport.Prepared candidate admits just
one exact Window -> Scroll_Viewport -> Column -> Grid (2x3 Buttons, six
owned Labels): 15 nodes retained at the root LCBS and settled off-LCBS.
It captures root/ancestor revisions, Theme/scale, exact child identity,
visibility, factory and lifetime, and two coherent Scroll.Context axis
snapshots. A single scalar projection now supplies content rectangle,
clamped offsets and viewport clip for both this candidate and legacy
Scroll_Viewport arrangement, preserving its vertical scroll and constrained
horizontal behavior. The new DD-08 test compares live legacy Geometry,
projected geometry/clip and nonzero offset (16), rejects later offset
(32), Label text and Grid track weight changes, verifies deep Label
retirement, and rejects a Column with an unrelated sibling while releasing
partial capture holds. No Provider work, separate mutable state,
task/queue, public SDK/ABI or Window prepared admission was added.

**Crucial publication gate:** Scroll.Context owns offsets and ranges behind
independent per-axis mutexes, not the Widget LCBS. Reading axis snapshots
under the LCBS proves a bounded observation but cannot ensure two-axis
coherence with a later Window commit, exclude offset ABA, or protect
offset/clip publication against an independently arriving wheel/drag update.
An is_current_locked result is not a commit authorization. The exact
mixed Demo, the capture-only simple Scroll subtree, and all general
Scroll arrangements remain whole-root legacy until this owner-level
atomicity and all-descendant preparation gate is proven.

FreeBSD final-source Xvfb Debug and Release each pass **122 suites,
1,360 cases and 133,423 assertions**, zero failures/errors/diagnostics.
Both profiles pass Ada SDK, Theme boundary and C ABI verifiers.
Independent native XCB scale runs pass **16/16** (8 Demo Grid/Scroll
whole-root legacy fallback and 8 Form controls across both profiles,
display scale 1/2 and text DPI 96/144), each with host exit zero,
reaped Xvfb and no cleanup errors. Validated logs, source/executable
hashes and native receipts:
build/tmp/dd08-scroll-grid-capture-20261022/validation-summary.json
(SHA-256 c31c6566f7b75be63e8b7e8ba265ae53de15e6cb6dc133df242de7138ab7bb4a).

**Previous capture-only resume:** give the existing Scroll.Context owner a
bounded, monotonic change witness and an explicit transaction/guard for
offset and range publication shared with the root LCBS, without holding
Scroll mutex across callbacks, creating a second Scroll state owner or
inventing a retry engine. Prove offset update/ABA, resize clamping,
capture/commit collision, viewport clipping, and teardown/failure with
deterministic tests. Then extend immutable preparation only to a proven
bounded Column with measured Grid and justified siblings; revalidate
every retained descendant before callback-free atomic root+Scroll publish.
Keep legacy fallback and the existing native scale matrix until this is
verified; general Scroll/Grid, full Demo, and human/native input acceptance
remain unclaimed.

**2026-10-22 DD-08 direct Window-owned 2x3 Grid — deterministic child
retirement and uncertain nested-release quarantine verified; bounded
Scroll integration still OPEN.** The existing Reference Provider
Window fixture now retires Button (2,3) during the first Label compute
for a different Button. The whole captured Grid pass defers without
publishing any partial geometry, restores the prior live-layout count,
balances all six Button and Grid physical reference counts, and performs
no Provider work under LCBS. The retiring member blocks the next
prepared-root attempt without a hidden per-child fallback. After the
Window-owned candidate settles, the fixture explicitly finalizes and
reclaims the retired Button.

Two independently exited process fixtures stage one exact Grid.Prepared
candidate and inject the first nested Layout destroy failure, both
**predestructive** (resource still live) and **consumed** (resource
already destroyed). Both retain the Grid candidate and its exact
physical hold, preserve the original Storage_Error, refuse two later
settle attempts and disposal, and verify that layout/paragraph/provider
release counts do not change on retry. No uncertain pointer is
unwound or freed by generic cleanup; the bounded test owner exits its
isolated process. No production behavior, new mutable global,
task, queue, public ABI, or prepared-topology admission changed.

FreeBSD Xvfb **Debug and Release** final-source canonical suites each
pass **122 suites, 1,359 cases and 133,402 assertions**, with zero
failure/error/diagnostic counts. Both profiles pass Ada SDK, Theme
boundary and C ABI verification. The independently owned native XCB
scale matrix passes **16/16**: **8/8** Demo Grid/Scroll whole-root legacy
fallback and **8/8** Form-only controls across display scale 1/2,
text DPI 96/144 and both profiles. All sixteen native receipts prove
host exit 0, reaped Xvfb and no cleanup errors. Source/binary/log
hashes and receipt validation are in
build/tmp/dd08-grid-retirement-20261022/validation-summary.json
(SHA-256 c7ce43c10ac0f980897bc04006da4bf36f114d276e98f4da3dc372f9dd90ec73).

**Previous Grid quarantine resume:** inspect the real Demo
Scroll_Viewport -> Column -> Grid route and its ownership/factory
invariants, then define the smallest bounded Scroll viewport and child
snapshot under the Window LCBS. Include nested owned-Label retirement
in the expanded failure matrix. Freeze offset, clip, visibility,
geometry, generations and lifetimes before any off-LCBS preparation,
and require complete-root validation/atomic publication with deterministic
retirement and failure tests. Preserve whole-root legacy fallback until
native Debug/Release and scaled viewport/offset/clip acceptance pass.
Mixed or nested general Grid, unrelated Scroll topologies, full-Demo
migration, physical GUI input and other-platform acceptance remain
unclaimed.

**2026-10-22 DD-08 exact direct Window-owned 2x3 Button Grid —
whole-root prepared publication automated-complete; generic/nested Grid
and Scroll prepared publication remain OPEN.** Only the sole direct
Window child, one exact Grid with all six unspanned Buttons and their
six exact owned Labels, enters the existing prepared Window lane.
All 13 nodes, including hidden nodes, count toward the 256-node bound.
The Window admits topology/identity/factory/boundary under root LCBS,
captures Grid/child revision and Theme/scale witnesses, stages six
Button/Label measurement/publication resources and scalar Grid cell
rectangles outside LCBS, then revalidates complete root and nested
readiness under one LCBS before callback-free publication. Cached
prepared Grid and six Buttons require fresh whole-root eligibility,
local revisions and nested presentation witnesses. Partially captured
and failed preparations keep their owner-controlled, once-only
off-LCBS settlement/quarantine obligations. No new queue, task,
global mutable state, public SDK/ABI or general container engine exists.

FreeBSD Debug/Release final-source Xvfb canonical tests pass **122
suites, 1,358 cases, 133,398 assertions** each, zero failures,
errors and diagnostics. The new Window Grid test proves legacy
measurement/geometry parity, cache reuse and invalidation, post-stage
Grid mutation, zero-weight tracks, hidden/fully hidden Button cells
and whole-root fallback with a sibling. An independent Reference
Provider fixture also injects reentrant Grid mutation during compute
and fourth-layout creation failure: both preserve prior full-root
geometry and live-layout accounting, settle staged resources and
admit a later fresh pass with zero observed provider calls under LCBS.
Both profiles pass Ada SDK, Theme and C ABI verifiers. Independent
XCB/XSETTINGS DD-08 native checks pass **8/8** Demo Grid/Scroll
whole-root legacy fallback and **8/8** Form control runs across both
profiles, display scale 1/2 and text scale 1/1.5; all receipts show
host exit 0, reaped Xvfb and no cleanup errors. Evidence:
build/tmp/dd08-grid-window-20261022/validation-summary.json
(SHA-256 f8f8391395db6f3260a95c8b45bcbfd62ed3f570a7a5766f980c085a5ff64b2f).

**Previous whole-root Grid resume:** add deterministic Grid-specific
mid-preparation node retirement and ambiguous release/quarantine
coverage before widening eligibility. Then bound the separate actual
Demo Scroll_Viewport -> Column -> Grid preparation with explicit
Scroll offset/clip, child ownership and fault gates; preserve its
whole-root legacy fallback until those gates pass. Mixed Grid
siblings, Grid nesting/spans, general Scroll, full Demo migration,
physical native input and other-platform acceptance are not
inferred from this bounded direct-Grid result.

**2026-10-22 DD-08 exact direct 2x3 Grid measurement and allocation
preparation — automated-complete; Window publication remains OPEN.**
`Grid.Planning` now owns the same scalar per-cell minimum/preferred
track-space accumulation and gap/padding completion for both legacy
`Grid.measure` and the captured candidate. The legacy path still measures
children in the same callback order and retains its pre-callback
spacing/padding snapshot for reentrant changes. The direct candidate
derives visible track bounds from its immutable six-cell topology,
aggregates the six retained `Button.Prepared` measurements without live
Widget reads, and applies captured Grid policy/constraints. One
subsequent once-only stage prepares nested Button/Label publication
constraints, computes row/column endpoints with the shared weighted
distribution, and assigns six bounded cell rectangles. All results
remain candidate-owned; neither Widget Geometry nor cached presentation
is published. Every stage rejects repeat entry and rejects result
access after settlement; failures retain existing nested once-only
settlement/quarantine obligations.

FreeBSD native Xvfb **Debug and Release** final-source `rake test`
both pass **122 suites, 1,356 cases, 133,377 assertions**, zero
failures/errors/diagnostics; `rake test-build` and both-profile
Ada SDK, Theme and C ABI verification pass. The direct-Grid regression
now compares prepared intrinsic measurement and six allocations with
legacy, including all-zero track weights, hidden Button and fully
hidden Grid cells, and rejects duplicate aggregation/allocation.
Independent native XCB/XSETTINGS DD-08 checks pass **8/8**
Demo Grid/Scroll whole-root legacy fallback and **8/8** Form controls
across both profiles, display scale 1/2 and text scale 1/1.5.
All native receipts report host exit 0, reaped Xvfb and no cleanup
error. Source/binary/log evidence is under
`build/tmp/dd08-grid-allocation-20261022/validation-summary.json`
(SHA-256: `1c8b75f5b4bab5e4b1052eb5e36b86fcf45dda04ef511d703ff573d3c8c9d4d0`).
No public ABI, global state, new task, root admission or Grid/Scroll
prepared support was added.

**Previous Grid-allocation resume:** integrate **only** this direct 2x3
Button Grid into the Window whole-root pass. First prove exact
whole-root eligibility, bounded descendant count, captured ancestry
and boundary/factory/Theme/scale checks; then stage the Grid and
all nested Button/Label resource owners off LCBS, reject stale or
retired candidates without partial Geometry/presentation publication,
and publish complete root and cell results atomically under one
validated boundary. Add deterministic failure injection during nested
publication/allocation, post-stage mutation/retirement and once-only
settlement/quarantine tests, followed by native Debug/Release and
scale acceptance. Keep Grid/Scroll legacy fallback until those
gates pass; Scroll offsets/clipping, nested layout and full Demo
prepared migration remain separate, as do physical GUI input and
other-platform acceptance.

**2026-10-22 DD-08 direct Grid off-LCBS Button measurement stage —
automated-complete; Grid allocation/publication still OPEN.**
The exact captured 2x3 Grid now has one once-only child measurement
entry point. It uses the six existing nested Button.Prepared stage
owners and their Label provider preparations outside root LCBS,
derives child constraints from the frozen Grid padding/constraints,
and returns only value-type per-child measurements. The stage
seals attempted before fallible work, refuses reentry and access
after settlement, and retains partial-stage holds with the existing
settlement/quarantine owner. No Window admission, legacy Grid/Scroll
fallback or public ABI changed.

The direct-Grid regression compares all six measurements with legacy
Buttons and rejects repeated measurement. FreeBSD native Xvfb Debug
and Release each pass 122 suites, 1,356 cases and 133,360 assertions,
no failures, errors or diagnostics. Test-build and both-profile
Ada SDK, Theme boundary and C ABI verifiers pass; diff check passes.
Logs are under build/tmp/dd08-resume-20261022 (stage-test.log,
release-test.log and per-profile verifier logs). These gates do
not cover injected mid-stage provider failure or Grid publication.

**Previous child-measurement resume:** aggregate intrinsic Grid measurement
from these immutable children via shared Grid.Planning arithmetic,
preserving zero-weight, gap, padding and checked extent semantics.
Then add once-only publication constraints and final six-cell
allocation with deterministic failure and retirement tests.
Only afterward admit this exact Grid in Window whole-root validation
and atomic publication. Keep Grid/Scroll legacy fallback and separate
Scroll, nested Grid and full Demo gates.

**2026-10-21 DD-08 exact direct 2x3 Button Grid capture —
automated foundation complete, Grid prepared publication OPEN.**
Internal `Guiyom.Widget.Layout.Grid.Prepared` captures **only** one
direct Window-owned exact 2x3 Grid containing six ordered Buttons
and their owned Labels, with exactly one unspanned Button per cell.
Under one effective root LCBS it freezes independent track weights
using Grid.Planning, cell order/positions/visibility, gap, padding,
size policy, allocation and measurement constraints. The candidate
also witnesses Window root/parent/child identity, boundary generation,
Grid/root/Button/Label input revisions, exact construction factory,
Theme and display/text scales. The `Frozen_Inputs` return contains
no borrowed Widget, factory, Display or Provider pointer.

Grid, Button and Label nodes each have durable liveness retains;
nested Button.Prepared capture owns its exact child Label barriers.
The candidate detects stale Grid or root input, sibling topology,
Button/Label text and policy changes and pending placement. Unsupported
spans, overlap and a terminal revision fail admission. Failed partial
capture remains owned until once-only settlement, with uncertain
nested or Grid releases quarantined rather than retried or discarded.
At the 2026-10-21 checkpoint this was a **capture-only** candidate:
it did not prepare or publish Grid or relax whole-root fallback.
The 2026-10-22 child-measurement stage above supersedes only that
measurement limitation, not Grid publication eligibility.
The Window's complete ancestry/admission check remains the sole
whole-root validation authority.

The direct-Grid test verifies six-cell immutable values against live
Grid rectangles, retained-node counts, root and Button policy
mutation, Grid weights and Label text staleness, terminal-revision
partial-capture cleanup and unsupported spans. Matched FreeBSD
native XCB Debug/Release `rake test` each pass **122 suites,
1,356 cases, 133,353 assertions**, zero failure/error/diagnostic.
Independent Xvfb/XSETTINGS tests also pass **8/8** Demo
Grid/Scroll legacy fallback and **8/8** Form-only controls across
display scale 1/2 and text factor 1/1.5; a zero-exit non-test
is rejected. Both profiles pass `rake test-build`, Ada SDK/Theme
and `verify-c-api-abi`. All owned Xvfb instances settle.
Exact source, executable, native, full-suite and negative receipts:
`build/tmp/dd08-grid-capture-20261021/hardened-validation.json`
SHA-256 `13d2406ef183634a245e88955f207a07fa009aa16bf6de4035a91a06695aa22a`.
No public API/ABI, scheduling owner, mutable global state or
off-LCBS live-Widget traversal was introduced.

**Exact DD-08 resume:** implement once-only off-LCBS Grid
measurement/allocation for the six captured Button/Label candidates
using their existing prepared stages and Grid.Planning arithmetic;
preserve zero weights, spans, gap/padding and constraint semantics
without duplicating the legacy algorithm. Only afterward integrate
this one direct Grid into the Window's bounded whole-root admission,
stale check, all-or-nothing publication and off-LCBS nested
resource settlement, with deterministic failure/reentry/retirement
tests. **Do not mark Grid prepared-eligible yet.** Scroll offsets,
clipping, nested Grid/Row/Column and full Demo are separate gates.

**2026-10-21 DD-08 shared Grid scalar planning — automated-complete
foundation; direct prepared Grid remains open.** The preceding Grid
local-revision gate made mutable track/cell inputs observable, but
legacy Grid measurement and arrangement still read the live Grid's
private track storage. Calling that path from off-LCBS preparation
would violate the boundary; copying its arithmetic into a candidate
would risk different results under spans, zero weights, extreme
extents and padding.

One internal `Guiyom.Widget.Layout.Grid.Planning` child now accepts
bounded scalar weight and endpoint arrays. Under the caller-owned
effective LCBS, `capture_weights_locked` copies the active row/column
weights into independent values. After the lock returns, the shared
prefix, content/span, proportional cumulative distribution and
cell-rectangle routines require no Widget, Provider, Display or
borrowed pointer. The existing legacy Grid measures/arranges through
those same routines, preserving its callback and partial-publication
order. Per-cell span and rectangle calculations receive scalar
endpoints rather than copying the full endpoint array. The pure
planning test checks a frozen 3-column weight snapshot against a
subsequent live mutation, exact weighted/zero-weight distribution,
a row-2/column-2 cell rectangle, span arithmetic and failure-stop
for insufficient endpoint storage. No new runtime state, task,
scheduler, SDK interface or prepared admission was added.

FreeBSD matched-source **Debug and Release** `rake test` each pass
**122 suites, 1,355 cases, 133,305 assertions**, zero failures,
errors or diagnostics. Independent native XCB/Xvfb/XSETTINGS runs
pass **8/8** Demo Grid/Scroll whole-root legacy fallbacks and
**8/8** Form prepared controls across display scale 1/2 and text
scale 1/1.5. An unrelated executable returning exit 0 is rejected.
Both profiles pass `rake test-build`, Ada SDK/Theme boundary checks
and `verify-c-api-abi`. All owned Xvfb processes settle.
Source, executable, native and canonical receipts are sealed at
`build/tmp/dd08-grid-planning-20261021/validation.json`
(SHA-256 `f1d382451540782d409cd384e3edc6df3f2b99f1337891955f0512cd434757e5`).

**Previous scalar-planning resume:** first capture an exact direct Window-owned
2x3 Button Grid's **cell order, positions/spans, visibility,
immediate parent, construction-runtime factory, lifetime and input
revisions** under the one root LCBS, with bounded descendant and
track budgets. Preserve a durable Widget hold and failure/quarantine
obligation for every captured child. Reuse the now-shared Grid
arithmetic plus existing prepared Button/Label stage ownership to
compute immutable results outside LCBS. Only then integrate the
candidate with the Window's whole-root stale validation, single
publication and off-LCBS settlement; verify supported Grid outcomes
against legacy and all mutation/failure races before opening Grid
admission. Scroll offsets/clipping, Grid nesting and whole-Demo
migration remain separate. The present work does **not** claim
Grid or Scroll is prepared-eligible.

**2026-10-21 DD-08 Grid local immutable-input revision fence — first
production prerequisite complete; Grid/Scroll preparation still open.**
The Demo Layouts 2x3 Button Grid/Scroll fallback exposed a missing
independent Grid-local freshness witness: changed row/column weights,
spacing, padding, and metadata-only `add_cell` re-placement previously
relied on eventual root invalidation. Such invalidation alone cannot
protect a Grid candidate prepared outside LCBS before that notification.
The existing Widget `advance_layout_revision_locked` now fences each
real Grid-owned edit inside its effective LCBS, before mutation. The
existing Widget structural fence still handles child attach/detach.
Equal assignments, default-track assignments and rejected precondition
indices do not advance it; terminal saturation remains non-wrapping
while legacy Grid layout stays operable. No new scheduler, global
revision, snapshot owner, ABI, or prepared admission was introduced.

FreeBSD Debug/Release `rake test` each pass **122 suites, 1,354 cases,
133,299 assertions** (five added revision/saturation checks) with no
errors or diagnostics. Native XCB via independently owned Xvfb/XSETTINGS
also passes **8/8** Demo Grid/Scroll whole-root legacy fallback runs
and **8/8** existing Form prepared control runs, across display 1/2
and text 1/1.5 in both profiles. A zero-exit non-test is rejected.
Both Ada SDK/Theme boundary checks complete with exit 0 (they emit
no stdout); all Xvfb instances and children terminate. Source, binary,
native log and canonical run digests are recorded at
`build/tmp/dd08-grid-revision-20261021/validation.json`
(SHA-256 `bf8a64983814a63d233cedbd9fa754508760f304d4a0b091e8614fe98d57b5c6`).
Normative local input freshness belongs to
[Grid minimum contract](../architecture/layout-model.md#84-grid-minimum-contract).

**Previous Grid-revision resume:** select the **direct Window-owned exact Grid
with a bounded 2x3 Button-cell composition**, *without* Scroll,
as the next actual prepared-admission slice. Capture direct-child
identity/order and Grid cell spans, track weights, padding, gap,
size/visibility/Theme/scale and exact LCBS generation/revisions under
the same root boundary. Stage immutable measurement and allocation
through the existing Window pass off LCBS, validate every captured
witness before all-or-nothing publication, and preserve existing
resource-retirement/quarantine and legacy fallback. Reuse the
canonical Grid distribution arithmetic; do not duplicate it.
Only after that bounded direct-Grid proof may Row/Column nesting
and Scroll viewport/offset/clip/scrollbar lifetime be admitted in
separately validated slices. DD-08 and the full Demo remain incomplete.

**2026-10-21 DD-08 Demo-derived Grid/Scroll fallback — native
automated acceptance complete, prepared migration still open.** Source
inspection identifies an actual consumer in
`demo/guiyom_demo_pages.adb` (`build_layouts_page`):
a vertically scrollable, horizontally constrained `Scroll_Viewport`
containing a `Column` with a 2x3 `Grid` of six Buttons. The current
bounded prepared-root contract excludes both Grid and Scroll containers;
admitting either without a matching ownership/failure model would be
an invalid shortcut.

The maintained opt-in XCB shared-Form scenario first proves an active
prepared Label cache in a real Window, then attaches this Demo-derived
`Scroll_Viewport -> Column -> Grid` composition. An additional bounded
32-section Label tail forces true vertical content overflow rather
than a decorative viewport wrapper. Explicit preparation rejects
the **whole root** (neither prepared nor deferred) while restoring
pending legacy layout. Production event-loop processing subsequently
commits the complete layout at client widths 800/420/900 without
a stale prepared Label cache. The 2x3 Grid preserves cell alignment
through ordinary remeasurement, its first-column weight change
recomputes tracks, and its borrowed vertical Scroll Context retains
logical offset 32. The check observes native Window/backing facts,
not manually injected GUI layout or visual pixels.

FreeBSD native XCB **Debug/Release** with independently owned
Xvfb/XSETTINGS display scales 1/2 and text factors 1/1.5 pass
**8/8** Demo Grid/Scroll native processes (5 cases, **2,276
assertions** per process) and **8/8** unchanged Form-only controls
(5 cases, **2,183 assertions** per process). A deliberately unrelated
zero-exit executable is refused. The **matching-source** canonical
`rake test` Debug/Release lanes each pass **122 suites, 1,354 cases
and 133,294 assertions**; both `rake test-build` and the SDK/Theme
boundary checks pass. All owned Xvfb processes settle. Exact source,
binary and native log hashes are preserved in
`build/tmp/dd08-demo-grid-fallback-20261021/validation.json`
(SHA-256 `8eb18bdc42e708ff5d8e7cb8d5e0944ca7fb87fe8ce169973cd58991855c8aaa`).
Only the maintained native scenario and its supervisor changed;
no Guiyom production source, ABI, EBRA/LCBS/DCTR owner or
prepared-admission topology changed.

**Previous Demo fallback resume:** the **legacy fallback safety gate** for this
Demo-derived Grid/Scroll composition is closed. The full Demo,
Grid/Scroll prepared publication, Scroll paint/hit clipping,
Wayland/Cocoa independent multiscale and human visual/accessibility
acceptance remain unverified. Any next migration must select one
concrete consumer and first define bounded Grid cell/track capture,
Scroll offset/clip lifetime, immutable publication, stale rejection,
and off-LCBS provider/resource settlement against
[Widget Lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
and [Layout Model](../architecture/layout-model.md#84-grid-minimum-contract).
Do not declare the general prepared engine or Demo migrated.

**2026-10-21 DD-08 XCB live display/text scale transition — native
automated-complete.** A bounded extension of the preceding independent
Xvfb/XSETTINGS test owner now changes the real native property on its
existing selection Window **after** the same Guiyom Window has completed
ordinary Form layout. A one-shot build/tmp readiness marker synchronizes
the external owner; no fabricated Guiyom observation, test-only backend
event, extra production scheduler or new LCBS authority is used. XCB
observes the updated configuration via normal native event handling;
the test settles the existing public Window client-size request and
production Session event loop, then requires a current automatically
prepared Label cache, correct physical render-target extent and
seven-node Form geometry/measurement parity against legacy layout.
Display-only changes must preserve logical text measurements; changes
to text scale must change them. The existing cleanup failure-stop
policy and one-attempt owned release rules remain intact.

FreeBSD XCB **Debug and Release each pass six directional transitions**
in the same live Window: text-only 1<->3/2, display-only 1<->2 and
both combined 1/1<->2/3/2, **12/12 processes** in total. Each
opt-in suite runs five cases with **2,196 assertions**, zero failures
and OS exit 0. The preceding initial-only test remains valid:
**8/8** fresh-Window Debug/Release display/text combinations, each
five cases and 2,183 assertions. All Xvfb instances, XSETTINGS owners
and native child processes settle; every final receipt has no cleanup
error or timeout. A false-success control (`/usr/bin/true`, exit 0)
fails because it never reaches the active native transition, before
publishing a new XSETTINGS packet.

Matched-source canonical FreeBSD Debug/Release `rake test` each pass
**122 suites, 1,354 cases and 133,294 assertions**, zero failures,
errors and diagnostics. Both `rake test-build` profiles and Ada SDK/
Theme-boundary verifiers pass. The exact source, binary, native
packet, log, and supervisor receipts are sealed in
`build/tmp/dd08-live-scale-20261021/validation.json`
(SHA-256 `0a454888a4bd2b08d354264fdd980da4103b6bf4ba5dcc366afdf98fd51fdde7`).
Maintained changes are limited to the existing native Form test and
the existing independent XCB scale supervisor. No Guiyom production
code, public SDK/ABI, Provider lifetime or prepared topology was
modified.

**Previous native XCB scale resume:** initial and live native XCB scale matrices
are closed at this automated scope. The change is performed in a
private Xvfb output, **not** by moving a real monitor or changing a
user's display settings. Native Wayland/Cocoa multiscale events,
hardware-input appearance/comfort/accessibility and unsupported
Grid/Scroll/row-adapter prepared compositions remain separate.
Select the next bounded unit with an independently observable platform
configuration or a concrete unsupported consumer, retaining the
[prepared-root contract](../widget-lifecycle.md#131-bounded-prepared-label-roots).
No general recursive preparation, whole-demo conversion or backend
success is inferred.

**2026-10-21 DD-08 real XCB display/text scale matrix — bounded native
automated validation complete.** A separate, test-owned Xvfb server and
independent XSETTINGS selection owner advertise native
`Gdk/WindowScalingFactor` 1 or 2 and `Gdk/UnscaledDPI` 96 or 144.
The opt-in `Tests.Default_UI_Density` native Form scenario now validates
the *observed* Window display/text scales (1/1 or 2/1, independently 1/1
or 3/2), the actual physical render-target extent, automatic prepared
Label-cache invalidation/publication after production
`Session.Event_Source` / `Clair.Event_Loop` opportunities, and legacy
Form measurement/geometry parity at widths 800/420/900 and fonts 14/28.
Native configuration is not synthesized inside Guiyom or its test facade.

A separately addressable `guiyom-unit-tests --dd08-native-form-probe` runs
only the existing five-scenario suite. The reusable
`tools/testing/dd08_native_xcb_scale.py` supervisor starts, owns and
reaps Xvfb, retains the XSETTINGS Window for the child lifetime, and
bounds the process and startup. It records source/binary/property/log
hashes and rejects missing native scale evidence, timeouts, child
failure and unresolved cleanup; its deliberately unrelated `/usr/bin/true`
negative exits 0 but correctly fails acceptance. A transient first
Reporter-title oracle mismatch (child exit 0) and a separate Xvfb socket
startup failure (before child admission) remain classified as
test-supervisor/infrastructure attempts, not Guiyom failures.

**Validated scope:** FreeBSD native XCB Debug and Release each pass all
four display/text scale combinations, **8/8 focused process runs**:
1 suite, 5 cases, 2,183 assertions and exit 0 per run, with the
independent native display and text-scale observations recorded in each
receipt. Both matching-source full `rake test` lanes pass **122 suites,
1,354 cases, 133,294 assertions**, with exit 0 and no errors or
diagnostic failures; `rake test-build` for both profiles and the Ada
SDK/Theme-boundary verifiers pass. Every final owned Xvfb instance and
focused native child is terminal and reaped. Source hashes, eight
complete native receipts/logs, canonical Debug/Release logs and
supervisor-negative receipts are in
`build/tmp/dd08-native-scale-20261021/validation.json`
(SHA-256 `13ca8ef2b19bc204c73b1eb9160d55d79b809ed7648019e22a7f2f44524449fe`).
Only the native test entrypoint, native Form assertions and a scoped
XCB test supervisor were added; no production code, DCTR/LCBS/EBRA
authority, provider ownership or prepared topology was changed.

**Exact DD-08 resume:** this *initial native XCB* multi-scale matrix is
closed. Runtime monitor/scale changes, native multi-scale tests on
Wayland/Cocoa, physical visual/accessibility review and broader
Grid/Scroll/immutable row-adapter prepared admission remain unverified.
Select the next bounded gate from actual platform evidence or one
concrete unsupported consumer; do not infer complete DD-08, migrate the
demo or implement recursive/general preparation by implication. The
preceding 2026-10-19 current checkpoint below retains its historical
source/acceptance boundary.

**2026-10-19 native shared Form automatic prepared publication, bounded automated acceptance.**
The maintained opt-in native scenario now witnesses automatic publication, not
only explicit prepared-root admission. Each of its six width/font combinations
makes a genuine alternating name-Label text change and reads the existing
`Label.Prepared.cache_current_locked` observer under the exact retained Window
LCBS. The cache is false before pumping and true after only production
`Session.Event_Source` / `Clair.Event_Loop` settlement, before any explicit
preparation or legacy measurement. A subsequent legacy measure clears the cache.
This establishes at least one automatic prepared publication per controlled
transition, not dispatch counts, pixels or completed presentation.

The existing seven-node geometry/measurement parity and separate explicit
prepared-root admission checks remain. XCB uses supported runtime resizing;
Wayland/Cocoa use independent native Window/Session creation at widths
800/420/900, each with fonts 14/28. No native observation or capability is
fabricated. The canonical `run_standalone` Cocoa main-thread wrapper is retained.
No production code, topology admission, provider, resource owner or dependency
was changed. The preexisting reference Display scale matrix is unchanged.

Canonical FreeBSD Debug and Release each pass all twelve gates: 122 suites,
1,347 cases and 133,166 assertions, with no failures. The opt-in native scenario
is not part of that ordinary run. FreeBSD native XCB under owned Xvfb, Linux
Wayland, forced XWayland and macOS Cocoa Debug/Release each pass the two focused
suites: 48 cases and 28,215 assertions. The native scenario contributes one case
and 192 assertions across six combinations. Observed display scales are 2/1 on
FreeBSD/Linux and 1/1 on Cocoa; text scale is 1/1. This is observed-scale coverage,
not a complete native scale matrix or physical visual/accessibility acceptance.

All eight deliberate pre-unregister failure probes exit with reserved status 86
before Reporter continuation, without timeout or leftover owned processes.
Children and owned process groups settle; owned Xvfb instances are reaped.
Unexpected cleanup failures remain status 1. Diagnostic text is best-effort:
Clair's asynchronous suite-output forwarding can lose the final marker on
immediate exit, so status and settlement receipts, not text alone, are decisive.
Earlier incomplete negative receipts remain incomplete, not retroactively passed.

All 886 build/source inputs match across native comparison hosts and remain
unchanged through validation (SHA-256
`45c8760a654f5830449e4f6772ee00dc5924074cb716a65f86241c704d2b70d6`).
The reviewed test SHA-256 is
`57082a7a6d39cf7bf71fc1c9d4d85dbb2b648dbacddeb41f4eeefe266e36ec97`.
Only this test and the two roadmap documents changed in this unit; 1009/1012
baseline project files are unchanged and there are no new maintained files.
The isolated Linux/macOS source copies retain the preserved Clair/Cim comparison
snapshot; their original main-checkout source trees were not changed. Authorized
build outputs were reused. Later roadmap-only edits are not compiled inputs and
are not claimed to be part of the native execution snapshot.

Parallel Clair changes remain preserved and are reported as dependency drift,
not a frozen main dependency tree. The comparison snapshot remains at Clair
`02f72a9` and Cim `4d03822`; the local gate receipt records the actual main HEAD
and changed/added file inventory. This task neither replaces that snapshot with
later main changes nor reverts unrelated work. Independent actual-source review,
backup/allowlist/EOF/diff checks and source-hash verification pass.
Evidence: `build/tmp/dd-native-auto-publication-20261019/validation.json`,
`result.md`, canonical and native process receipts, and frozen source manifests.
Earlier capability and exit-witness evidence remains preserved under
`build/tmp/dd-native-shared-form-20261019/`.

**Exact resume:** this bounded consumer's automatic prepared-publication witness
is automated-complete. No further implementation unit is selected by this
checkpoint. Native multi-scale coverage and operator-owned physical visual
comfort/accessibility review remain open, as do other control families and full
DD-08. Do not infer general Grid/Scroll/adapter admission, whole-demo migration,
new dependency work, commit or push from this acceptance. Preserve preexisting WIP.

**Historical maintained shared Form reference typography checkpoint.**
The evidence and synthetic-surface limits below apply to its recorded sources;
its resume instruction is superseded by the current checkpoint above.

**2026-10-19 maintained mixed shared Form consumer integration.**
The existing direct Form density baseline remains unchanged. A separate actual
Window-attached counterpart now exercises prepared admission with native Skia
text at fonts 14/28, display scales 1/1, 5/4 and 2/1, independent text factors
1 and 2, and natural/wide/narrow allocations. Form and all six cells retain
legacy measurement and geometry parity; explicit candidates also cover both
wide-measure/narrow-allocation and narrow-measure/wide-allocation stages.
Preparation publishes no partial output, and settlement balances node holds.
Twenty-four theme/text/resize repetitions preserve the same parity.

A deterministic mixed Form provider scenario separately covers Window, Form,
all six cells and the Combo's owned Label: provider work outside LCBS, warm
reuse, bounded layout/paragraph ownership over 66 replacements, whole-candidate
rejection after a Compute-time mutation, fresh retry, unsupported-composition
legacy selection before provider staging, and zero-owner teardown. The two
focused suites pass 47 cases and 28,023 assertions, with no failures, errors or
diagnostics. No production admission or topology changed. The reference Display
is explicitly realized by the test hook; this is not native backend dispatch
or physical appearance acceptance. [Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
continues to own the unchanged contract.

Canonical FreeBSD Debug and Release each pass all twelve gates: 122
suites, 1347 cases and 133,166 assertions, with zero failures,
errors or diagnostics. All 886 compiled inputs remain byte-identical across
both profiles (SHA-256
`32945524be74353d3179b79b1e2817e43f67023139a8a598b3fe8df6ce073e52`). The exact four-file
delta preserves 1008/1012 baseline files unchanged, with no new source
files. Backup/EOF/diff/local-link and runner-fixture checks passed before
freezing; independent test and documentation review found no blocker.
Evidence: `build/tmp/dd-shared-form-20261019/result.md`,
`final-verification.json` and the independent review. This is not global DD-08
completion.

**Exact resume:** validate this maintained consumer on
matched-source native-platform lanes. First distinguish the existing reference
Display/native Skia typography checks from a bounded native-backed surface
resize/prepared-dispatch probe; run only supported, authenticated test hosts
with isolated source/dependency manifests and bounded owned process cleanup.
Linux Wayland/XWayland and macOS Cocoa evidence must name the actual exercised
backend, while operator physical comfort/accessibility review remains separate.
Do not infer native dispatch merely by changing display environment variables.
No additional control/container admission or whole-demo migration is selected:
the demo Layouts Frame contains Column-to-Label, and List View's Frame contains
Row-to-List_View/Scroll_Bar, with deeper pages still attached. Preserve all WIP;
no commit, push or Clair/Cim changes.

**Historical Form-owned Row/Column Frame checkpoint.** Its matching-source
FreeBSD twelve-gate evidence remains in `build/tmp/dd-form-box-frame-20261019/`;
the consumer checkpoint above supersedes its resume instruction.

**Historical direct Form-cell Frame checkpoint.** Its evidence applies only to
its recorded source inputs and its resume instruction is superseded above.

**2026-10-19 direct Form-cell Frame preparation complete at bounded FreeBSD
validation scope.**
Exact Frames with zero children or one exact childless Label now participate in
either direct Form cell role. The existing ordered natural, measurement-column
and allocation-column stages reuse one Label candidate; complete-constraint
matches reuse successful resources. Empty and hidden-Label Frames recompose
captured border and policy per stage. Hidden Frames retain witnesses without
provider or geometry work. Form preserves its stage-two measurement separately
from final child allocation. Whole-root validation includes placement, optional
child identity, exact authority and the unchanged 256-descendant budget.
Form-owned Box-to-Frame, nested Frames and other/derived Frame children remain
whole-root legacy. Existing Window/Box Frame paths gain no extra stage.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the current contract. Evidence: `build/tmp/dd-form-frame-20261019/`.

Compiled admission RED reproduced one expected failure. Focused GREEN passes
41 cases and 21,440 assertions. Independent production, test and documentation
review found no blocker. Canonical FreeBSD Debug and Release each pass all
12 gates: 122 suites, 1,344 cases and 126,789 assertions, with zero failures,
errors or diagnostics. All 886 source inputs remained unchanged during both
profiles; `final-verification.json` records their exact hash. This is not global
DD-08 completion or new native-platform/physical/font acceptance.

**Exact resume:** audit and integrate bounded Form-owned Row/Column Frame
zero/one Label preparation using existing staged Box ownership, keeping deeper
recursion excluded. DD-08 remains open. Preserve all
preexisting WIP; no commit, push or Clair/Cim changes.

**Historical direct-Window Box Frame checkpoint.** Its evidence applies only to
its recorded source inputs and its resume instruction is superseded above.

**2026-10-19 direct-Window Row/Column Frame preparation complete at
bounded FreeBSD validation scope.**
An exact Row/Column directly owned by Window now admits exact Frames with zero
children or one exact childless Label alongside existing prepared controls.
Box padding and then logical Frame border reduce loose measurement constraints;
the existing immutable Box solver owns final grow/compress allocation. Hidden
Frames remain freshness witnesses but do not consume gaps or grow allocation.
Empty Frames and Frames with hidden Labels retain border-only measurement.
Whole-root validation includes all descendants and Box options; the unchanged
256-descendant budget includes Box, Frame and Label, even when hidden.
Frames in Form cells or Form-owned Boxes, nested Frames and other/derived
Frame child types still choose whole-root legacy before provider work. No Form preparation stage,
public API, provider owner or generic recursive container engine is added.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Compiled admission RED has one expected assertion failure, zero errors and
zero diagnostics. Expanded focused GREEN passes 40 cases and 19,149 assertions
with zero failures/errors/diagnostics. Evidence is under
`build/tmp/dd-box-frame-20261019/`. Independent actual production/test/document
review found no blocker. Exact seven existing-file changes, no new files,
single-final-newline/diff checks, 157 local documentation links and the maintained
12-launcher fixture pass. Seven generated patch backups were preserved outside
source before freeze. Canonical FreeBSD Debug and Release each pass all 12 gates:
122 suites, 1,343 cases and 124,498 assertions per profile, zero failures, errors
or diagnostics. All 886 compiled inputs, including first-party rakelib, remain
unchanged; source SHA256 is
`463faa3ec4d4be29cc57a166703737ecc7fe52adb5f46cbaf63e94bfb6140bb0`.
Owned Xvfb cleanup receipts are settled. No broader or native-platform acceptance
is claimed. The redundant pre-integration RED rerun is not acceptance evidence.

**Exact resume:** audit and integrate direct Form cell Frame with zero children
or one exact childless Label, using ordered existing Label preparation stages.
Keep stage-two Form measurement separate from stage-three actual allocation;
empty/hidden-Label Frame recomposes border and policy per stage. Form-owned
Box-to-Frame and deeper recursion remain excluded. DD-08 remains open. Preserve
all preexisting WIP; no commit, push or Clair/Cim changes.

**Historical direct Frame checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 direct Frame/Label preparation complete at bounded
FreeBSD validation scope.**
An exact Frame directly under Window admits zero children or one exact childless
Label, including hidden content. Frame and Label each count toward the unchanged
256-descendant limit. Existing Label preparation owns shaping resources; Frame
captures border/policy scalars and exact optional-child freshness witnesses.
Shared Ada arithmetic preserves border-only empty/hidden-child measurement,
loose child constraints, saturating border expansion and leading-first clipped
allocation. Whole-root validation precedes callback-free publication. Hidden
nodes remain witnesses without geometry/provider work. Frame under Box/Form,
Frame nesting and other child types select whole-root legacy before preparation.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence: compiled admission RED has one expected assertion failure and zero
errors/diagnostics. Focused GREEN passes 39 cases and 17,603 assertions with
zero failures/errors/diagnostics. Earlier test-only compilation, invalid native
Surface zero-size observation and observer setup-scope repairs are excluded
from acceptance evidence. Independent actual source/test/doc review found no
blocker; all nine reviewed remote hashes matched before freeze. Exact seven
existing changes plus two new units, single-final-newline/diff checks, 156 local
documentation links and the maintained 12-launcher fixture pass. Four patch
backups were preserved outside source before freezing.
Canonical FreeBSD Debug and Release each pass all 12 gates:
122 suites, 1,342 cases and 122,952 assertions per profile, with zero failures/errors/diagnostics.
All 886 compiled-source inputs, including first-party rakelib, remain unchanged;
source SHA256 is `b3525f7768ded75bba78de7d08449e26c22b619e459a5e1c7e1f00e12026f35e`.
Owned Xvfb cleanup receipts are settled. Evidence is under
`build/tmp/dd-frame-label-20261019/`. No new native Linux/macOS/Windows,
physical desktop or native-font acceptance is claimed.

**Exact resume:** audit and integrate Frame with zero or one
exact childless Label under one exact Row/Column directly owned by Window.
Keep this admission separate from generic control support: Form-owned Boxes,
Frame inside Form and general/deeper recursion remain excluded. DD-08 remains open. Preserve
preexisting WIP; no commit, push or Clair/Cim changes. NUC recovery is not Windows
acceptance; macOS tests, if run, must terminate within bounds and leave no owned
processes.

**Historical Scroll_Bar checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 exact childless Scroll_Bar scalar preparation complete at
bounded FreeBSD validation scope.**
Scroll_Bar participates in the six existing bounded direct/Row/Column/Form/
Form-Row/Form-Column shapes. Capture freezes orientation, logical Theme
scroll-bar extent and minimum-thumb extent, size policy and freshness witnesses.
The existing extent helper validates scale but preserves logical units;
measurement does not reapply display or text scale. Shared pure Ada measurement
preserves saturating twice-thickness plus minimum-thumb arithmetic. Named Form
stages recompose those scalars; final allocation is assigned once. Exact type,
childless admission and the unchanged 256-descendant budget include hidden nodes.
Hidden nodes retain freshness witnesses but publish no geometry. Additional
children or derived types choose whole-root legacy before preparation.
The live Scroll Context, range/offset state, subscription, input, drawing and
notification invalidation remain unchanged. Preparation neither acquires a
Context lease/subscription nor captures or replays scroll state. No provider
object, public API, resource owner or backend change is introduced.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence is collected under `build/tmp/dd-scroll-bar-20261019/`.
Compiled admission RED has one expected failure, zero errors/diagnostics and
10,200 assertions. Transfer/compiler repairs and the incorrect extra-scaling
oracle run are excluded from acceptance evidence. Focused GREEN passes 38 cases
and 17,016 assertions with zero failures/errors/diagnostics. Independent actual
source, test and documentation review found no blocker. All 13 reviewed file
hashes matched remote source before freeze. Static diff/EOF checks, exact
tracked/untracked allowlist, 154 local documentation links and the 12-launcher
fixture pass. Canonical FreeBSD Debug and Release each pass all 12 gates:
122 suites, 1,341 cases and 122,365 assertions per profile, with zero
failures/errors/diagnostics. All 884 compiled-source inputs remain unchanged;
source SHA256 is `ebc49cd69a385193da5b03c749a6366dcbca0b5c4f29300db9fd58e1dc9abffa`.
Offset notification during sibling computation rejects stale publication;
unclamped range-only mutation remains live. Shared-context peers retain their
own subscriptions across candidate retention and peer destruction. No new
native Linux/macOS/Windows, font or physical acceptance is claimed.

**Exact resume:** audit and integrate bounded non-scrolling
Frame preparation, initially an exact Frame with zero or one exact Label child
(including a hidden child), directly under Window. Preserve border-only
empty/hidden measurement, loose child constraints, saturating border expansion
and leading-first clipped allocation; this is not generic/deeper recursion.
DD-08 remains open for other controls, general/deeper containers, Grid,
adapter/row inputs and Scroll Viewport/Area publication. Preserve preexisting WIP;
no commit, push or Clair/Cim changes. NUC recovery is not Windows acceptance;
macOS tests, if run, must terminate within bounds and leave no owned processes.

**Historical standalone Image checkpoint.** Its evidence applies only to its
recorded source inputs and its resume instruction is superseded above.

**2026-10-19 exact childless standalone Image scalar preparation complete at
bounded FreeBSD validation scope.**
Image now participates in the six bounded direct/Row/Column/Form/Form-Row/
Form-Column shapes. Shared pure Ada measurement preserves legacy original-size
and per-axis fallback behavior. The candidate and cache explicitly validate
binding revision, resource revision and both original dimensions, independently
of generic layout revision. This covers the state window after resource swap
publication but before invalidation, including intervening cleanup failure.
Preparation acquires no resource or provider snapshot and does not alter binding,
loading, scaling-mode paint state, drawing or retained Render_Batches ownership.
Hidden nodes retain all freshness witnesses and consume the unchanged 256-node
budget; exact childless admission, named Form stages and one final allocation
remain enforced. [Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence is collected under `build/tmp/dd-image-20261019/`.
Compiled admission RED has one expected failure, zero errors/diagnostics and
10,200 assertions. Earlier helper-transfer/compiler-repair runs are excluded.
Focused GREEN passes 37 cases and 14,160 assertions with zero failures, errors
or diagnostics. Independent actual-source, test and documentation review found no blocker.
Static diff checks, 153 local documentation links and the 12-launcher fixture pass.
Canonical FreeBSD Debug and Release each pass all 12 gates: 122 suites, 1,340 cases and 119,509 assertions
per profile, with zero failures, errors or diagnostics. All 882 compiled-source
inputs remain unchanged; source SHA256 is `2d172975488d336d5a1bb5ea0795f9b29fe6f27619812b688161c84b37c303c9`.
The deterministic test-only scalar publication seam does not inject or claim
an actual image-provider cleanup failure. Existing native-reference/resource
helper methods remain intact. No new native Linux/macOS/Windows, font or physical
acceptance is claimed.

**Exact resume:** exact childless Scroll_Bar scalar
preparation in the same six bounded shapes. Preserve orientation and scaled Theme
extent/minimum-thumb measurement, with saturating arithmetic. Keep the live
Scroll Context, offset/range semantics and existing notification invalidation
outside capture/publication; do not add a lease/subscription or replay offsets.
DD-08 remains open for other controls, general/deeper containers, Grid,
adapter/row inputs and Scroll Viewport/Area publication. Preserve preexisting WIP;
no commit, push or Clair/Cim changes. NUC recovery is not Windows acceptance;
macOS tests, if run, must terminate within bounds and leave no owned processes.

**Historical Switch checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 exact Switch sole-owned Label preparation complete at bounded
FreeBSD validation scope.**
Switch now participates in the six existing bounded direct/Box/Form shapes.
Its exact owned Label consumes a separate node in the unchanged 256-descendant
budget, including when hidden. The existing statically instantiated composition
engine accepts a pure scalar resolver; Switch retains logical track doubling
before physical scaling and its control vertical padding. Checked/input state
remains live semantic/paint state and is never captured or replayed.
Exact parent, lifetime, boundary, input, Theme and scale witnesses guard both
nodes. Extra/replaced children choose whole-root legacy. No resource owner,
provider object, public API or backend change is introduced.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence is collected under `build/tmp/dd-switch-20261019/`.
Compiled RED records one expected admission failure with zero errors/diagnostics.
Focused GREEN passes 36 cases and 12,275 assertions with zero failures,
errors or diagnostics. Independent actual-source review found no blocker.
Static diff checks, 152 local documentation links and the 12-launcher fixture pass.
Canonical FreeBSD Debug and Release each pass all 12 gates: 122 suites, 1,339 cases and 117,624 assertions
per profile, with zero failures, errors or diagnostics. All 880 compiled-source
inputs remain unchanged; source SHA256 is `e0a814c4f6b2e556f87a7eadcfcd25a765ca34d4ad3594baba3549404f1860ae`.
No new native Linux/macOS/Windows, font or physical acceptance is claimed.

**Exact resume:** audit exact childless standalone
Image scalar preparation. Capture and validate binding/resource revisions and
original dimensions explicitly: refresh can commit those inputs before retired
resource cleanup fails and before layout invalidation runs. Preserve existing
provider/resource ownership. DD-08 remains open for other controls,
general/deeper containers, Grid, adapter/row inputs and Scroll publication.
Preserve preexisting WIP; no commit, push or Clair/Cim change.
NUC recovery does not establish Windows acceptance; macOS runs must remain
bounded and leave no owned test processes.

**Historical Progress_Bar checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 exact childless Progress_Bar scalar preparation complete at bounded
FreeBSD validation scope.**
Progress_Bar now participates in the six existing bounded direct/Box/Form shapes.
It consumes one node of the unchanged 256-descendant admission budget, including
when hidden. Shared pure Ada measurement uses the existing unscaled indicator
extent and saturating width arithmetic. Named Form stages recompose the captured
measurement and policy; final allocation is assigned once. Exact parent,
boundary-generation, lifetime, input revision, Theme and scale witnesses protect
publication. Additional children or derived types choose whole-root legacy.
Progress remains live semantic/paint state: preparation neither captures nor
replays it, and progress-only changes do not invalidate prepared layout.
No provider object, public API, resource owner or backend change is introduced.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence is collected under `build/tmp/dd-progress-bar-20261019/`.
Compiled RED records one expected admission failure with zero errors. Focused
GREEN passes 40 cases and 11,272 assertions. Independent actual-source review,
151 local documentation links and the 12-launcher fixture pass. Canonical
FreeBSD Debug and Release each pass all 12 gates: 122 suites, 1,338 cases and 116,147 assertions
per profile, with zero failures, errors or diagnostics. All 878 compiled-source
inputs remain unchanged; source SHA256 is `2ff60a2b6a2aeb3f79763e25b653da6edb1796d3c663ed19114efdee31829402`.
No new native Linux/macOS/Windows, font or physical acceptance is claimed.

**Exact resume:** audit and integrate Switch's sole owned Label
as the next bounded preparation unit. DD-08 remains open: other controls,
general/deeper containers, Grid, adapter/row inputs and Scroll publication are
outside this slice. Preserve preexisting WIP; no commit, push or Clair/Cim change.
NUC SSH recovery is not evidence of an executed Windows test. macOS tests, if
run, must use bounded termination and leave no owned test processes behind.

**Historical Image_Button checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 exact Image_Button scalar preparation complete at bounded
FreeBSD validation scope.**
Image_Button now participates in the six existing bounded direct/Box/Form shapes.
Its exact owned Image counts separately within the unchanged 256-node budget,
including hidden nodes. Shared Ada scalar geometry preserves legacy circular
padding, relief, diameter and constraints. Named Form stages recompose captured
scalars and assign allocation once. The Image is not measured; its measurement,
binding, scaling, drawing and retained Render_Batches keep their existing owners.
Exact topology and lifetime/input witnesses reject stale candidates before any
publication. No provider snapshot, resource owner, public API or backend change
is introduced. [Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the normative contract.

Evidence under `build/tmp/dd-image-button-20261019/`:
- Compiled admission RED `red5.log`: **6,002/6,003 assertions**, one expected
  failure and zero errors/diagnostics. Earlier compiler-repair runs are excluded.
- Focused GREEN `green2.log`: **48 cases / 26,704 assertions**, zero
  failures/errors/diagnostics. An invalid zero-sized native Surface fixture was
  corrected and excluded; zero allocation remains covered by direct scalar tests.
- Coverage includes six shapes, odd/even/tiny/min-max geometry, hidden children,
  stale/reparented/retired/replaced/extra children, 256/257 admission, 1,000 cycles,
  no factory/load churn, old retained batches across image rebind and semantic
  mutation during sibling provider computation. No Image-specific injected
  ambiguous lifecycle-release failure is claimed.
- Independent actual-diff source, test and documentation review found no blocker.
- Canonical FreeBSD owned Xvfb/X11 Debug and Release each pass **all 12 gates**,
  **122 suites, 1,336 cases and 114,513 assertions**, zero failures/errors/diagnostics.
- All **876 source inputs remain unchanged** across both final profiles,
  SHA256 `cae127cdd1a69f6439e7b978ec0ea4ac206480ae71c36bc7c610a1c7f7c9917c`.
  Receipts/manifests are `image-button-{debug,release}-receipt.json`,
  `image-button-source-before.json` and corresponding source-after files;
  closure is `final-verification.json`. Owned Xvfb cleanup receipts confirm settlement.
  Fourteen newly generated patch backups were preserved outside source directories
  before the clean final freeze. The earlier artifact-bearing run is not the final
  acceptance receipt. The maintained build-runner fixture checks 12 substituted
  launchers, not additional platform acceptance.

**Exact resume:** exact childless Progress_Bar scalar preparation
within these same six bounded shapes. Its measurement uses indicator extent only;
progress value remains semantic/paint state, not a prepared input. Switch owns a
Label and requires a separate composition slice. DD-08 remains open: general or
deeper containers, Grid, adapter/row inputs and Scroll publication are outside
this unit. Preexisting WIP is preserved. No commit, push or Clair/Cim change.
New Linux/macOS/Windows, native-font and physical interaction acceptance remain
unclaimed. NUC SSH recovery is not evidence of an executed Windows test; no macOS
test process was started or required termination in this unit.

**Historical Hyperlink checkpoint.** Its evidence applies only to its recorded
source inputs and its resume instruction is superseded above.

**2026-10-19 exact Hyperlink owned-Label preparation complete at bounded
FreeBSD validation scope.**
Hyperlink now participates in the existing six bounded direct/Box/Form shapes.
Its exact owned Label counts separately within the unchanged 256-node budget.
Shared Ada scalar arithmetic preserves full parent constraints, the display-scaled
24-unit minimum and centered clipping; existing named Label stages own resources.
The resolved state color is copied into the Label candidate without semantic
mutation, revalidated exactly for candidate/cache use and stamped by callback-free
publication. Prepared draw performs no Label color setter and fails closed on a
stale color; explicit legacy measurement restores the legacy draw path.
Activation, URI policy, underline and state-color selection remain unchanged.
Existing owners/quarantine handle failure settlement; no new owner, queue or
retry mechanism, user-facing API, C facade or backend change is introduced. The
normative contract is in
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots).

Evidence and final-source validation are recorded in
`build/tmp/dd-link-20261019/`:
- The initial invalid-Surface admission fixture is excluded from regression
  evidence. With a valid Surface observation and original Window admission,
  the corrected RED has **4,358/4,359 assertions**, one failure and zero errors.
- The first prepared draw exposed stale paragraph state because legacy
  `on_draw` mutated the published Label color. The structural correction above
  replaces that path, rather than deferring paint preparation or claiming the
  failed run as acceptance.
- Focused GREEN `green-style-4.log` passes **33 cases / 8,078 assertions**,
  with zero failures/errors/diagnostics. Coverage includes all six shapes,
  display scale 3/2 and text scale 5/4, zero direct allocation on a nonzero
  Surface, nonzero constraint minima, named provider stages, state-color
  reentrancy, stale presentation failure/recovery, legacy fallback, 256/257
  admission and 1,000 replacements retaining an earlier paragraph.
- Independent actual-diff review found no blocker. Shared Label cleanup tests
  pass and composite settlement was reviewed; Hyperlink-specific ambiguous
  cleanup failure injection is not claimed.
- Canonical FreeBSD owned Xvfb/X11 Debug and Release each pass **all 12 gates**,
  **122 suites, 1,334 cases and 111,844 assertions**, zero failures/errors/diagnostics.
- All **874 source inputs remain unchanged** across both final profiles,
  SHA256 `6f317ac5c98520ce73d3b77a72aa163e6885a80fca5b1bbfb3711c60360564fe`.
  Receipts/manifests are `link-{debug,release}-receipt.json`,
  `link-source-before.json` and `link-{debug,release}-source-after.json`;
  closure is `final-verification.json`. The maintained build-runner fixture
  passes 12 substituted launchers, not additional platform acceptance.

**Exact resume:** integrate scalar Image_Button preparation without changing
Image resource ownership. DD-08 remains open; deeper/general containers, Grid,
adapter/row inputs and Scroll publication remain outside this slice. Preexisting
work is preserved. No commit, push, Clair/Cim or backend change is part of this
unit. New Linux/macOS/Windows, native-font and physical interaction acceptance
are unclaimed; the repaired NUC is not evidence of an executed Windows test.
No macOS process was started or required forced termination in this unit.

**Historical Check_Box/Radio_Button checkpoint.** The evidence below applies
only to its recorded source inputs; its resume instruction is superseded above.

**2026-10-19 exact Check_Box/Radio_Button owned-Label milestone complete at
bounded FreeBSD validation scope.**
Both controls now join Label, Button, collapsed Combo_Box and Text_Field in the
existing direct, Row/Column, Form-cell and Form-Row/Column topology. Their sole
owned exact Label consumes its own node in the unchanged 256-descendant budget,
including hidden nodes. Derived controls and missing/replaced/extra children
select whole-root legacy before provider work. This is not recursive admission.

One narrowly scoped Ada generic shares preparation and settlement for the two
controls; thin concrete children preserve private Label ownership. Shared scalar
indicator/spacing/padding/centering arithmetic serves both legacy and prepared
paths. No Label state is added to Toggle_Base, and Button/Combo implementations
are unchanged. Existing Label.Prepared slots retain bounded named stages,
full-constraint matching, exact authority/input/lifetime validation and callback-free
publication. Checked state and Radio group operations are not copied or replayed.
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots) owns
the normative contract; this checkpoint adds no owner, queue or retry mechanism.

Evidence under `build/tmp/dd-choice-20261019/`:
- Admission RED: `choice-red.log`, one assertion failure, zero errors/diagnostics.
- Focused GREEN: `choice-green-6.log`, **32 cases / 6,434 assertions**, zero
  failures/errors/diagnostics. Both controls cover all six topologies, legacy
  geometry/paragraph-constraint parity, minimum valid surface and maximum
  supported Window width, hidden states, stale text/Theme inputs, provider-stage
  failures, reparenting/retirement, 256/257 admission and 1,000 replacements each
  retaining an earlier paragraph with bounded resources. Compute-time checked
  mutation and grouped Radio exclusion preserve newly accepted semantic state.
- Independent actual-diff review found no blocker. Shared Label cleanup tests
  pass and settlement guards were reviewed; new choice-specific consuming and
  nonconsuming release-failure injection is not claimed.
- Canonical FreeBSD owned Xvfb/X11 Debug and Release each pass **all 12 gates**,
  **122 suites, 1,333 cases and 110,200 assertions**, zero failures/errors/diagnostics.
- All **872 source inputs remain unchanged** across both final profiles,
  SHA256 `1e4bd6136e298b75b2a3ce81724af4f1c64a1285621e36be0891360c5ec1eca7`. Receipts/manifests are
  `choice-{debug,release}-receipt.json`, `choice-source-before.json` and
  `choice-{debug,release}-source-after.json`; closure is `final-verification.json`.
  The maintained build-runner fixture passes 12 substituted launchers, not
  additional platform acceptance. Initial private-child declaration corrections
  and an invalid zero-sized native Surface fixture are not final acceptance.

**Exact resume:** audit the next remaining built-in text-owning control, beginning
with Hyperlink and Image_Button, for its smallest owned preparation unit before
extending admission. Scalar/other controls, general/deeper containers, Grid,
immutable adapter/row inputs and Scroll publication remain open. Pointer/focus
escape and factory binding remain legacy; this does not establish global off-LCBS
cleanup or recursive legacy-provider callback retirement safety. DD-08 remains open.
Preexisting focus, Combo, direct/nested Field and Button work is preserved. No
Clair/Cim, C facade or backend change, commit or push is part of this unit. New
Linux/macOS/Windows, physical interaction and native-font acceptance are unclaimed.
The repaired NUC and reported SSH recovery are not blanket exclusions, but no
Windows validation was required or attempted in this bounded unit. macOS tests
were not run; no new hung native process is claimed. Prior Button evidence remains
under `build/tmp/dd-button-20261019/` for its exact historical inputs.

**Historical direct-only checkpoint, superseded for nested admission above.**

**2026-10-18 direct Text_Field root presentation milestone complete at the
bounded FreeBSD validation scope.**
Exact built-in Text_Field children of the Window now join the existing bounded
whole-root prepared path. This is not admission for Fields inside Row/Column,
Box or Form. Unsupported siblings or nested Fields still select whole-root
legacy before any prepared provider work.

A visible Field candidate owns isolated text and placeholder Layouts and one
immutable presentation: the retained selected paragraph, composed-text and
placeholder extents, projected selection/preedit decoration boxes, scroll,
caret and clipping inputs. Owned capture keeps committed text separate from IME
replacement text, selection and attributes. Preparation runs outside every
caller root LCBS frame; exact whole-root revalidation precedes callback-free
resource/scalar publication. Draw uses the published snapshot without provider
queries. Native caret completion is a separate, at-most-once post-publication
step outside the publication boundary and revalidates current authority.

The unchanged whole-root bound is 256 descendants, including hidden Fields.
Hidden Fields retain input/lifetime witnesses without provider or geometry
work. Their discriminated snapshot omits the decoration array; hidden
publication cannot expose the preceding visible generation's native caret.
The existing IME bound is 256 preedit attributes; combined selection and
preedit decoration storage is capped at 4,096 boxes, with the caret query also
bounded. Excess provider geometry fails the private candidate rather than
truncating input or switching to legacy after prepared work starts. Stale
capture or shaping failure preserves prior published geometry and the pending
layout obligation. Accepted semantic IME edits are not rolled back or replayed;
completion never clears a newer revision's refresh obligation.

Candidate, retired presentation and active/pending Layout ownership slots
record attempts before fallible cleanup. Active/pending failure flags are
updated in
the actual aliased owner slots, so reentry sees quarantine and an exceptional
return cannot lose the flag through scalar copy-back. Independent known
resources still settle; the first failure is preserved. Ambiguous release or
destruction is not retried through a remaining nonnull pointer. Test-only
settlement requires exact factory/slot evidence distinguishing a proven-live
fixture allocation from a proven-consumed slot; consumed pointers are discarded
without dereference or another destroy. This is not a product retry contract.

Validation status for this exact source unit:
- Initial admission regression: RED, one scenario/one assertion failure, no
  errors or diagnostics, in
  `build/tmp/dd-text-field-20261018/field-red.log`.
- Focused final run: **28 cases, 740/740 assertions**, zero failures, errors or
  diagnostics, in `build/tmp/dd-text-field-20261018/field-green-13.log`.
  The visible-to-hidden native-caret regression first failed exactly one
  assertion without errors/diagnostics in `field-hidden-red-2.log` under the
  same evidence directory, then passes in the final focused run.
- Canonical Debug/Release and maintained gates:
  FreeBSD owned Xvfb/X11 Debug and Release each pass **all 12 gates**,
  **122 suites, 1,329 cases and 104,506 assertions**, with zero failures,
  errors or diagnostics.
- Maintained build-runner fixture: **12 launchers passed**, including default,
  absolute and space-containing roots, Cim forwarding and nonzero status;
  `build-runners.log` records substituted-executable checks, not native acceptance.
- Independent production review: complete, no scoped blocker.
- Final canonical source stability and receipt closure:
  **862 source inputs unchanged across both profiles**, SHA256 `0f4d3d7f9f112c0f52e0bf70fc571d47926fbdccad5333c4179652ff52bb971d`.

Canonical receipts and unchanged-source manifests are in
`build/tmp/dd-text-field-20261018/field-{debug,release}-receipt.json` and
`field-{debug,release}-source-after.json`. Earlier Combo/Form numbers below remain evidence for
their recorded inputs, not for this new unit. Preexisting focus and collapsed Combo work is
preserved; no public C API, backend or dependency change is part of this slice.

**Exact resume:** next select bounded nested Text_Field Box/Form integration;
those trees are not admitted by this checkpoint. Other controls,
deeper/general containers, Grid,
immutable adapter/row inputs and Scroll publication remain open. Pointer hit
testing/focus escape and factory-binding callbacks are explicitly still legacy:
they resynchronize current logical Field inputs and may perform provider work
under their existing LCBS boundary. This is not a global lifetime migration of
legacy layout, pointer-hit or factory-binding callbacks: a provider callback
that recursively retires/destroys its legacy receiver is outside this milestone.
Prepared candidates own isolated resources and reject retirement before
publication. Ordinary legacy admission guards do not establish that recursive
callback safety or that all finalization is globally off-LCBS. This milestone
does not close DD-08 and adds no owner, queue or retry loop.
Physical native interaction/native-font acceptance and new Linux/macOS/Windows
acceptance remain unclaimed.

**2026-10-18 collapsed Combo_Box composition complete at bounded FreeBSD
scope.**
Exact collapsed Combo controls now participate directly, in Row/Column groups,
as Form cells and in those Form cells' Row/Column groups. Their owned Label
counts separately toward the unchanged 256-descendant admission bound.
Shared scalar arithmetic preserves legacy geometry; the existing immutable
Label stages provide off-LCBS shaping, exact whole-root revalidation and
callback-free publication. Hidden controls retain both witnesses without
provider work. Expanded, custom or structurally unsupported controls still
select whole-root legacy. The current contract is in
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots).

The focused suite passes 25 cases and 684 assertions, including six topologies,
narrow/empty allocation, hidden Label versus hidden ancestor semantics,
same-text selection changes, failures in each preparation stage, cross-Window
reparenting, logical retirement, popup fallback and exact 256/257-node
admission.
The first regression was RED on the original unsupported admission. A later
retirement fixture incorrectly expected zero retains after popup focus; exact
pre-pass retain comparison preserves the legitimate Focus.Context ownership.
Independent final review found no scoped blocker.

FreeBSD owned Xvfb/X11 Debug and Release each pass all 12 maintained gates:
canonical tests, demo, IME probe, Ada SDK, Theme boundaries, C ABI, C and shared
Ada consumers, detached tray, tray acceptance build, cleanup-failure probe and
menu stress. Each canonical run passes 122 suites, 1,326 cases and 104,449
assertions with zero failures, errors or diagnostics. The build-runner fixture
passes all 12 launchers. All 858 source/test/build inputs remain unchanged
across profiles; owned processes stopped. Receipts, logs, source manifests,
the preexisting focus snapshot and DD-only diff are under
`build/tmp/dd-combo-20261018/`. The focus fixes remain preserved and
uncommitted;
this unit also remains uncommitted. No Clair, C facade or backend change was
made.

**Historical next step, superseded by the direct Field checkpoint above:**
Text_Field required one coherent immutable presentation before admission.
Only direct Window-child Fields now join the pipeline; nested Fields and the
other remaining controls, containers, Grid, adapter/row inputs, Scroll and
legacy callbacks remain open. The earlier four-environment matrix below covers
the earlier Form unit, not the later Combo or Field inputs. Neither milestone
closes DD-08 or establishes whole-subtree atomicity, new platform, physical
desktop or native-font acceptance.

**2026-10-18 canonical four-environment validation complete.**
The reviewed coherent Form/prepared-layout unit is committed as
`4512fd25907a8e5ee005c0174229cf3da632e2f4`. FreeBSD is the canonical source.
Matching Guiyom, Clair `9f3a1be3731572d8d2135a0d576ecf4b017d6a04` and Cim
`4d0382271bd8a1aa01be5a9c8989c83d8a54349f` inputs pass both Debug and Release:
- FreeBSD owned authenticated Xvfb/X11: 122 suites, 1,322 cases, 103,869 assertions.
- Linux native Wayland: 122 suites, 1,325 cases, 103,898 assertions.
- Linux forced XWayland: 122 suites, 1,322 cases, 103,866 assertions.
- macOS 27.0.1 native Cocoa: 105 suites, 1,188 cases, 102,839 assertions.

All eight runs have zero failures, errors and diagnostics. The six demo/SDK/Theme/
ABI/C/Ada consumer gates pass in both profiles on FreeBSD, Linux Wayland and macOS;
XWayland separately runs the full test suite. Lane-specific case counts are not
manual exclusions. Canonical non-third-party tracked inputs match across hosts:
982 Guiyom, 716 Clair and 85 Cim files. Source hashes stayed stable and all owned
processes stopped. Independent dirty Clair work on Linux and macOS was preserved
byte-identically, with canonical dependencies tested in separate worktrees.
The first macOS run lacked the isolated source's `build/tmp` image-fixture directory;
creating it and rerunning the complete matrix passed without a product change.
That initial failed receipt remains recorded.

Combined hash-verified evidence is
`build/tmp/prepared-layout-20261018/four-platform-validation.json`, with copied
remote JSON receipts under `remote-evidence/{linux,mac}/`; native logs remain on
their hosts with recorded hashes. A subsequent evidence-only documentation commit
does not change the tested product inputs. No public origin push occurred.
FreeBSD's automated X11 lane is not logged-in physical-desktop visual acceptance;
human visual/input checks, Windows and older-macOS support remain unclaimed.
This closes the current native matrix, not the broader prepared-layout migration.


**2026-10-18 evidence/resume reconciliation.** The later
[Scroll/Session GC checkpoint](scroll-area.md#current-checkpoint) supersedes
the native-validation blocker recorded below for its exact tested source scope.
Its hash-verified receipts cover FreeBSD and native Linux Wayland/XWayland/macOS
Debug/Release; isolated native validation does not establish main-checkout
alignment or accept the preserved Form WIP. The maintainer subsequently selected
explicit preparation, revalidation and publication in the existing Ada core,
with a thin C facade. That approval, not Scroll's earlier unqualified
"separately approved" wording, resolves the contract-selection gate.

**2026-10-18 nested Form cell integration.**
Exact Row/Column cells with Label leaves now participate in Form's explicit
natural, measurement and allocation stages. Immediate Form parent identity stays
separate from the Window boundary; final Box rectangles are assigned only after
Form row planning. Labels retain legacy whole-inner-Box shaping constraints, not
their narrower allocated widths. Hidden ancestors suppress provider/geometry work
while retaining all descendant witnesses. The whole-root 256-descendant budget
and 256 Form-row bound are unchanged; other nesting and custom controls choose
whole-root legacy. Independent ownership review found no scoped blocker.
The focused probe passes 24 cases and 313 assertions, covering nested stage
failures, exact 256-node acceptance/257-node refusal, hidden descendants,
reparenting, retirement and geometry parity. FreeBSD owned authenticated Xvfb
Debug and Release each pass 122 suites, 1,322 cases and 103,869 assertions,
zero failures/errors/diagnostics, plus demo/SDK/Theme/ABI/C/Ada consumer gates.
Matching compiled inputs remained stable and all owned processes stopped.
The previous 36-path milestone is snapshotted under
`build/tmp/prepared-layout-20261018/pre-nested-form-integration/`; the original
Form delta and other 15 unchanged preexisting non-roadmap paths remain preserved.
Current evidence is `build/tmp/prepared-layout-20261018/final-validation.json`.
The first two focused diagnostics exposed a no-op test trigger in the second
orientation; a unique trigger corrected the fixture before final validation,
without a production change. This is not native desktop-X11, other-platform,
physical GUI or full Form acceptance. The later canonical matrix above supersedes this unit's FreeBSD-only validation
scope. Final semantic review covered the complete 51-path closure, including
original Form C/header/demo/tests and ownership/layout documentation, with no
commit-blocking issue. The later collapsed Combo checkpoint above completes
the next control slice. Its then-pending Text_Field presentation prerequisite
is addressed only for direct Window children by the later checkpoint above;
nested Fields and other unsupported trees remain explicitly legacy.


**2026-10-18 next structural unit: explicit Form preparation stages.**
The original Form WIP and other preexisting changes were snapshotted before
integration. Form now shares callback-free scalar planning between legacy and
prepared execution, with local revisions for spacing, padding and row/role
metadata changes. Prepared Labels own one immutable capture and at most three
independent resource stages: natural width, measurement width, and a distinct
allocation width when necessary. Equal complete constraints reuse a successful
stage; this is not a reset/retry API or replay of virtual Arrange callbacks.
Form measurement retains its width-policy result while children publish the
actual-allocation result. Whole-root exact validation includes hidden children
and row-role witnesses. Prepared admission allows at most 256 descendants and
256 Form row slots; the public 4,096-row limit is unchanged, with larger sparse
trees on whole-root legacy fallback. Independent review found no remaining
scoped blocker. The width-sensitive focused probe passes 23 cases and 204
assertions, including distinct measurement/allocation wrapping and primary-error
preservation/resource balance after failure in each stage. Final FreeBSD Debug
and Release each pass 122 suites, 1,321 cases and 103,760 assertions with zero
failures, errors or diagnostics, plus all demo/SDK/Theme/ABI/C/Ada consumer gates.
Source hashes are stable and match between profiles; owned processes stopped.
The two Form source files contain the authorized integration delta; the other 15
preexisting non-roadmap WIP paths are unchanged. Original copies and a separate
`form-incremental.diff` are retained beside `form-validation.json` under
`build/tmp/prepared-layout-20261018/`. This is not full Form, physical or new
cross-platform acceptance. Non-Label cells, deeper containers, generic structural
attachment gaps and ambiguous-destructor fault injection remain open.

**2026-10-18 next structural unit: shared Row/Column planning.**
The prepared path now extends to exact Row/Column containers with Label leaves,
with at most 256 descendants per admitted Window and no recursive container
engine. Pointer-free Box arithmetic is shared with legacy layout, whose streaming
accumulators retain constant auxiliary storage and existing callback/error timing.
The prepared path computes all rectangles before publication, keeps immediate
parent separate from the Window boundary, and includes hidden-node lifetime and
revision witnesses. Container setters advance local revisions before mutation.
Independent ownership review found no remaining scoped blocker. The focused
probe passes 22 cases and 168 assertions. Final FreeBSD Debug and Release each
pass 122 suites, 1,320 cases and 103,724 assertions with zero failures, errors or
diagnostics, plus demo, Ada SDK, Theme boundaries, C ABI, C static/shared and
Ada shared smoke. Source manifests match between profiles, owned processes
stopped, and all 17 preexisting non-roadmap WIP paths remain byte-identical.
Evidence for this earlier Box checkpoint is in
`build/tmp/prepared-layout-20261018/box-validation.json`.
The Form WIP is untouched. Its natural-width and finite-width measurement
stages, deeper containers, Grid and List_View/Scroll integration remain separate
follow-on units. Oversized-tree refusal is tested; an exact-cap acceptance case,
mixed direct-Label/Box scenario and new ambiguous-destructor fault matrix are
not separately claimed.

**2026-10-18 bounded prepared-layout implementation: built-in Label roots.**
An eligible Window with direct, exact built-in Label leaves now captures owned
inputs and lifetime/boundary observations under LCBS, prepares independent text
resources outside LCBS, then revalidates all candidates before callback-free
publication. One synchronous pass is admitted per Window; stale inputs retain
pending work without replay or a hidden retry loop. Cached render batches and
candidate resources settle outside LCBS, with first-error preservation and
sticky quarantine after uncertain cleanup. Revision saturation closes prepared
admission rather than wrapping. Teardown closes admission and retains unsettled
ownership. The contract is documented in
[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots).

Unsupported whole trees remain explicitly on the legacy path. General
containers, List_View model/row preparation, Scroll publication and legacy
attachment/factory callbacks are not migrated by this unit. It makes no
whole-subtree atomicity or Form-acceptance claim. The deterministic focused
probe passes 21 cases and 130 assertions. Final FreeBSD Debug and Release each
pass all 122 suites, 1,319 cases and 103,686 assertions with zero failures,
errors or diagnostics. Both profiles pass demo build, Ada SDK, Theme boundaries,
C ABI, C static/shared smoke and Ada shared smoke. Source hashes are stable and
identical between profiles; owned Xvfb processes stopped. The 17 preexisting
non-roadmap WIP paths remain byte-identical, including Form; HEAD is unchanged.
Combined receipts and source manifests for this earlier Label-only checkpoint are in
`build/tmp/prepared-layout-20261018/label-root-validation.json`.
New ambiguous-destructor fault injection, successful native renderer
submission for the synthetic paragraph, and new cross-platform/physical
acceptance are not claimed.

**2026-10-18 next bounded prerequisite: terminal layout publication admission.**
Measure and Arrange now recheck Alive immediately after a successful virtual
hook, before publishing the receiver's measurement or geometry. Independent
RED runs reproduced each missing check. Deterministic logical-retirement probes
also cover a throwing hook, unchanged committed values, one hook invocation and
settled public-call retains. Final FreeBSD Debug and Release each pass all
122 suites, 1,318 cases and 103,653 assertions, with zero failures, errors or
diagnostics. Both profiles also pass demo, Ada SDK, Theme boundaries, C ABI,
C static/shared smoke and Ada shared smoke. Source hashes remain stable and
owned Xvfb processes are terminal. This is the unchanged Form-WIP superset,
not physical, new cross-platform or Form acceptance. Combined evidence is in
`build/tmp/prepared-layout-20261018/publication-validation.json`.
This does not roll back child publications or implement parent/boundary/input
version validation. Existing exceptional cleanup machinery is unchanged; the
throwing-hook regression covers original-error preservation with successful
cleanup, not a newly solved cleanup-failure protocol.

**2026-10-18 bounded prerequisite: final specialized attachment admission.**
Common `Widget.attach_child_locked` repeats the specialized admission check
under the exact receiving boundary, before publishing child-vector or
relationship metadata. This closes a reproduced reentry gap: image preparation
could fill the second Split_Pane slot after initial validation, then the stale
operation appended a third child. Rejection preserves the reentrant children
and leaves the candidate detached; a fresh explicit request succeeds after
capacity returns. Existing image-binding rollback settlement is unchanged;
this unit does not establish callback-at-most-once or full candidate ownership.

The regression was RED with exactly one failing suite on the original core.
FreeBSD Debug and Release full tests pass 122 suites, 1,316 cases and 103,637
assertions each, with no failures, errors or diagnostics. Both profiles pass
demo build, Ada SDK, Theme boundaries, C ABI, C static/shared smoke and Ada
shared smoke. Owned authenticated Xvfb processes stopped; input hashes stayed
stable. This is a Form-WIP superset, not Form or physical/native acceptance.
Receipts and source manifests are under
`build/tmp/prepared-layout-20261018/admission-green-{debug,release}/`.
The test uses an existing off-lock callback fixture, not a new production hook.
No public API, owner, lock, queue or retry loop was added. The selected prepared
layout migration remains open beyond this final-admission prerequisite.

**2026-10-17 DD-08 prerequisite: explicit-boundary Session GC-owner
consistency repair complete at its bounded FreeBSD scope.** The maintainer
requested this roadmap and approved resolving the shared attachment procedure
as a separate structural unit. The Form implementation remains preserved,
uncommitted and unaccepted while the remaining attachment/layout contract is
settled.

The repair makes GC-owner propagation stop at explicit child boundaries.
Ordinary descendants inherit the receiver's owner; an explicit descendant and
its ordinary descendants retain their existing owner, matching direct
explicit-child attachment. Detach retains ownership. This is an authority-local
consistency repair, not permission for arbitrary cross-Session Window lifetime.
The lasting contract is in
[Boundary Target Lifetime](../protocol/boundary-target-lifetime.md).

The regression uses six reclaim-counted Widgets and two actual Session owners.
It covers ordinary/explicit/ordinary nesting, reparent, detach, a one-shot
failure after partial boundary publication, exact rollback state and primary
exception, and physical reclamation by the correct owner. Test cleanup retains
unconsumed destruction tokens and fail-stops before stack owners unwind if
ownership cannot be settled.

Validation on canonical base `9b6d0eb987bdd3e0244dec08d4f3c885182d8413`:
- Focused FreeBSD Debug `Protocol_Locking`: **1 suite, 12 cases,
  65 assertions, exit 0**.
- FreeBSD Debug and Release: each **122 suites, 1,306 cases,
  103,527 assertions, zero failures/errors/diagnostics, exit 0**.
- Both profiles passed demo build, Ada SDK, Theme boundary, C ABI,
  C/Ada consumer smoke and systray test/acceptance-build gates.
- Native X11 ran on owned authenticated Xvfb; owned processes stopped normally.
  This is not physical desktop or native-font acceptance.
- These builds contain the preserved Form WIP. The six GC-unit source/test/
  contract files match the isolated unit manifest, and the focused scenario
  exercises the GC path independently of Form placement/geometry. There is no
  clean-baseline GC-only run. Independent review accepts this evidence for the
  bounded backend-neutral condition; it does not accept Form.
- Linux native Wayland, separate XWayland, macOS validation and guarded host
  alignment remain blocked pending authorization to upload the source archive
  and manifest. No transfer or alignment occurred in this unit.

Exact file hashes, dependency archive and test binary identities, commands,
terminal results and logs are retained under
`build/tmp/gc-owner-boundary-20261016/` (`manifest.json`,
`canonical-focused-receipt.json`, `final-validation.json`,
`focused-debug.log` and `canonical-superset-{debug,release}/`).
Earlier transient Clair build failures and the corrected Ada aggregate warning
are retained; subsequent builds passed without changing Clair.

The shared attachment prerequisite remains open. Review found missing
ancestor-cycle admission, specialized-container post-completion validation,
blocking cross-boundary acquisition, and callback work during structural
publication. The 2026-10-18 final-admission unit addresses the specialized
validation gap only; the other structural gaps remain open. The direct-self regression exposed an unguarded failure; a local
guard alone does not resolve the general contract. Passing Form-superset tests
therefore cannot establish DD-08 acceptance.

List_View currently realizes rows synchronously during locked Arrange, while
image-resource preparation requires parent/child LCBS to be absent. Resolving
this safely requires an explicit layout preparation/publication contract.
A staged planning design would prepare candidate layout, Scroll, visibility,
input retirement and row/resource ownership before publication, with explicit
callback observations and bounded candidate storage. A continuation design
would release active authorities and resume without replay, requiring explicit
in-progress observation/reentry rules and revalidation of all retained state.
The maintainer selected the staged design on 2026-10-18. Implementation must
capture owned immutable inputs under the exact LCBS boundary, prepare outside
all relevant logical authority, then revalidate lifetime, parent and input
versions before publication. Bound candidate storage and work; do not retry or
replay arbitrary Arrange/callbacks. Preserve synchronous completion and nested
boundaries. Current Arrange can commit a child before a later child fails;
this selection does not promise whole-subtree atomicity.
Do not add a Form-only restriction, hidden task-local guard, global topology
lock or subtree lock-set.

**Exact resume:** implement the selected shared preparation/publication contract
in bounded, independently validated units; preserve the current Form work.
Final specialized admission and terminal receiver publication guards are
implemented, followed by the bounded built-in Label and Row/Column prepared
pipeline with shared immutable arithmetic and explicit staged Form/Label
integration and bounded Form Row/Column cells. Extend the contract to remaining
Form controls, other deeper/general containers, Grid and immutable List_View adapter/row
inputs, owner-bound Scroll publication and remaining legacy callbacks. The
Label-root implementation does not accept Form or close that broader migration. Use the
later Scroll checkpoint for completed native verification; perform any separate
main-checkout alignment only within its authorized scope. Physical comfort, fallback fonts,
native baseline evaluation, DD-07 Nimf migration, AD-12 and Windows acceptance
remain separate gates.

The preserved Form proposal and its uncommitted API remain described in
[Layout](../architecture/layout-model.md#shared-column-form). This worktree
contains its Ada/C surface, demo, SDK and deterministic/real-text tests; the
shared prerequisite above is still required before acceptance.

### DD-07 completed automatic uniform height

**2026-10-09 DD-07 automatic uniform List_View height — automated acceptance complete.**
The maintainer approved replacing the unexplained default literal 40 with one
effective font line height plus list-specific vertical padding. Explicit uniform
heights remain supported. The originally reported Nimf shortcut list adopted the
Guiyom default and sized its viewport to three rows: 40 logical units produces
80 physical pixels per row at the confirmed 2x scale. Its rows are Labels, not
Layout.Row spacing. This work changes Guiyom only.

Preserve arithmetic virtualization, bounded visible-row reuse, selection and
coherent Scroll/hit geometry. Do not scan model content, add variable-height
indexing, or create a hidden Provider. Font work must run outside LCBS through
an existing owner/handoff boundary; publication must reject stale font, Theme,
text scale, factory and boundary observations. Unprepared or failed automatic
metrics must not expose a guessed/stale resolved height. Creation before Provider
binding, explicit/automatic transitions, Theme/font changes, extreme arithmetic,
partial arrangement and cleanup uncertainty require regressions.

The selected API uses `AUTO_ITEM_HEIGHT = 0` by default, positive explicit
heights, and `preferred_visible_rows` as an optional viewport preference. A
Window owns one current default-font line metric and its exact scratch Layout.
An existing visual opportunity captures inputs under LCBS, shapes and destroys
scratch outside LCBS, and publishes only the current key. Pending layout uses
existing rearm and arrangement-unavailable behavior; no new queue or worker is
introduced. Same-key provider failure does not self-spin. Each visual callback
still performs one bounded LCBS demand check, even without an automatic List.
The new Guiyom Theme default is 2 logical units of row padding on each side,
separate from painted selection inset.

Migration: `List_View.create (adapter, preferred_visible_rows => 3)` expresses a
font-responsive three-row preference, including an empty model. Parent constraints
still govern allocation. `create` followed immediately by `get_item_height` in
automatic mode now raises while detached/unprepared; callers must not use it to
freeze a viewport before metrics exist. A positive `item_height` preserves the
explicit uniform path. The C constructor accepts the same zero/positive meaning.
The original Nimf create/get/fixed-viewport sequence required this migration.
The 2026-10-31 read-only audit in Current Checkpoint verifies that Nimf now
uses automatic height with a five-row preference, matching its current policy.
Native default-font/2x graphical acceptance remains unverified; Nimf edits
remain outside this change.

The retained RED fails the previous guessed-height behavior. Focused validation
currently passes 50 cases / 433 assertions, including a real Skia line-box oracle,
1.25x/2x display-scale invariance, text-scale/font growth, pending scroll-position
preservation, explicit/auto transitions and empty-list N-row sizing. An actual
Window/Session test discovers demand without direct List measure/arrange,
discards a result whose Theme changed during compute, and automatically publishes
the next key. Injected provider compute failure verifies scratch settlement and
no same-key retry/spin. These are automated component/owner checks, not physical
Nimf acceptance. Final matching-source FreeBSD debug and release each pass
120 suites / 1,245 cases / 93,116 assertions, with zero failures, errors or
diagnostics, plus all twelve maintained dependency/test/demo/IME-probe/SDK/Theme/
ABI/C/Ada/tray/cleanup gates. This includes the final zero/extreme padding and
preferred-row product overflow assertions and Theme invalid-representation check.
The 824-source aggregate is
`e48ea70e2e97838efe853431d5c92bcf0965e194ec63296089195df66bb4e8fc`
at baseline `74ab3f821306830ef41ba6e746903b7dcd004fd0`, unchanged across both
profiles. Evidence lives in `build/tmp/list-auto-height/final/`; the initial RED
and focused logs remain in its parent directory. Independent source review is clear.

The first combined gate job hit its 300-second execution deadline during release
without a test assertion failure; its partial log is preserved and the completed
debug result retained. After all owned processes settled, release alone completed
against the exact same source. Clair HEAD advanced from b2e4302 to cf4bb9e by
committing already-present working-tree changes; every captured source/build/
public-input hash remained identical. Both revision records and dependency
artifact hashes are retained, rather than treating commit-title text as evidence.

Malformed provider zero/negative line outputs are guarded in source; the new
injection covers compute failure, not malformed extents. Uncertain scratch
release and LCBS settlement guards are source-reviewed, without new compound
failure injection. Direct Tester failure/retry-suppression does not demonstrate
recovery from production Session terminal failure.

Current normative owners: [Layout](../architecture/layout-model.md),
[Theme](../architecture/theme-model.md), and
[Window metric ownership](../architecture/package-boundaries.md#window-default-line-metrics).
Exact resume: consumer migration to the public viewport intent and physical
Nimf/default-font acceptance. Native desktop/font/theme matrix and Windows/Cocoa
native compilation/runtime remain open. The maintainer approved committing this completed automated unit; the
consumer and physical acceptance gates above remain open.

### DD-06 completed common item-state presentation

**2026-10-08 DD-06 common item-state presentation — automated acceptance complete.**
The maintainer approved a common neutral hover/press presentation for Menu,
List_View and Combo popup rows after comparing the native demo. Preserve full
row allocation, hit targets, selection/activation, keyboard navigation and
existing focus ownership. Apply the same bounded inset-rounded state geometry
to hover, press and selection, starting with the existing menu's 4-unit
horizontal and 2-unit vertical inset and Theme corner radius. Persistent
selection remains distinct from transient hover; menu-open and focus remain
separate logical conditions.

Before DD-06, Menu locally blended normal/pressed control colors and drew an
inset rounded surface; List_View drew full-row square hover/selection/press
surfaces using generic control hover and primary press colors. Combo delegated
row backgrounds to List_View, while its built-in Label used ordinary text even
over selection, including Dark's light text over the pale selection surface.
DD-06 resolves paired foreground and background from one coherent observation,
without restyling arbitrary adapter-owned content or adding a duplicate Combo
background painter.

DD-06 extends existing Theme/Widget presentation owners with bounded stateless
resolution. It adds no scheduler, queue, cache, global state, selector framework
or speculative presentation-mode API. Preserve LCBS state authority and exact
input receipts; only resolved paint values and retained resources cross the
existing render boundary. DCTR native-control transport and EBRA execution
ownership remain unchanged. Follow [Architecture Principles](../architecture/architecture-principles.md),
[Theme Model](../architecture/theme-model.md) and [Failure Model](../architecture/failure-model.md).

Toolkit evidence supports distinguishing semantic states, not one universal
shape. GTK [3.24.38 Adwaita](https://raw.githubusercontent.com/GNOME/gtk/3.24.38/gtk/theme/Adwaita/_common.scss)
uses different generic-row and menu hover treatments; GTK
[4.16.0 Default](https://raw.githubusercontent.com/GNOME/gtk/4.16.0/gtk/theme/Default/_common.scss)
has dropdown/popover-specific rounded row rules. Qt
[6.8.0 Combo delegates](https://raw.githubusercontent.com/qt/qtbase/v6.8.0/src/widgets/widgets/qcombobox.cpp)
can map a current menu candidate to style selection while separately marking
the committed value; its [current-index contract](https://doc.qt.io/qt-6.8/qitemselectionmodel.html#setCurrentIndex)
also distinguishes current from selection. WPF
[8.0.0 Aero2](https://github.com/dotnet/wpf/blob/v8.0.0/src/Microsoft.DotNet.Wpf/src/Themes/PresentationFramework.Aero2/Themes/Aero2.NormalColor.xaml#L7817-L7899)
uses square item surfaces. The inspected, unpinned
[WinUI main template](https://github.com/microsoft/microsoft-ui-xaml/blob/main/controls/dev/ComboBox/ComboBox_themeresources.xaml)
uses inset rounded Combo rows and distinct selected-hover resources.
Guiyom's common rounded policy is an explicit design choice; none of these
sources authorizes changing Guiyom's selection/navigation behavior.

File_Dialog is another built-in List consumer: its prior text began at row x0.
A bounded owned-content shell now measures and arranges its Label inside an
explicit inset so selected text does not begin in the unfilled side gutter.
Full row allocation, hit testing and uniform height remain unchanged; effective
text width is reduced and forced tiny/wrapped content requires regression checks.

The retained RED establishes the previous square/full-row divergence before
production edits. Final focused validation passes 11 suites, 160 cases and
3,655 assertions with zero failures, errors or diagnostics. Coverage includes
Light/Dark, display scales 1/1.25/2, selected+hover/press, disabled selection,
tiny/maximal geometry, unchanged row allocation, custom-adapter ownership,
selection foreground updates without rebind in both built-in consumers, and
long/tiny directory content. Existing provider fault injection verifies
paint failure followed by same-color retry without extra scheduling and failed
first directory binding without repeated allocation; teardown returns known
resource counts. Ambiguous detached-child destruction is guarded and
source-reviewed, not a newly executed destructive fault scenario.

Matching-source FreeBSD debug and release each pass 120 suites, 1,227 cases and
90,151 assertions, zero failures/errors/diagnostics, plus all eleven maintained
build/SDK/Theme/ABI/C/Ada/tray/cleanup gates. The 12-launcher fixture passes.
Independent source review found no blocking issue. The 804-file source aggregate is
`06f909b41ade5590bbe61c99901bf8ed9098e8a4d4dbe19e8f6af89df8a731ba`
at HEAD d5f9e093e6e6fe4926163d4d531142b555294707, unchanged across both profiles.
Evidence and review snapshots are under
build/tmp/default-ui-density/item-surface/, with final receipts in final/.

At 2026-10-08 22:43:53 UTC, the maintainer reported “It works as intended. Looks good.”
This accepts the reported DD-06 screen
appearance and behavior. It does not establish exhaustive Light/Dark, platform
or scale coverage.

Exact resume: broader baseline-form familiarity and the shared-column design
review below. The 2026-10-09 read-only review records current API constraints,
official precedents and regression requirements; public API and narrow-width
policy remain unselected. Reopen DD-06 on a concrete new issue. Directory content retains the existing fixed row height and
adds one owned Widget per pooled visible row; it does not guarantee fitting
arbitrary oversized text. Custom adapters continue to own their content colors.
The maintainer authorized a local commit; pushing remains out of scope.

### DD-05 completed popup width and placement

**2026-10-08 popup width and placement automated acceptance complete.** The maintainer approved
the next bounded correction after commit
`078a3eb0d6c0eae3223faf8d49e930f880b41ca2`; that baseline was freshly verified
clean. The earlier content-height repair remains the validated baseline below.
Its passing tests do not validate the new width/placement edits.

DD-05 resolves popup width as
`min(client width, max(anchor width, widest natural item text + actual insets))`,
then measure Word-wrapped height at that final width. Retain the 32-unit uniform
row floor and 200-unit viewport cap. Window owns a coherent anchor/client
placement snapshot: use below when the desired height fits, otherwise above
when it fits, otherwise the side with more room (ties below), capped to that
side's available height. Do not slide vertically across the anchor to force a
fit. Align horizontally to the anchor's leading edge using existing direction
support, then clamp within the client. Client constraints override an oversized
anchor; zero available area admits no interactive rows.

Combo owns content metrics through its existing Session work item: a finite
natural-width pass followed by a wrapped-height pass, with width scanning allowed
to stop once the client cap is reached. Preserve one scratch Layout/item buffer
and coalesced demand; add no per-item cache, UI-frame full scan or scheduler.
Content, font/text scale, provider, insets, anchor width and client width belong
to measurement dependencies. Position/vertical-room changes only reposition
when metrics remain valid; palette-only changes reuse measurement. Actual
intrinsic-metric overflow remains an explicit provider failure rather than an
invented anchor-width fallback.

Regression-first checks cover natural short/long/multiline content, final-width
height reflow, above/below/tie/zero-space placement, live dependency changes,
no-rescan cases, stale publication, failure cleanup and exact input bounds.
Logical inset remains 24 units on both existing paths: the legacy
`to_physical_extent` helper validates scale but does not multiply it. There is
no separate padding scale defect to repair. Test integer/fractional display
scales as an invariant.

Implementation stays within the existing Combo, Window presentation and Session
owners under [Architecture Principles](../architecture/architecture-principles.md)
and [Failure Model](../architecture/failure-model.md). Only the relevant opt-in
root popup changes; generic overlays, Menu and Tooltip retain their policies.
Whole-item provider shaping remains non-preemptible, and this work does not
promise bounded vendor memory or eliminate existing visible Label shaping cost.

Final focused integration passes 7 suites, 110 cases and 906 assertions,
including actual natural-width/wrapped-height expectations, unselected widest
content, live anchor/client changes, no-rescan cases, zero-area painting/input
and positive-area restoration. Window's separate 6-case/64-assertion matrix
covers exact authority, side selection and extreme endpoints. Retained REDs
establish the former client-wide width, wrong-side placement and five stale
placeholder commands at zero height.

Matching-source FreeBSD debug and release each pass 120 suites, 1,223 cases and
90,073 assertions, zero failures/errors/diagnostics. Both pass all eleven
maintained test/build/SDK/Theme/ABI/C/Ada/tray/cleanup gates. The 12-launcher
fixture also passes. Independent final source review is clear. The 800-file
manifest aggregate is
`eae7eaa3d46a39a51464b2d576a51c371692ffd54bbd4a331da446de22f52889`
at HEAD `078a3eb0d6c0eae3223faf8d49e930f880b41ca2`, unchanged across both profiles.
Evidence is under `build/tmp/default-ui-density/popup-geometry/final/`.

At 2026-10-08 19:12 UTC, the maintainer reported “The reported problem is resolved.”
This records physical UI acceptance for
the reported DD-05 popup width/placement problem. It does not establish exhaustive
platform, theme or scale acceptance, or acceptance of all baseline forms.

Exact resume: native baseline-form review and the separately scoped shared-column
composition capability. DD-05 selects no further implementation. Broader visual
coverage and the stated provider latency/memory limits remain separate. No
commit or push was made for this new work unit.

### Committed content-height baseline

**2026-10-08 automated content-fit repair complete.** Combo popup rows now
preserve accepted Word-wrapped content using a content-derived uniform height
with the existing 32-unit floor. The 200-unit limit caps the viewport, not row
content. Live item, width, typography and relevant metric changes prepare a new
coherent result; pending/failure status remains dismissible and does not expose
stale rows. No general density values, byte cap or single-line policy changed.

The existing List_View owner separates requested and arranged height, fences
failed row geometry, and preserves selection/scroll/input coherence. Its internal
row visibility no longer rearms unchanged layout. The original pointer claim is
rechecked after selection callbacks, preventing retired popup input from
activating or dismissing a replacement. Window live layout and preparation
callbacks are separate internal opt-ins; Menu/Tooltip behavior is unchanged.
Current contracts are owned by [Layout](../architecture/layout-model.md#86-scrollable-viewport-minimum-contract)
and [Package Boundaries](../architecture/package-boundaries.md#widget-presentation-boundary).

Matching-source FreeBSD debug and release each pass **120 suites, 1,217 cases
and 89,953 assertions**, zero failures/errors/diagnostics. Both profiles pass all
eleven maintained test/build/SDK/Theme/ABI/C/Ada/tray/cleanup gates. The
12-launcher build-runner fixture also passes. Final focused integration passes
7 suites, 104 cases and 786 assertions. The original content-floor regression
is now canonical. Independent review found no remaining scoped source blocker.

The 800-file source manifest is based on HEAD
`da36ed7ce2ddf6ad20bb078a1d4272b785a92b19`, aggregate SHA256
`012bae7c2bc02b361afe7db4f85d6be7863699e17e713b273159e289177cbf20`.
Both profile manifests match before and after execution. Evidence is retained
under `build/tmp/default-ui-density/final/`; focused and isolated cleanup
evidence is under `combo/` and `combo-cleanup/` in the same audit directory.

Safe preparation failures, repeated add/open/close resource baselines,
reparent-away/back recovery, coalescing, queue rejection and stale activation are
tested. Separate bounded child processes verify scratch-destroy and provider-
release quarantine: one Work remains retained, admission closes, and destructive
cleanup is not retried. Those probes intentionally exit their isolated process;
they do not claim normal finalization or recovery from ambiguous ownership.
Unknown Widget/Boundary/Registry release paths remain source-reviewed, without
new production fault hooks.

Preparation uses the existing Session worker owner for the new all-item maximum
scan, retaining one item buffer and one scratch Layout. Measurements recorded
355-395 ms for 10,000 short entries and 100-140 ms for one 410,000-byte item.
Whole-item shaping remains non-preemptible; existing visible/selected Label
shaping and shared provider construction contention retain their existing costs.
This is not a hard UI-latency or vendor-memory guarantee.

Remaining work belongs to native mixed-form review and the separate shared-column
composition gap. Toolkit runtime comparison covers the documented GTK4/Qt common
core; WPF/WinUI remain primary-source comparisons. Familiarity, reading comfort
and physical target usability are not established by geometry tests. This
completed unit was committed as 078a3eb; it was not pushed.

### Completed audit baseline

2026-10-08 UTC. Active audit requested by the maintainer: ordinary application
composition should use familiar desktop defaults without individual control
size corrections. Toolkit comparison is a required part of this work.
The initial source baseline is `da36ed7ce2ddf6ad20bb078a1d4272b785a92b19`;
the worktree was clean before this documentation-only checkpoint.

DD-01 source inventory and an initial mixed-form measurement slice are complete.
DD-02 includes matched GTK4/Qt Fusion common-core runtime geometry, plus
WPF/WinUI primary-source guidance. The existing Combo popup loses measured content height
at increased font/text scale and explicit multiline text. At that audit checkpoint, its retained red
probe was outside canonical execution while a content-preserving correction was
designed; the Current Checkpoint records the accepted repair. Two new test files contain the valid form regression and explicit
probe. Production source, default values and public APIs remain unchanged.
Canonical FreeBSD debug validation passes: 120/120 suites, 1,192 cases and
89,752/89,752 assertions, zero failures/errors/diagnostics, exit 0. Release,
downstream smoke gates and native visual review were not rerun for this
test-only checkpoint.

The existing FR-03d validation remains the prior baseline, not new density
evidence: `build/tmp/focus-audit/focused-shadow-receipt.json` records 798
source files, aggregate
`371d91a1049ffa22846b0f430d938d364704d79b27f0d47950eaff809ee98c57`,
and FreeBSD debug/release 119 suites, 1,191 cases, 89,608 assertions each.
[Focus Indication](focus-indication.md#current-checkpoint) owns its accepted
physical scope and remaining gates.
The initial audit verified all 798 current file hashes against that retained
source manifest with no mismatch. Documentation whitespace and local-link checks
pass; at that documentation-only checkpoint only the roadmap and portfolio index
were changed. The later test-only measurement slice is recorded below.

After DD-05, review the raw and semantic baseline forms natively and scope
shared content-sized label columns as a separate composition capability. Do not
change broad density values from these measurements alone. This does not resume
the CPU/GPU track or modify Nimf.

## Goal and Decision Criteria

The goal is a coherent, recognizable desktop default system for developers and
users. Absence of a universal toolkit standard is not a reason to preserve an
incoherent result. Conversely, a different number is not itself a defect.
Measure common practice, the resulting whole form, and the work required to
compose it.

Evaluate two deliberately separate baselines:

1. **Raw defaults:** ordinary constructors, canonical Window Theme, default
   size policy, no per-control dimensions, padding or font changes. Record
   the minimal container choices needed to express the same structure.
2. **Idiomatic composition:** the same content with explicit page inset,
   related-row gap, group gap and normal label/control alignment. These
   semantic composition choices are allowed and counted separately from
   corrective control overrides. Compare settings wrappers only with this
   baseline, never with an isolated raw control.

The reference form contains a section heading and description, Check_Box,
Radio_Button group, labeled Switch, separate Label plus Text_Field, Label plus
Combo_Box, collapsed/expanded Expander with nested settings, and an action
button row. A second dense form adds a List_View viewport and tabs. Keep text,
order, semantic grouping and available client area identical between toolkits.

For each form record:

- measured minimum/preferred size, committed allocation and row pitch;
- content/indicator bounds, label origins and baselines, full activation region,
  and focus/relief paint overflow as separate rectangles;
- control-to-label, related-row and group separation; distinguish a component's
  internal clearance from the parent's gap and inset;
- whether aligned controls have a consistent visual center/baseline and whether
  multiline content preserves the intended grouping and reading order;
- necessary setup calls and necessary corrective per-control overrides, grouped
  by purpose, plus repeated constants and special cases; report zero only after
  actually constructing the form;
- clipping, overlap, unreachable input, unstable state geometry and unexpected
  size changes under the conditions below.

Developer predictability, reading effort, target recognition and click accuracy
are evaluation hypotheses until representative tasks or maintainer review supply
evidence. Source formulas alone do not measure familiarity or user perception.
The acceptance target is no per-control correction required for an ordinary
mixed form at the selected desktop baseline; semantic layout setup remains
explicit and must be small, consistent and documented.

## Owners and Engineering Gates

Use the existing [layout](../architecture/layout-model.md),
[Theme](../architecture/theme-model.md),
[HiDPI](../architecture/hidpi-model.md),
[UI Design Guide](../UI-DESIGN-GUIDE.md),
[architecture principles](../architecture/architecture-principles.md),
[failure model](../architecture/failure-model.md) and
[testing policy](../policies/TESTING-POLICY.md) as the contract owners.

- Content determines intrinsic size; a policy minimum may add clearance but
  must not replace measured font, multiline or indicator requirements.
  Uniform virtualized rows are an explicit separate policy to evaluate, not
  permission to force every control to one fixed height.
- Container gap/padding and child options remain layout-owned. Theme metrics
  describe component-internal geometry. Familiar defaults do not imply
  silently reading application Box gaps from Theme.
- DCTR means Display Command Transport & Recovery; LCBS means Logical-State
  Cached-Boundary Synchronization; EBRA means Execution-Boundary Runtime
  Architecture. Layout and Theme mutations remain logical state under the exact
  LCBS boundary, with invalidation after release. No new Display command or
  execution owner is justified by density work; Renderer consumes immutable
  resolved values, never live Theme or Widget state.
- Large/deep trees, long-running font/theme changes, repeated construction and
  extreme extents are stage-entry constraints. Preserve bounded work and
  resources, checked/saturating arithmetic at the owning boundary, equal-setter
  no-ops, lazy Theme observation and old render-resource lifetime.
- Preserve first-failure reporting and known ownership during preparation,
  publication, scheduling and cleanup. Do not manufacture successful fallback
  dimensions after an internal contract violation.
- Prefer the smallest complete change to the existing owner. Structural or
  architectural defects require corrections at that owner, including bounded
  refactoring when required. Do not add a density manager, registry, parallel
  style tree, new cache, compatibility adapter or application-specific preset.
  This development-stage project makes no API backward-compatibility promise.
- Every stage asks what can be removed, merged, deferred or replaced by a
  reference. This roadmap owns work/evidence, not another normative layout
  specification.

## DD-01 Source and Composition Audit

Status: **source inventory and initial partial-form measurements complete;
broader geometry/native acceptance pending**.

The following is an audit snapshot at the source baseline above, not a second
maintained API inventory. Concrete paths resolve under `src/guiyom/`; Widget
paths below are relative to `src/guiyom/widget/`.

Let H be the actual measured label height under the selected text provider,
font, text scale and constraints. These formulas describe ordinary unforced
intrinsic geometry; parent constraints remain final authority.

| Surface | Source-confirmed default / intrinsic rule | Audit implication |
| --- | --- | --- |
| Canonical Light/Dark | `guiyom-theme-guiyom.adb:canonical_typography/canonical_metrics`: sans-serif 14; horizontal padding 12, generic vertical 6, internal spacing 6, indicator 16, relief 2 | Same geometric metrics in both palettes; actual H is provider/font-dependent |
| Widget size policy | `guiyom.ads:DEFAULT_SIZE_POLICY`, `guiyom-widget.ads`: minimum/preferred/maximum unspecified | No generic fixed-height clamp |
| Row/Column | `layouts/guiyom-widget-layout-{row,column,box}.{ads,adb}`: no-argument constructors; gap 0, padding 0, child grow 0; cross-axis allocation fills inner extent | Raw children touch their allocations; positive main-axis surplus is not distributed without grow; compare composition before changing this contract |
| Grid/Flow | `layouts/guiyom-widget-layout-{grid,flow}.ads`: gap/padding 0; Grid default track weight 1 | Topology and shared column alignment are explicit; assess setup friction separately from control metrics |
| Label | `guiyom-widget-label.{ads,adb}:on_measure/on_draw`: default Theme font, leading horizontal alignment; content measurement and vertically centered paint | A stretched Row label can center with its control without a height override; empty-text strut depends on the provider and needs a matched measurement |
| Check_Box/Radio_Button | `toggles/guiyom-widget-{check_box,radio_button}.adb:on_measure`: max(H,16)+8; label x=12+16+6 | Shared recently selected vertical padding 4; their full allocation is the activation region, not merely the indicator |
| Switch | `toggles/guiyom-widget-switch.adb:on_measure/on_arrange`: max(H,16)+12; track width 32; label x=12+32+6 | Larger leading slot than Check/Radio is source-confirmed; assess labeled-control versus separate-label/trailing-control composition rather than forcing equal origins blindly |
| Button | `guiyom-widget-button.adb:on_measure/on_arrange`: H+12+2; content centered in front excluding reserved relief | Allocation, front rectangle and focus overflow differ; relief remains reserved even when focus suppresses its underlay |
| Text_Field | `guiyom-widget-text_field.adb:on_measure`: measured text/placeholder height +12; minimum/preferred width 160 | Horizontal scrolling field policy differs from a wrapping Label; zero size before a bound layout is not a valid attached-form baseline |
| Combo_Box face | `guiyom-widget-combo_box.adb:on_measure`: max(32,H+12); arrow area 24, horizontal padding 12 | Face is content-driven; minimum 32 is widget-local rather than a Theme metric |
| Combo_Box popup | same body: `POPUP_ITEM_HEIGHT=32`, `POPUP_MAX_HEIGHT=200`, `Combo_Item.on_measure`, `create_popup_list` | Private row height stays 32 independently of measured label height; increased-font/multiline content fit needs a regression |
| Expander | `guiyom-widget-expander.adb:on_measure`: max(24,max(H,16)+4); title x=12+16+6; expanded-body bottom padding 6 | Header and body policy are separate; content indentation and nested grouping need whole-form evaluation |
| List_View | `guiyom-widget-list_view.{ads,adb}`: explicit uniform item-height default 40; viewport preferred size follows finite constraints; rows use the selected item height | Not a content-sized form row; unbounded preferred viewport falls back to zero. Evaluate viewport setup and font-fit responsibility without replacing bounded virtualization casually |
| Tab_View header | `guiyom-widget-tab_view.adb:synchronize_header_layout_locked/on_measure`: max(32,H+12); common header height across tabs | Selected page plus header drives composition; narrow-window navigation and long titles remain in DD-01 |
| Menu item/header | `menus/guiyom-widget-menu_item_view.adb:on_measure`: max(32,H+12) | State surface and contained focus outline are not additional row height |
| Image_Button | `guiyom-widget-image_button.adb:on_measure`: minimum front diameter 32, content padding 8 plus circular containment; vertical relief 2 | Compare an icon target with an icon target, not a text-only row; image content may raise the diameter |

With H=19 only as an illustration, Check/Radio, Switch, Expander header, Button,
Text_Field, Combo face and Tab/Menu header give 27, 31, 24, 33, 31, 32 and 32
logical units respectively. These are calculated examples, not a measured
mixed-form result or universal font metrics. A parent's gap is added separately.
The legacy helper `Widget.to_physical_extent` currently validates the scale and
returns the logical extent unchanged; do not multiply these values twice.

Additional source inventory is complete at desk-audit depth:

- Grid uses explicit cell topology and proportional track weights (default 1),
  stretching children across their complete cell/span. Equal tracks are not
  automatically content-sized label/value columns. Flow has zero inset/gap,
  top-aligned wrapping, one gap for both axes and no child remeasurement in
  arrange. Stack measures all pages, including hidden ones, for its stable max
  envelope, then allocates the visible page the full extent.
  `Layout.Proportional` is an internal arithmetic adapter, not another layout.
- Scroll_Viewport defaults both axes Scrollable; finite constraints set the preferred
  viewport, otherwise measured content does. It has no implicit padding or
  scrollbar and performs bounded corrective remeasurement for changed constrained
  viewport width. Frame adds only twice the resolved border (canonical 1),
  without implicit padding or a viewport clip.
- Hyperlink has a 24 minimum per axis and centers/clamps its label. Progress_Bar
  canonical minimum/preferred are 32x16/128x16. Scroll_Bar canonical intrinsic
  size is 48x12 or the vertical transpose. These are role-specific targets.
- Dialog supplies only a caller-sized modal Window. File_Dialog explicitly uses
  640x420, uniform list rows 36, root gap 10/inset 12 and inner action/location
  gaps 8. About uses420x200 or420x320 with logo, root/body gap 12, inset 12 and
  title font 20. These compositions are not raw Widget defaults; file-row font
  fit remains a separate measurement candidate.
- The demo explicitly uses main gap/inset 16, sidebar gap 6 and page gap 12.
  Basics places labels and fields consecutively with the same 12 gap, without
  smaller within-pair grouping. Selection presents some choices in Rows,
  Combo standalone and Expander content at gap 6. It is a gallery, not evidence
  that the matched settings form already exists. Its explicit Grid weight 1
  loops repeat the default and are not necessary setup calls.

Source owners: `layouts/guiyom-widget-layout-{grid,flow,stack,proportional}.{ads,adb}`,
`guiyom-widget-{scroll_viewport,frame,hyperlink,progress_bar,scroll_bar,dialog,file_dialog,about_dialog}.adb`,
and `demo/guiyom_demo.adb:581-625`,
`demo/guiyom_demo_pages.adb:1674-1722,1846-1936,2198-2244`.
These conclusions establish current source behavior, not unmeasured visual
quality, target comfort or complete composite-content fit.

### Initial findings and classification

- **Intentional difference DD-I1:** zero raw container gap/padding and explicit
  grow are documented layout policy. This remains eligible for ergonomic review;
  being intentional is not evidence that the ordinary composition is sufficient.
- **Ergonomic gap candidate DD-E1:** mixed content-driven rows use several
  clearances and floors, and the leading label slot differs between Switch and
  Check/Radio/Expander. Determine which differences support role recognition and
  which require corrective setup in the matched form. No arbitrary equal-height
  or equal-origin change is selected.
- **Corrected defect DD-C1:** the baseline private Combo popup row fixed at 32
  discarded measured content height under large fonts, independent text scale
  and multiline input. Content-derived uniform allocation and deterministic
  popup hit/scroll/lifecycle integration now pass. Operator visual review remains
  open; general variable-height List_View policy is outside this repair.
- **Measurement pending DD-M2:** zero-gap paint overflow, baseline alignment,
  narrow/multiline grouping, translations and row targets require complete
  allocation/paint/hit evidence. Font size is not text height.
- **Documentation ambiguity DD-D1:** the UI guide says decorative shadows do not
  participate in measurement, while Theme and Button explicitly reserve
  `control_relief_extent`. Determine whether the intended distinction is
  decorative paint overflow versus reserved structural relief, then clarify the
  owning guide if necessary. Do not remove tested relief geometry incidentally.
- The requested familiar-default goal remains unaccepted: passing partial form
  geometry does not establish native readability or minimum developer friction.

## DD-02 Cross-Toolkit Comparison

Status: **primary-source research and bounded GTK4/Qt Fusion runtime geometry
complete; other families and native visual/task acceptance remain pending**.

Pin package version or commit, theme/style, OS/backend, text provider, resolved
font, logical client area, display scale, text scale and input context before
collecting comparable results. A moving branch or current guidance is evidence
of a design approach, not a reproducible numerical baseline.

| Family and evidence scope | Source facts relevant to this audit | Comparison limits |
| --- | --- | --- |
| GTK 4.18.6 Default | Checkbutton padding 4; indicator content 14 plus borders gives nominal outer 16; internal gap 4 | Approximately max(H,16)+8 for ordinary raw labeled control; not an entire settings row |
| GTK 3.24.38 Adwaita | Check/radio vertical padding 2 | Older raw desktop baseline is denser; do not merge GTK3 and GTK4 into one default |
| Qt 6.8 QCommonStyle / Fusion | Layout spacing 6; child/window margins 9/11 with DPI handling; Fusion text-dominated check/radio approximately H+5 | Style-specific; QFormLayout inherits style/parent conventions and is a separate semantic form baseline |
| WPF .NET desktop API 9/10 documentation | FrameworkElement.Margin default 0; StackPanel has no Spacing property | Requires app-level margin/layout choices; exact control templates and theme version still to pin |
| WinUI current Microsoft guidance | Default and compact densities; compact recommended for productivity/settings; spacing guidance gives 8 between buttons and 12 control-to-label | Recommendations are not raw container defaults; package/theme/template version and exact minima still to pin |
| libadwaita main snapshot | ActionRow header minimum 50, horizontal margins 12, internal spacing 6, title vertical margins 6 | Separate settings wrapper baseline; not a release-pinned universal GTK row |
| Windows Community Toolkit settings wrappers | SettingsCard/SettingsExpander recommended for settings pages | Separate package/semantic composition, not raw WinUI ToggleSwitch or StackPanel |

Primary sources:

- [GTK4 Box spacing property](https://docs.gtk.org/gtk4/property.Box.spacing.html),
  [constructor requiring a spacing argument](https://docs.gtk.org/gtk4/ctor.Box.new.html),
  [zero widget margin](https://docs.gtk.org/gtk4/property.Widget.margin-top.html),
  [GTK 4.18.6 Default stylesheet](https://raw.githubusercontent.com/GNOME/gtk/4.18.6/gtk/theme/Default/_common.scss).
- [GTK 3.24.38 Adwaita stylesheet](https://github.com/GNOME/gtk/blob/3.24.38/gtk/theme/Adwaita/_common.scss#L2800-L2831);
  the existing [Theme Presets](theme-presets.md#current-checkpoint) comparison
  owns the earlier selected Check/Radio density evidence.
- [Qt 6.8 QCommonStyle](https://raw.githubusercontent.com/qt/qtbase/6.8/src/widgets/styles/qcommonstyle.cpp),
  [Qt 6.8 Fusion](https://raw.githubusercontent.com/qt/qtbase/6.8/src/widgets/styles/qfusionstyle.cpp),
  [Qt 6.8 CheckBox](https://raw.githubusercontent.com/qt/qtbase/6.8/src/widgets/widgets/qcheckbox.cpp),
  [QFormLayout](https://doc.qt.io/qt-6/qformlayout.html),
  [QBoxLayout](https://doc.qt.io/qt-6/qboxlayout.html).
- [WPF Margin](https://learn.microsoft.com/en-us/dotnet/api/system.windows.frameworkelement.margin?view=windowsdesktop-10.0),
  [WPF StackPanel](https://learn.microsoft.com/en-us/dotnet/api/system.windows.controls.stackpanel?view=windowsdesktop-9.0).
- [Windows form guidance](https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/forms),
  [spacing guidance](https://learn.microsoft.com/en-nz/windows/apps/design/style/spacing),
  [WinUI compact sizing](https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/compact-sizing),
  [settings-page guidance](https://learn.microsoft.com/en-us/windows/apps/design/app-settings/guidelines-for-app-settings).
- [libadwaita PreferencesGroup](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/main/class.PreferencesGroup.html),
  [ActionRow](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/main/class.ActionRow.html),
  [main row stylesheet](https://raw.githubusercontent.com/GNOME/libadwaita/main/src/stylesheet/widgets/_lists.scss).
- [Qt logical units](https://doc.qt.io/qt-6/highdpi.html),
  [GTK application/device scale](https://docs.gtk.org/gtk4/method.Widget.get_scale_factor.html).

These sources support a comparison envelope, not a universal spacing rule.
For example, raw GTK check/radio vertical clearance differs even between its
major versions, while Qt supplies layout style defaults and XAML commonly needs
explicit app composition. Guiyom's acceptance must address both recognizable
control geometry and a low-friction coherent form.

### Matched common-core runtime results

2026-10-08 FreeBSD 15.1-RELEASE-p4. Temporary GTK and Qt probes are under
`build/tmp/default-ui-density/`; no packages, system settings or production
source were changed. This is a small native-toolkit geometry comparison, not
a comprehensive toolkit benchmark.

The common core is heading, Check/Radio, Label plus entry, Label plus combo,
description and Apply/Cancel actions. Guiyom's Switch and Expander are excluded
because Qt Widgets has no exact native equivalents. Text and participating nested Box topology
are matched. Guiyom hides its two excluded rows, so they contribute no geometry
or gaps; GTK uses an unparented radio-group anchor outside the layout. Each toolkit keeps its intrinsic control geometry. The shared
semantic policy selects page inset 12, group gap 16 and related-row/action gap 8.
Only one application-wide font choice is imposed; no per-control height, padding
or font correction is applied.

| Toolkit and profile | Raw minimum / natural client | Semantic minimum / natural client |
| --- | --- | --- |
| Guiyom canonical Light, Skia | 196x188 /196x188 | 228x276 /228x276 |
| GTK4 4.20.4 Default/light, Pango1.57.1/Cairo | 149x198 /205x198 | 181x286 /237x286 |
| Qt6.11.1 Widgets Fusion/xcb | 206x303 /226x303 | 192x261 /194x261 |

GTK/Qt natural requests match actual allocated clients. GTK minimum heights in
the table are measured at natural width; Qt uses minimumSizeHint/sizeHint.
Guiyom records its minimum/preferred result under unbounded constraints.
The minimum widths are therefore useful facts but not identical shrink-policy
contracts. No fixed client width was imposed to hide those differences.

| Control allocation height | Guiyom | GTK4 Default | Qt Fusion |
| --- | --- | --- | --- |
| Heading / description | 19 | 20 | 20 |
| Check / Radio | 27 | 28 | 25 |
| Entry | 31 | 34 | 27 |
| Combo | 32 | 34 | 28 |
| Action button | 33 | 34 | 28 |

All dimensions are logical units at display/text scale 1. GTK and Qt run under
owned Xvfb at 96 DPI/DPR 1. Both resolve the requested sans-serif14px to Noto Sans
Regular. GTK reports fractional font height 19.067383 and a20-unit Pango pixel
label; Qt reports fractional height 19.046875, integer font metric19 and a20-unit
QLabel. Guiyom passes logical14 directly to Skia, uses its forced same-font
strut and measures a19-unit Label; the host Fontconfig sans-serif match is
Noto Sans. No independent Guiyom rendered-glyph font-file capture was performed.
Font-provider rounding and widget padding must not be conflated.

Raw Guiyom and GTK Box gap/inset are zero; GTK's constructor requires the explicit
zero spacing argument. Raw Qt preserves page margins 11, four nested wrapper
margins 9 and gap 6. Its larger raw form therefore does not imply larger controls.
The semantic profile uses six composition choices in Guiyom; GTK represents
those choices with five spacing arguments and four margin setters; Qt uses six
inset/gap assignments plus four zero-margin resets for the chosen wrappers.
These are observed setup paths, not proven minimum developer effort. This Qt
Box composition is not the separate native QFormLayout alternative.

The semantic Guiyom form is 10 units shorter than GTK and 15 taller than Qt.
For these matched interactive controls, its existing heights lie within the
inspected desktop range. No blanket padding or height reduction is justified by this evidence.
Keep content-driven growth and assess shared-column alignment and grouping
before choosing an ergonomic correction.

Evidence:
`gtk-receipt.json`, `gtk-validation.json`,
`gtk-{raw,semantic}.jsonl`, `qt-receipt.json`,
`qt-{raw,semantic}.json`, and Guiyom `focused-red.log`.
GTK's four executions match their corresponding repeats byte-for-byte; warning-
as-error compilation and final runtime jobs pass. Qt compilation and both
executions pass with empty widget stderr. Owned Xvfb instances are stopped.
Headless EGL/DRI3/device/display/keyboard diagnostics are retained separately;
they do not establish physical rendering acceptance. Initial GTK diagnostics
caused by inherited input-module setup and probe inspection were corrected;
only the final validated runs above are used.

GTK default Labels remain centered, Qt independent rows may distribute surplus
to labels, and Guiyom Labels remain leading-aligned. No alignment correction was
silently added. Paint, hit targets, native perception, non-Latin fallback,
fractional scale and accessibility acceptance remain outside this runtime slice.
WPF/WinUI and libadwaita remain source/guidance comparisons only.

### Bounded label-column comparison and recommendation

A follow-up changes only the two labels to `Name` and
`Synchronization mode` at the same 14px/1x semantic profile. Guiyom's independent
Rows place the value controls at x=59 and 167; Qt's independent HBox rows place
them at x=60 and 167. These are equivalent independent-row behavior with a
one-unit text rounding difference, not a container correctness defect.

Qt's native QFormLayout, with the same two pairs, horizontal/vertical gap 8
and zero form margin, places both values at x=167. It preserves field/combo
y=114/y=149 and heights27/28. Its preferred client is 304x261 versus 265x261 for
independent rows; both minimum hints are265x261. The shared label column reserves
space for the wider label, and the fields retain their natural/growing column.
No per-control dimensions or font changes are needed.

That form replaces two HBox wrappers with one form wrapper and two addRow calls.
The selected full composition uses nine layout setters versus ten for the
HBox version, including existing page/group/actions settings. This is not a
global minimum-call proof. Evidence: `qt-alignment-{hbox,form}.json`,
`qt-alignment-receipt.json`, and Guiyom `DENSITY unequal` observations in
`focused-red.log`.

The concrete ergonomic requirement is shared content-sized label/value columns
under unequal labels and changing fonts/translations. Existing Guiyom Row is
independent by design; Grid's proportional tracks do not automatically express
that form policy. Classify this as a composition capability/setup gap for this
scenario, not evidence that every existing layout is defective.

Recommended next slices:

1. Keep current content-driven control sizes while expanding visual acceptance;
   the matched desktop controls do not support a blanket height/padding reduction.
2. Specify a minimal shared-column form composition through existing layout
   ownership, then compare required setup and narrow/font/translation behavior
   against the measured independent-Row baseline. Do not patch each label with
   a fixed width or introduce a general layout framework without need.
3. Preserve the completed Combo content-fit/live-layout and DD-05/06 baselines
   above while evaluating this separate composition capability.

The comparison does not select a new public Form type, Grid track API,
automatic Box gap or Theme density preset. That owner/design decision follows
the demonstrated requirement and independent review.



### Shared-column design review (2026-10-09; superseded by DD-08)

Read-only review at `74e2609` confirms the composition gap above. This is a
design checkpoint, not an implemented feature or a new normative layout contract.
The [Grid specification](../../src/guiyom/widget/layouts/guiyom-widget-layout-grid.ads)
offers `create`, `add_cell` with row/column spans, and row/column weights;
generic `add_child` is rejected and there is no `set_child_cell`.
Tracks contain only proportional weights. Zero weight is not Auto: it receives
no share alongside positive weights, or equal shares when all weights are zero.
Row inherits Box spacing/padding/child-grow options and has no shared-column owner.
[Label](../../src/guiyom/widget/guiyom-widget-label.ads) has no public wrap setter;
its current Word-wrapped measurement returns equal minimum/preferred extents at
the supplied finite width. Unbounded natural width is not an independent
readability minimum or permission to import another toolkit's shrink formula.

Official design precedents, inspected on this date:
- [GTK Grid](https://docs.gtk.org/gtk4/class.Grid.html) supplies same-container
  columns. [SizeGroup](https://docs.gtk.org/gtk4/class.SizeGroup.html) shares
  requests rather than guaranteed allocation and has height-for-width limitations;
  cross-container size sharing is not required by this form.
- [Qt QFormLayout](https://doc.qt.io/qt-6/qformlayout.html) separates shared
  label/field composition from growth and row-wrapping policies. Its convenience
  label/buddy behavior is not an already selected Guiyom requirement.
- [WPF automatic layout](https://learn.microsoft.com/en-us/dotnet/desktop/wpf/advanced/use-automatic-layout-overview)
  illustrates Auto label plus remaining-space Star field columns.
  [SharedSizeGroup](https://learn.microsoft.com/en-us/dotnet/api/system.windows.controls.definitionbase.sharedsizegroup?view=windowsdesktop-9.0)
  is separate cross-Grid behavior, where participating Star sizing is treated as
  Auto. These are API/design references, not newly executed toolkit comparisons.

Recommended scope is one container's direct label/value pairs: derive a common
preferred label width from content, resolve both columns against actual parent
constraints, then remeasure at the final finite widths to determine row heights.
Keep control sizing, focus/input order and Theme internal padding with their
existing owners. Do not patch individual labels with fixed widths.

Two choices remain open before implementation: an explicit content-track opt-in
in the existing Grid versus a smaller form-specific Layout, and the narrow-width
policy (two columns with wrapping, overflowing pairs stacked, or whole-form
stacking). Compare topology/span complexity and actual composition effort before
choosing; do not reinterpret zero weight as Auto or invent a ratio, breakpoint,
ellipsis rule, RTL behavior or baseline-alignment capability. No public type or
method name is selected here.

Use existing [Layout ownership/failure rules](../architecture/layout-model.md)
and [Architecture Principles](../architecture/architecture-principles.md).
Keep metadata local under the exact structural LCBS authority, with bounded
passes over admitted children/tracks and checked extent arithmetic. Separate
metadata traversal from text shaping cost; arbitrary text has no fixed latency
guarantee. Preserve equal-setter no-ops, metric invalidation and paint-only changes.
An arrange failure is not a whole-subtree rollback: preserve the first cause and
withhold a fresh render snapshot until a complete layout pass. Add no cross-tree
registry, observer graph, scheduler, worker or second cache.

Regression specification for the selected future slice:
1. Unequal labels align value origins without per-label widths; changing, hiding,
   removing and restoring the widest label grows and shrinks the shared column.
2. Long translations, Hangul, explicit newlines and unbroken strings remeasure
   at final width; row heights reflect that measurement without stale hit bounds.
3. Font/named-size/text-scale changes and display scales 1/1.25/2 preserve the
   distinction between logical content growth and device scaling.
4. Zero/one/extreme width, excessive gap/padding and the chosen narrow-policy
   boundary remain finite and deterministic. Forced clipping remains parent
   authority, not a readability pass or a new silent content-suppression policy.
5. Attachment, reparent/detach, destruction and intermediate measurement/arrange
   failure retain exact metadata/lifetime ownership and first cause. Recovery is
   tested only where the existing failure contract permits retry; uncertain
   destructive release is never retried.
6. Repeated unchanged layout and setters do not create unbounded work/resources;
   existing Grid weight/span, independent Row and accepted DD-05/06 behavior remain
   regression baselines. Native reading comfort stays a separate acceptance gate.

This historical review selected no API. The maintainer's later explicit roadmap
request and the DD-08 Current Checkpoint above now own the design/implementation
decision; completed popup and item-presentation work remain separate.

### Popup width and placement comparison for DD-05

The selected Guiyom policy is explicit, not a universal native convention.
These primary-source observations motivated the bounded choice; they do not
establish matched runtime or physical usability acceptance for these popups.

- GTK3 3.24.49 distinguishes its default fixed-width mode from natural-width
  growth: the popup uses the anchor plus minimum content in the former, and
  anchor plus natural content in the latter. See the
  [popup-fixed-width property](https://docs.gtk.org/gtk3/property.ComboBox.popup-fixed-width.html)
  and [pinned implementation](https://raw.githubusercontent.com/GNOME/gtk/3.24.49/gtk/gtkcombobox.c).
- GTK4 4.18.6 DropDown supplies the control width as a popup minimum through
  size request. Popover positioning supports flip, slide and resize; the exact
  default DropDown horizontal alignment was not verified in this research.
  See [DropDown](https://raw.githubusercontent.com/GNOME/gtk/4.18.6/gtk/gtkdropdown.c),
  [size-request semantics](https://docs.gtk.org/gtk4/method.Widget.set_size_request.html)
  and [Popover](https://raw.githubusercontent.com/GNOME/gtk/4.18.6/gtk/gtkpopover.c).
- Qt 6.8.3 depends on style and native branch. Ordinary list-style placement
  starts from the control rectangle; menu-style popup can grow for content and
  align the selected item over the control. Native macOS has its own anchor
  minimum. See the [pinned Combo implementation](https://raw.githubusercontent.com/qt/qtbase/v6.8.3/src/widgets/widgets/qcombobox.cpp).
- WPF 9 Aero2 specifies control ActualWidth as MinWidth and Bottom placement;
  the general Popup placement contract supplies screen-edge fallback and
  handedness qualifications. See the [pinned template](https://github.com/dotnet/wpf/blob/v9.0.0/src/Microsoft.DotNet.Wpf/src/Themes/PresentationFramework.Aero2/Themes/Aero2.NormalColor.xaml#L7579-L7615)
  and [placement behavior](https://learn.microsoft.com/en-us/dotnet/desktop/wpf/controls/popup-placement-behavior).
- WinUI's inspected main-branch implementation, not a release-pinned baseline,
  distinguishes noneditable selected-item overlap from editable below/above
  placement and bounds width by available root/monitor geometry. See
  [ComboBox implementation](https://github.com/microsoft/microsoft-ui-xaml/blob/main/dxaml/xcp/dxaml/lib/ComboBox_Partial.cpp#L4396-L5003).

Guiyom's current popup is an overlay inside one Window. Its client bounds are
therefore the placement limit; another toolkit's native monitor bounds or
selected-item overlap is not imported. DD-05 deliberately chooses natural
content growth above an anchor floor and below-first side placement without
covering that anchor, while retaining Guiyom's accepted wrapped-text contract.

## DD-03 Measurements and Smallest Decision

Status: **bounded form measurements and popup correction complete;
remaining cross-control/native matrix remains open**.

Use existing deterministic test providers and public measurement/geometry APIs
where possible. Extend maintained tests only for a concrete unproven invariant;
do not create a benchmark framework to answer a geometry question.

The matrix includes canonical Light/Dark, default font plus representative
fallback fonts, empty/short/long labels, explicit multiline labels and realistic
translation expansion; display scales 1, 1.25, 1.5, 1.75 and 2; independent text
scale 1 and 2; narrow/zero/normal/large allocations; hidden children; repeated
Theme/font/visibility/content changes; collapsed and expanded topology.
Record unsupported text-direction or native capability separately rather than
claiming it is covered by string substitution.

Display-only scale must preserve logical size. Text changes must remeasure
content without a fixed-height workaround. Test same-row label alignment and
full-width versus indicator-only targets separately, including focus overflow
at zero and explicit gaps. Check keyboard traversal, pointer edges and
cancellation without reopening the accepted focus policy.

For the concrete popup candidate, first reproduce whether a label whose natural
height exceeds 32 is allocated a fixed 32 row, and whether actual painting loses
or overlaps content. Include runtime Theme/text-scale replacement while open,
selection/scroll position, popup bounds and cleanup. Keep a possible correction
within the existing Combo/List ownership until evidence demands otherwise.
Do not preselect variable-height virtualization or a new public API.

Decision record for each finding must state classification, source and measured
evidence, affected default composition, expected benefit, owning invariant,
smallest options, failure/resource bounds and validation. Candidate choices may
be an existing metric adjustment, a coherent existing measurement correction,
or a small semantic composition/documentation improvement. Add an abstraction
only if repeated measured friction cannot be resolved by those owners.

## Initial Measurement Checkpoint

The maintained `Tests.Default_UI_Density` form uses the reference Display and
the existing Skia text-layout provider on the current FreeBSD host. It binds the
existing root endpoint probe for deterministic Theme/display-scale control.
The input is a small unbounded-width form, not the entire DD-03 acceptance matrix:
heading, seven mixed rows (Check/Radio/Switch, two Label-control Rows,
collapsed Expander, description), and Apply/Cancel actions. It has no
per-control size/font overrides. Font 14/28/56 changes are audit inputs applied
once to the Theme, not application corrections.

| Theme font size | Raw form W x H | Semantic form W x H | Check/Radio; Switch; field; Combo; Expander; description heights |
| --- | --- | --- | --- |
| 14 | 196 x 243 | 228 x 347 | 27; 31; 31; 32; 24; 19 |
| 28 | 306 x 412 | 330 x 516 | 46; 50; 50; 50; 42; 38 |
| 56 | 550 x 754 | 574 x 858 | 84; 88; 88; 88; 80; 76 |

Each result repeats identically at display scale 1 and 1.5. Six explicit semantic
setters select page padding 12, page group gap 16, inner row gap 8, two field-row
gaps 8 and action gap 8. These are measured example choices, not newly selected
toolkit defaults or a proven minimum number of setup calls. Raw mode makes none
of those assignments. The semantic page is 104 units taller: 48 from six inner
gaps, 32 from two group gaps and 24 from page padding. No per-control dimension
correction was required to construct either example; visual adequacy and
necessary corrections after native review remain unmeasured.

This establishes content growth, explicit gap arithmetic and display-only
logical stability for this fixture. It does not establish native familiarity,
baseline alignment, paint overflow, expanded groups, long translations, narrow
constraints, independent text scaling of the complete form, Light/Dark visual
acceptance or runtime equivalence to other toolkits. The separate matched common-core runtime results above cover GTK/Qt only;
WPF/WinUI remain source comparisons.

### Reproduced Combo popup content-floor defect

The existing Combo tester constructs and binds the actual private popup item.
Its own retained Label is measured without parent height restriction, then the
item is arranged at its reported intrinsic row height:

| Input | Measured Label height | Item intrinsic / allocated Label height |
| --- | --- | --- |
| Font 56, text scale 1, one line | 76 | 32 /32 |
| Font 14, text scale 2, one line | 38 | 32 /32 |
| Font 14, text scale 1, explicit two lines | 38 | 32 /32 |
| Font 14, text scale 1, one line | 19 | 32 /32 |

At the audit baseline, the first three lost the measured content floor even
without parent-forced compression, and popup List_View construction also fixed
rows at 32. This initial probe did not exercise popup painting or interaction;
the Current Checkpoint records the later allocation/hit/scroll integration.

Evidence: `build/tmp/default-ui-density/focused-red.log`. That audit focused
run contained the passing form scenario and the explicit failing content-floor
probe: 145 assertions, 144 passed, 1 failed, zero errors/diagnostics.
`Tests.Default_UI_Density.run` initially kept only the valid form regression
in the canonical suite. The content-floor reproducer was explicit until the
repair; it is now registered in the canonical run as a passing regression.
The audit focused build used a temporary generated-registry selection and
restored the canonical registry afterward. That audit debug run passed 120 suites,
1,192 cases and 89,752 assertions under owned Xvfb, with all 798 then-existing
manifest files unchanged. Historical receipts are
`build/tmp/default-ui-density/{audit-checkpoint,canonical-debug}-receipt.json`.
The retained `python3 build/tmp/default-ui-density/focused.py` now runs against
the repaired current source; its old red result is preserved in the historical
log rather than expected to recur. The wrapper propagates status and restores
the generated registry in its finally block.

An initial fixture-only attempt passed a Column to the root-probe scale setter
and failed its type contract. That was corrected before these measurements;
the interrupted aggregate attempt is not an acceptance run. The first attempted
runner help invocation did not support that option and entered the old suite
without X authorization; its timeout/backend errors are not product findings.
The retained `fixture-error-debug.log` is superseded by the focused evidence.

### Contract-preserving correction plan

Existing Combo entries accept arbitrary String and use Label's default Word
wrapping; no single-line Combo exception was found in the inspected contracts
or tests. Preserve that existing content capability for the correction. A
single-line/ellipsis policy would be a separate API/behavior decision rather
than a sizing fix.

The smallest candidate is one uniform content-derived height owned by the
existing popup composition, with 32 retained as a minimum. Each private item retains its natural content measurement. The coherent resolved
maximum feeds uniform List_View allocation, total popup height, selected-row
visibility and hit/scroll calculations together. Merely
changing Combo_Item or measuring the current selection is insufficient.
The audit baseline admitted List_View item height only at initialize/create.
The reviewed prerequisite adds an owner-coherent live transition without
reinitializing an already-owned list.

Preparation must account for every accepted item's content at the actual available
label width. Reuse existing text factories and exact cleanup owners. The
dependency signature includes content revision, effective label width, Theme
Typography and relevant padding, text scale, factory and boundary identity.
Display-only scale must not create a second logical size. Unchanged frames
reuse resolved state; item, font, width and Theme changes while open must
invalidate it without publishing mixed height/count/scroll state.

Preparation cost was measured against item count and total text bytes before
selecting the existing Session continuation mechanism. The Current Checkpoint
records the observed durations and the unmeasured vendor-memory bound. Staging
must cancel or discard stale content/width/Theme results, preserve exact owner
lifetimes and first failures, and avoid repeated scans on unchanged frames.
Popup-local state avoids a permanent second Combo cache; no general cache or
scheduler is introduced.

Required red-to-green checks include the four cases above, width-dependent
wrapping, a taller unselected item, item mutation and Theme/text-scale changes
while open, actual popup/list allocation, selected-row visibility, pointer
edges, bounded cap/scroll behavior and cleanup. Keep general List_View variable-
height virtualization outside this slice. A green measurement fixture alone is not acceptance of the production
implementation; the Current Checkpoint records its separate authorization and gates.

### Design comparison and next owner review

Source inspection adds a prerequisite beyond row sizing:
`Window_Impl.prepare_popup_locked` measures/arranges the candidate at publication
(body848-935), using the Window client width as its finite maximum.
`resolve_pending_layout` calls ordinary Window measure/arrange (3624-3652),
whose loops cover ordinary children only (5920-5953,6110-6125).
Separately owned overlays therefore need an explicit live layout refresh path.
Putting a new height calculation only in Combo_Popup.on_measure does not make
open popups respond to a later Theme, text-scale, item or Window-width change.

| Strategy | Cost and ownership | Decision |
| --- | --- | --- |
| Scan on every measure | O(total shaped content) for every Window layout; one scratch layout can bound retained resources | Reject repeated unchanged scans |
| Scan once at popup creation | O(total shaped content) per open, no permanent cache | Insufficient for already-open invalidation |
| Permanent Combo cache | Retains dependencies/resources while closed and adds factory/boundary migration obligations | No closed-popup requirement justifies this lifetime |
| Popup-local resolved maximum | O(total content) per changed content/font/width epoch, O(1) unchanged lookup | Selected popup-local ownership; scan uses existing Session continuations |

The candidate retains one resolved height and dependency signature, not one
retained layout per item. A single reusable preparation layout owns temporary
shaping. Guiyom-owned item-buffer retention follows the largest admitted item,
with one retained Layout instance rather than one per item; this is not a measured
vendor-memory bound. Count/byte arithmetic and row-height times item-count are checked before
publication. List_View already rejects an unrepresentable total content height
(`checked_content_height`, body104-121); a new popup calculation must not
silently saturate that failure into apparently valid scroll geometry.

Use one content revision at the existing Combo owner if needed for coherent
invalidation. Count alone is not sufficient during clear/repopulate races:
clear_items mutates under LCBS and closes the popup afterward. The current implementation rescans a changed content epoch rather than adding
an incremental suffix cache. No per-item generation map,
permanent closed-popup cache or global state is required.

The implemented uniform-height transition remains with List_View. Its requested
versus arranged state, pointer retirement, failure fence and selection-visibility
contract are owned by [Layout](../architecture/layout-model.md#86-scrollable-viewport-minimum-contract).
The popup uses that operation without reinitializing the list or rebuilding its
Widget pool.

Keep popup remeasurement/repositioning in the existing Window presentation
owner and preserve its publication revision, lifetime holds, anchor intent and
focus-return rules. Do not make generic overlays adopt Combo's below-owner
anchor convention. Preparation failure preserves the first failure and does not publish partially
prepared row geometry. The owned loading/failure shell remains dismissible;
no new render batch may combine old row geometry with freshly reshaped text.
Prepared result publication follows complete measurement and checked geometry,
and row presentation becomes ready only after successful list arrangement.

The cost probe selected existing Session continuations for the new maximum scan.
The implementation has one in-flight preparation per popup and coalesces newer
dependency epochs. It retains one item buffer and one scratch Layout, not a full
copy of the dataset or a per-item layout cache. Text copying uses bounded chunks
under LCBS; whole-item shaping remains outside that boundary and non-preemptible.
This does not bound vendor memory or call duration for an arbitrarily large item.
Queue admission failure is explicit and terminal for that demand. No new global
scheduler, resource cap or silent content policy is introduced. Combined tests
must establish these intended transitions before acceptance.

## DD-04 Regression-First Implementation and Acceptance

Status: **bounded content-fit repair passes automated acceptance; native mixed-form evaluation remains open**.

Implement only the justified bounded slice after DD-03 review. Preserve
regressions and update the owning normative contract where behavior changes.
No per-application dimensions, screenshot-specific corrections, fixed-height
content suppression or compatibility scaffolding.

Before completion, run the focused reproducer and maintained relevant layout,
Theme, control, popup, lifecycle and scale tests; then canonical debug/release
`rake test` and applicable SDK/Theme/C/Ada/demo gates according to the existing
build and testing owners. Record exact source manifests, command/status and
unrun gates; do not reuse prior counts as a new pass. Long-run repeated changes
must return owned resources to baseline and retain bounded update costs.
Independent review covers both geometry and LCBS/EBRA/failure ownership.

Native review evaluates the two reference forms for readable grouping,
recognizable targets, consistent alignment and absence of corrective per-widget
tuning, at integer/fractional scales and independent text scaling. Record the
actual build, platform, input/display conditions and reviewer observations.
Automated geometry does not establish physical comfort, accessibility
conformance or every platform's visual acceptance.

After acceptance, move durable contracts into existing owners, keep unresolved
native gates explicit, and remove redundant roadmap material when no independent
resume value remains.
