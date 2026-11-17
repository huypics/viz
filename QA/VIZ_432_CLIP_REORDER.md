# Viz 4.3.2 clip reorder

`MainClipCell` retains the existing SwiftUI draggable/dropDestination behavior; its selected trim handles have higher-priority drag recognizers. This iteration does not replace the reorder implementation without a validated diagnosis. Clip cells now expose stable accessibility identifiers for targeted UI testing. Reordering at viewport edges, cancellation, insertion indication, independent-layer timing and decoded export order require real interaction evidence before acceptance.

A real XCUITest long-pressed an adjacent image clip and dropped it across a video clip. The clip accessibility IDs exchanged order, and the order remained after reopening. The test then exported the reordered synthetic video/image project and decoded frames: at 0.5 s left/right RGB values were [255,1,0]/[255,1,0] (video); at 5.5 s they were [255,1,0]/[1,0,255] (image). This validates that one ordering case. Edge reordering, cancellation, clip settings preservation, independent-layer timing and other media combinations remain unverified.

The same reordered mixed-media export check passed again within the final full suite. Source clip identifiers were preserved across the tested reorder and reopen; the test does not independently prove that all per-clip settings or creative-layer timing are preserved in every reorder case.
