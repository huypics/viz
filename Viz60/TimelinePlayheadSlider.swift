import SwiftUI
import UIKit

/// Uses one mapping for a finger at any location, including the current thumb.
/// Values are normalized for UIKit accessibility; the model owns timeline time.
private final class PlayheadControl: UISlider {
    var touchChanged: ((Float) -> Void)?
    var didRelease: (() -> Void)?
    private(set) var ownsTouch = false
    private var touchGeneration: UInt64 = 0
    private func apply(_ touch: UITouch) {
        let width = bounds.width
        guard width > 0 else { return }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-Viz60SeekTrace") {
            NSLog("VIZ60_TRACK x=%.3f width=%.3f windowX=%.3f", touch.location(in: self).x, width, touch.location(in: window).x)
        }
#endif
        value = Float(min(1, max(0, touch.location(in: self).x / width)))
        touchChanged?(value)
    }
    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        touchGeneration &+= 1
        ownsTouch = true
        apply(touch)
        return true
    }
    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        apply(touch)
        return true
    }
    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        if let touch { apply(touch) }
        releaseTouchAfterControlEvents()
    }
    override func cancelTracking(with event: UIEvent?) {
        releaseTouchAfterControlEvents()
    }
    private func releaseTouchAfterControlEvents() {
        let generation = touchGeneration
        DispatchQueue.main.async { [weak self] in
            guard let self, self.touchGeneration == generation else { return }
            self.ownsTouch = false
            self.didRelease?()
        }
    }
}

struct TimelinePlayheadSlider: UIViewRepresentable {
    let position: Double
    let duration: Double
    let onSeek: (Double) -> Void
    let onTrackingChanged: (Bool) -> Void
    var identifier = "timeline.playhead"
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UISlider {
        let slider = PlayheadControl()
        slider.minimumValue = 0; slider.maximumValue = 1
        slider.minimumTrackTintColor = UIColor(VizWorkspaceStyle.accent)
        slider.accessibilityIdentifier = identifier
        slider.touchChanged = { [weak coordinator = context.coordinator] value in coordinator?.touchChanged(value) }
        slider.didRelease = { [weak slider, weak coordinator = context.coordinator] in
            guard let slider, let coordinator else { return }
            let duration = coordinator.parent.duration
            slider.value = Float(duration > 0 ? min(1, max(0, coordinator.parent.position / duration)) : 0)
        }
        slider.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        slider.addTarget(context.coordinator, action: #selector(Coordinator.began(_:)), for: .touchDown)
        slider.addTarget(context.coordinator, action: #selector(Coordinator.ended(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        return slider
    }
    func updateUIView(_ slider: UISlider, context: Context) {
        context.coordinator.parent = self
        guard !slider.isTracking, (slider as? PlayheadControl)?.ownsTouch != true else { return }
        slider.value = Float(duration > 0 ? min(1, max(0, position / duration)) : 0)
    }
    final class Coordinator: NSObject {
        var parent: TimelinePlayheadSlider
        init(_ parent: TimelinePlayheadSlider) { self.parent = parent }
        @objc func began(_ slider: UISlider) { parent.onTrackingChanged(true) }
        func touchChanged(_ value: Float) { parent.onSeek(Double(value) * max(0, parent.duration)) }
        @objc func changed(_ slider: UISlider) {
            // UIKit may emit value changes unrelated to touch motion while
            // tracking (including accessibility adjustment animations).
            guard (slider as? PlayheadControl)?.ownsTouch != true else { return }
            touchChanged(slider.value)
        }
        @objc func ended(_ slider: UISlider) { parent.onTrackingChanged(false) }
    }
}
