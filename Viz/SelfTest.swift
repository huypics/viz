#if DEBUG
@preconcurrency import AVFoundation
import CoreImage
import UIKit
import DotLottie
import CryptoKit

@MainActor enum SelfTest {
    static func run() async {
        if ProcessInfo.processInfo.arguments.contains("-VizCropExportTest") {
            await cropExportTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCropMatrixTest") {
            await cropMatrixTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCropVideoTest") {
            await cropVideoTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCropMixedTest") {
            await cropMixedTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizAudioTimingTest") {
            await audioTimingTest(overlap: false); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizAudioOverlapTest") {
            await audioTimingTest(overlap: true); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizSeekReplacementTest") {
            await seekReplacementTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizSeekIsolationTest") {
            await seekIsolationTest(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCropRenderBenchmark") {
            await cropRenderBenchmark(); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCropStageBenchmark") {
            await cropStageBenchmark(); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizTextTimingExportTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await textTimingExportTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizCreateUIFixture") {
            _ = await createUIFixture(); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizRebuildPlaybackTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await rebuildPlaybackTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizSeekBenchmark"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await seekBenchmark(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizCreativeDraftTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await creativeDraftTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizAllFilterExportTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await allFilterExportTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizSpeedMatrixTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await speedMatrixTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizDraftTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            draftTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizMoveLayerTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await layeredMultiClipTest(id: ProcessInfo.processInfo.arguments[index + 1], moveLayer: true); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizLayerMappingTest") {
            let report = ProjectStore.root.appendingPathComponent("layer-mapping-test.txt")
            let move = VizTimelineLayout.movedStart(origin: 1, translation: 240, width: 600, range: 0...10, length: 2)
            let left = VizTimelineLayout.movedStart(origin: 1, translation: -600, width: 600, range: 0...10, length: 2)
            let right = VizTimelineLayout.movedStart(origin: 1, translation: 600, width: 600, range: 0...10, length: 2)
            let snapped = VizTimelineLayout.snappedStart(4.96, length: 2, boundaries: [5], tolerance: 0.1, range: 0...10)
            let endSnapped = VizTimelineLayout.snappedStart(2.96, length: 2, boundaries: [5], tolerance: 0.1, range: 0...10)
            let result = abs(move - 5) < 0.0001 && left == 0 && right == 8 && snapped == 5 && endSnapped == 3 ? "PASS move=1->5 left=0 right=8 duration=2 snapStart=5 snapEnd=5" : "FAIL move=\(move) left=\(left) right=\(right) snap=\(snapped)/\(endSnapped)"
            try? result.write(to: report, atomically: true, encoding: .utf8)
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizClipGradeTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await clipGradeTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizLayeredMultiClipTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await layeredMultiClipTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizSplitTest") { await splitTest(); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizImageFirstTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await imageFirstTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizMultiClipTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await multiClipTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizOwnedGIFPreview"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await ownedGIFTest(id: ProcessInfo.processInfo.arguments[index + 1], keepProject: true); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizAngleTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await angleTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizOwnedGIFTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await ownedGIFTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if ProcessInfo.processInfo.arguments.contains("-VizFontTest") { fontTest(); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizPersistenceTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { persistenceTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizAdditionalLUTExportTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await additionalLUTExportTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizAudioMixTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await audioMixTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizHighExportTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) { await highExportTest(id: ProcessInfo.processInfo.arguments[index + 1]); return }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizResolutionTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await resolutionTest(id: ProcessInfo.processInfo.arguments[index + 1]); return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizMotionTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await motionTest(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-VizAssetTest") {
            await assetTest()
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizTextTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await textTest(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizOverlayTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await overlayTest(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizExportMatrix"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await exportMatrix(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizFilterBenchmark"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await filterBenchmark(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizCancelTest"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await cancelTest(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizValidateProject"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            await validateProject(id: ProcessInfo.processInfo.arguments[index + 1])
            return
        }
        guard let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizSelfTest"),
              ProcessInfo.processInfo.arguments.indices.contains(index + 1) else { return }
        let url = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[index + 1])
        do {
            let source = AVURLAsset(url: url)
            let sourceDuration = try await source.load(.duration).seconds
            let project = try await ProjectStore.importVideo(url, duration: sourceDuration)
            var edited = project
            edited.title = "Viz Test"
            edited.trimEnd = min(1.5, sourceDuration)
            edited.filter = "Saigon Chrome"
            edited.intensity = 0.7
            edited.adjustments.brightness = 1
            try ProjectStore.save(edited)
            let generator = AVAssetImageGenerator(asset: source)
            generator.appliesPreferredTrackTransform = true
            let cg = try await VideoFrameGenerator.image(generator, at: .zero)
            let input = CIImage(cgImage: cg)
            let original = FilterEngine.apply(input, project: edited, before: true)
            let filtered = FilterEngine.apply(input, project: edited)
            guard let a = CIContext().createCGImage(original, from: original.extent),
                  let b = CIContext().createCGImage(filtered, from: filtered.extent),
                  let ad = UIImage(cgImage: a).pngData(), let bd = UIImage(cgImage: b).pngData(), ad != bd else {
                print("VIZ SELFTEST FAIL: filter output unchanged"); return
            }
            let model = EditorModel(project: edited)
            await model.export(size: 720)
            guard let output = model.exportURL else { print("VIZ SELFTEST FAIL: \(model.errorMessage ?? "export")"); return }
            let result = AVURLAsset(url: output)
            let duration = try await result.load(.duration).seconds
            let tracks = try await result.loadTracks(withMediaType: .video)
            guard let track = tracks.first else { print("VIZ SELFTEST FAIL: missing video track"); return }
            let size = try await track.load(.naturalSize)
            let audio = try await result.loadTracks(withMediaType: .audio)
            let sourceAudio = try await source.loadTracks(withMediaType: .audio)
            print("VIZ SELFTEST PASS: imported=\(FileManager.default.fileExists(atPath: ProjectStore.mediaURL(for: edited).path)) filterChanged=true export=\(output.path) duration=\(duration) dimensions=\(size.width)x\(size.height) audio=\(audio.count)/\(sourceAudio.count)")
        } catch { print("VIZ SELFTEST FAIL: \(error)") }
    }

    private static func seekBenchmark(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("seek-benchmark.txt")
        guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL missing project".write(to: report, atomically: true, encoding: .utf8); return
        }
        let model = EditorModel(project: source)
        for _ in 0..<100 {
            if model.previewReady { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard model.previewReady else { try? "FAIL player not ready".write(to: report, atomically: true, encoding: .utf8); return }
        let target = min(1.5, source.playbackDuration * 0.8)
        let start = CFAbsoluteTimeGetCurrent()
        for i in 0..<120 { model.seek(to: target * Double(i) / 119) }
        let queued = CFAbsoluteTimeGetCurrent() - start
        for _ in 0..<400 {
            if abs(model.player.currentTime().seconds - target) < 0.025 { break }
            try? await Task.sleep(for: .milliseconds(10))
        }
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        let actual = model.player.currentTime().seconds
        let ok = abs(actual - target) < 0.025
        try? "\(ok ? "PASS" : "FAIL") requests=120 target=\(target) actual=\(actual) submission=\(queued)s convergence=\(elapsed)s".write(to: report, atomically: true, encoding: .utf8)
    }

    private static func cropExportTest() async {
        let report = ProjectStore.root.appendingPathComponent("crop-export-test.txt")
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("viz-crop-\(UUID()).png")
        defer { try? FileManager.default.removeItem(at: input) }
        do {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 180))
                UIColor.blue.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
            }
            guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: input)
            let project = try await ProjectStore.importImage(input)
            defer { try? ProjectStore.delete(project) }
            let model = EditorModel(project: project)
            var crop = ClipCrop(); crop.aspect = .square; crop.offsetX = 1
            model.change { $0.mainTrack?[0].crop = crop }
            guard ProjectStore.load().first(where: { $0.id == project.id })?.mainTrack?.first?.crop == crop else { throw CocoaError(.fileReadCorruptFile) }
            model.undo(); guard model.project.mainTrack?.first?.crop == nil else { throw CocoaError(.fileReadCorruptFile) }
            model.redo(); guard model.project.mainTrack?.first?.crop == crop else { throw CocoaError(.fileReadCorruptFile) }
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "VizCropExport", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: output))
            let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.5, preferredTimescale: 600))
            func pixel(_ x: Int, _ y: Int) throws -> [UInt8] {
                guard let image = frame.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)),
                      let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
                return [bytes[0], bytes[1], bytes[2]]
            }
            let center = try pixel(frame.width / 2, frame.height / 2)
            let edge = try pixel(frame.width / 16, frame.height / 2)
            let pass = Int(center[2]) > Int(center[0]) + 80 && edge.allSatisfy { $0 < 35 }
            try "\(pass ? "PASS" : "FAIL") crop=square-right dimensions=\(frame.width)x\(frame.height) center=\(center) edge=\(edge) persistence=true undoRedo=true".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func cropRenderBenchmark() async {
        let report = ProjectStore.root.appendingPathComponent("crop-render-benchmark.txt")
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180), format: {
            let format = UIGraphicsImageRendererFormat(); format.scale = 1; return format
        }()).image { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 180))
            UIColor.blue.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
        }
        guard let pixels = image.cgImage else { try? "FAIL fixture".write(to: report, atomically: true, encoding: .utf8); return }
        var crop = ClipCrop(); crop.aspect = .square
        var durations: [Double] = []
        for index in 0..<30 {
            let start = CFAbsoluteTimeGetCurrent()
            guard await CropRenderActor.shared.render(source: pixels, crop: crop, angle: Double(index * 6 - 90)) != nil else { try? "FAIL render".write(to: report, atomically: true, encoding: .utf8); return }
            durations.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
        }
        let sorted = durations.sorted()
        try? "PASS samples=30 source=320x180 serialCIAndCGImage_ms p50=\(sorted[14]) p95=\(sorted[28]) max=\(sorted[29])".write(to: report, atomically: true, encoding: .utf8)
    }

    private static func cropStageBenchmark() async {
        let report = ProjectStore.root.appendingPathComponent("crop-stage-benchmark.txt")
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180), format: format).image { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 180))
            UIColor.blue.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
        }
        guard let data = image.pngData() else { return }
        var crop = ClipCrop(); crop.aspect = .square
        var runs: [[Double]] = []
        for index in 0..<30 {
            guard let timing = await CropRenderActor.shared.profile(source: data, crop: crop, angle: Double(index * 6 - 90)) else { return }
            runs.append(timing)
        }
        let warm = (0..<4).map { stage -> String in
            let samples = runs.dropFirst().map { $0[stage] }.sorted()
            return String(format: "%.3f/%.3f", samples[14], samples[27])
        }
        try? "PASS stages=CIImageSetup,cropGraph,rasterize,PNGEncode cold_ms=\(runs[0]) warm_p50_p95_ms=\(warm) nWarm=29; decode may be deferred to rasterize".write(to: report, atomically: true, encoding: .utf8)
    }

    private static func cropMatrixTest() async {
        let report = ProjectStore.root.appendingPathComponent("crop-matrix-test.txt")
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("viz-crop-matrix-\(UUID()).png")
        defer { try? FileManager.default.removeItem(at: input) }
        do {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 90))
                UIColor.green.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 90))
                UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 90, width: 160, height: 90))
                UIColor.yellow.setFill(); context.fill(CGRect(x: 160, y: 90, width: 160, height: 90))
                UIColor.white.setFill(); context.fill(CGRect(x: 150, y: 80, width: 20, height: 20))
            }
            guard let data = image.pngData(), let source = CIImage(data: data) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: input)
            let project = try await ProjectStore.importImage(input)
            defer { try? ProjectStore.delete(project) }
            let model = EditorModel(project: project)
            let context = CIContext(options: [.cacheIntermediates: false])
            func sample(_ image: CGImage) throws -> [UInt8] {
                var pixels = [UInt8](repeating: 0, count: 64 * 36 * 4)
                guard let c = CGContext(data: &pixels, width: 64, height: 36, bitsPerComponent: 8, bytesPerRow: 64 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                c.interpolationQuality = .none; c.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 36))
                return pixels
            }
            let cases: [(ClipCrop.Aspect, Double)] = ClipCrop.Aspect.allCases.map { ($0, 0) } + [.square, .square, .square, .square].enumerated().map { ($0.element, [45.0, -45, 90, 180][$0.offset]) }
            var results: [String] = []
            for (aspect, angle) in cases {
                var crop = ClipCrop(); crop.aspect = aspect; crop.customRatio = 1.2; crop.zoom = 1.3; crop.offsetX = 0.5
                model.change { $0.mainTrack?[0].crop = crop; $0.mainTrack?[0].rotationDegrees = angle }
                await model.export(size: 720, fps: 30)
                guard let url = model.exportURL else { throw NSError(domain: "CropMatrix", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                let actual = try sample(await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.5, preferredTimescale: 600)))
                let clipped = ClipCropRenderer.apply(source, crop: crop, degrees: angle)
                let bounds = source.extent
                let factor = min(bounds.width / clipped.extent.width, bounds.height / clipped.extent.height)
                let fitted = clipped.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
                    .transformed(by: CGAffineTransform(translationX: (bounds.width - clipped.extent.width * factor) / 2,
                                                       y: (bounds.height - clipped.extent.height * factor) / 2))
                    .composited(over: CIImage(color: .black).cropped(to: bounds))
                guard let reference = context.createCGImage(fitted, from: bounds) else { throw CocoaError(.fileReadCorruptFile) }
                let expected = try sample(reference)
                let difference = zip(actual, expected).reduce(0.0) { $0 + Double(abs(Int($1.0) - Int($1.1))) } / Double(actual.count)
                results.append("\(aspect.rawValue)@\(angle)=\(String(format: "%.3f", difference))")
                guard difference < 12 else { throw NSError(domain: "CropMatrix", code: 2, userInfo: [NSLocalizedDescriptionKey: "\(results.joined(separator: ", "))"]) }
            }
            try "PASS image ratios+angles meanChannelError<12/255 \(results.joined(separator: ", "))".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func cropVideoTest() async {
        let report = ProjectStore.root.appendingPathComponent("crop-video-test.txt")
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("viz-crop-video-\(UUID()).mov")
        defer { try? FileManager.default.removeItem(at: input) }
        do {
            try await makeTwoColorVideo(at: input)
            var project = try await ProjectStore.importVideo(input, duration: 2)
            defer { try? ProjectStore.delete(project) }
            project.mainTrack = [MainTrackItem(kind: .video, filename: project.mediaFilename, sourceOut: 2, sourceDuration: 2)]
            try ProjectStore.save(project)
            let model = EditorModel(project: project)
            var crop = ClipCrop(); crop.aspect = .square
            model.change { $0.mainTrack?[0].crop = crop; $0.mainTrack?[0].rotationDegrees = 45 }
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "CropVideo", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: output))
            var centers: [[UInt8]] = []
            var size = CGSize.zero
            for time in [0.5, 1.5] {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                size = CGSize(width: frame.width, height: frame.height)
                guard let center = frame.cropping(to: CGRect(x: frame.width / 2, y: frame.height / 2, width: 1, height: 1)),
                      let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                context.draw(center, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                let bytes = context.data!.assumingMemoryBound(to: UInt8.self); centers.append([bytes[0], bytes[1], bytes[2]])
            }
            var legacy = project; legacy.mainTrack = nil; legacy.crop = crop; legacy.rotationDegrees = 45
            try ProjectStore.save(legacy)
            let oldModel = EditorModel(project: legacy)
            await oldModel.export(size: 720, fps: 30)
            guard let legacyOutput = oldModel.exportURL else { throw NSError(domain: "CropVideo", code: 2, userInfo: [NSLocalizedDescriptionKey: oldModel.errorMessage ?? "legacy export failed"]) }
            let legacyFrame = try await VideoFrameGenerator.image(AVAssetImageGenerator(asset: AVURLAsset(url: legacyOutput)), at: CMTime(seconds: 0.5, preferredTimescale: 600))
            guard let center = legacyFrame.cropping(to: CGRect(x: legacyFrame.width / 2, y: legacyFrame.height / 2, width: 1, height: 1)),
                  let legacyContext = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
            legacyContext.draw(center, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let legacyBytes = legacyContext.data!.assumingMemoryBound(to: UInt8.self)
            let legacyColor = [legacyBytes[0], legacyBytes[1], legacyBytes[2]]
            let pass = centers.count == 2 && Int(centers[0][0]) > Int(centers[0][2]) + 80 && Int(centers[1][2]) > Int(centers[1][0]) + 80 && Int(legacyColor[0]) > Int(legacyColor[2]) + 80
            try "\(pass ? "PASS" : "FAIL") video square +45 dimensions=\(size) centers=\(centers) legacyCenter=\(legacyColor)".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func cropMixedTest() async {
        let report = ProjectStore.root.appendingPathComponent("crop-mixed-test.txt")
        let video = FileManager.default.temporaryDirectory.appendingPathComponent("viz-mixed-\(UUID()).mov")
        let imageURL = FileManager.default.temporaryDirectory.appendingPathComponent("viz-mixed-\(UUID()).png")
        defer { try? FileManager.default.removeItem(at: video); try? FileManager.default.removeItem(at: imageURL) }
        do {
            try await makeTwoColorVideo(at: video)
            let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 180))
                UIColor.blue.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
            }
            guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: imageURL)
            let project = try await ProjectStore.importVideo(video, duration: 2)
            defer { try? ProjectStore.delete(project) }
            let model = EditorModel(project: project)
            await model.appendMedia([imageURL])
            guard model.project.mainTrack?.count == 2 else { throw NSError(domain: "CropMixed", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "append failed"]) }
            var crop = ClipCrop(); crop.aspect = .square; crop.offsetX = 1
            model.change { $0.mainTrack?[1].crop = crop }
            guard model.project.mainTrack?[0].crop == nil else { throw CocoaError(.fileReadCorruptFile) }
            model.undo(); guard model.project.mainTrack?[1].crop == nil else { throw CocoaError(.fileReadCorruptFile) }
            model.redo(); guard model.project.mainTrack?[1].crop == crop, model.project.mainTrack?[0].crop == nil else { throw CocoaError(.fileReadCorruptFile) }
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "CropMixed", code: 2, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: output))
            generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
            var samples: [[UInt8]] = []
            for time in [0.5, 2.5] {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                guard let center = frame.cropping(to: CGRect(x: frame.width / 2, y: frame.height / 2, width: 1, height: 1)),
                      let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                context.draw(center, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                let bytes = context.data!.assumingMemoryBound(to: UInt8.self); samples.append([bytes[0], bytes[1], bytes[2]])
            }
            var dimensions: [String] = []
            var geometryPass = true
            for time in [2.0, 2.5] {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                var pixels = [UInt8](repeating: 0, count: 72 * 128 * 4)
                guard let bitmap = CGContext(data: &pixels, width: 72, height: 128, bitsPerComponent: 8, bytesPerRow: 72 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                bitmap.interpolationQuality = .none; bitmap.draw(frame, in: CGRect(x: 0, y: 0, width: 72, height: 128))
                var minX = 72, minY = 128, maxX = -1, maxY = -1
                for y in 0..<128 { for x in 0..<72 { let i = (y * 72 + x) * 4
                    if max(pixels[i], pixels[i + 1], pixels[i + 2]) > 50 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
                } }
                let width = maxX - minX + 1, height = maxY - minY + 1
                dimensions.append("\(time)s=\(width)x\(height)@\(minX),\(minY)")
                geometryPass = geometryPass && abs(width - height) <= 2 && width >= 70
            }
            let pass = samples.count == 2 && Int(samples[0][0]) > Int(samples[0][2]) + 80 && Int(samples[1][2]) > Int(samples[1][0]) + 80 && geometryPass
            try "\(pass ? "PASS" : "FAIL") mixed video/image square bounds=\(dimensions) centers=\(samples)".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func createUIFixture(start: Double = 1, imageFirst: Bool = false, patterned: Bool = false, stress: String? = nil) async -> VideoProject? {
        let report = ProjectStore.root.appendingPathComponent("ui-fixture-test.txt")
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("viz-ui-\(UUID()).mov")
        defer { try? FileManager.default.removeItem(at: input) }
        do {
            try await makeTwoColorVideo(at: input, patterned: patterned)
            var project = try await ProjectStore.importVideo(input, duration: 2)
            project.title = "Synthetic interaction fixture"
            project.mainTrack = (0..<3).map { _ in MainTrackItem(kind: .video, filename: project.mediaFilename, sourceOut: 2, sourceDuration: 2, speed: 0.4) }
            if imageFirst || stress != nil {
                let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                    UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 160, height: 180))
                    UIColor.blue.setFill(); context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
                }
                guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: ProjectStore.audioURL(for: project, filename: "fixture-image.png"))
                if imageFirst { project.mainTrack?[0] = MainTrackItem(kind: .image, filename: "fixture-image.png", sourceOut: 5) }
            }
            let initial = min(13, max(0, start))
            var text = TextLayer(start: initial, end: initial + 2); text.text = "Fixture text"
            project.textLayers = [text]
            try ProjectStore.save(project)
            let model = EditorModel(project: project)
            let gif = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(gif, "com.compuserve.gif" as CFString, 2, nil) else { throw CocoaError(.fileWriteUnknown) }
            for color in [UIColor.red, UIColor.blue] {
                guard let context = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileWriteUnknown) }
                context.setFillColor(color.cgColor); context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
                guard let frame = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
                CGImageDestinationAddImage(destination, frame, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.2]] as CFDictionary)
            }
            guard CGImageDestinationFinalize(destination), let music = Bundle.main.url(forResource: "music_ambient", withExtension: "wav"), let effect = Bundle.main.url(forResource: "sfx_pop", withExtension: "wav") else { throw CocoaError(.fileWriteUnknown) }
            await model.addOwnedGIF(data: gif as Data, name: "Synthetic GIF")
            let overlay = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { context in
                UIColor.green.setFill(); context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
            }
            guard let overlayData = overlay.pngData() else { throw CocoaError(.fileWriteUnknown) }
            await model.addImageOverlay(data: overlayData)
            await model.addAudio(url: music, name: "Ambient", kind: .music)
            await model.addAudio(url: effect, name: "Pop", kind: .sound)
            guard model.errorMessage == nil, model.project.stickerLayers.count == 1,
                  model.project.imageOverlays.count == 1, model.project.audioLayers.count == 2 else { throw CocoaError(.fileWriteUnknown) }
            var result = model.project
            if ProcessInfo.processInfo.arguments.contains("-VizDesignFixture") {
                result.textLayers[0].text = "WEEKEND STORIES"
                for index in result.stickerLayers.indices { result.stickerLayers[index].start = 6; result.stickerLayers[index].end = 9 }
                for index in result.imageOverlays.indices { result.imageOverlays[index].start = 9; result.imageOverlays[index].end = 12 }
                try ProjectStore.save(result)
            }
            if let stress, ["A", "B", "C"].contains(stress) {
                let count = stress == "A" ? 3 : stress == "B" ? 12 : 30
                let clipDuration = stress == "C" ? 6.0 : 5.0
                let videoFilename = result.mediaFilename
                result.mainTrack = (0..<count).map { index in
                    if index % 4 == 1 {
                        return MainTrackItem(kind: .image, filename: "fixture-image.png", sourceOut: clipDuration)
                    }
                    return MainTrackItem(kind: .video, filename: videoFilename, sourceOut: 2, sourceDuration: 2, speed: 2 / clipDuration)
                }
                let copies = stress == "A" ? 1 : stress == "B" ? 2 : 4
                let originalText = result.textLayers[0], originalGIF = result.stickerLayers[0]
                let originalImage = result.imageOverlays[0], originalMusic = result.audioLayers[0], originalSound = result.audioLayers[1]
                result.textLayers = []; result.stickerLayers = []; result.imageOverlays = []; result.audioLayers = []
                for index in 0..<copies {
                    let offset = Double(index) * max(0, Double(count) * clipDuration - 10) / Double(max(1, copies - 1))
                    var textCopy = originalText; textCopy.id = UUID(); textCopy.start = offset + 1; textCopy.end = offset + 3; result.textLayers.append(textCopy)
                    var gif = originalGIF; gif.id = UUID(); gif.start = offset; gif.end = offset + 3; result.stickerLayers.append(gif)
                    var image = originalImage; image.id = UUID(); image.start = offset; image.end = offset + 3; result.imageOverlays.append(image)
                    var music = originalMusic; music.id = UUID(); music.start = offset; result.audioLayers.append(music)
                    var sound = originalSound; sound.id = UUID(); sound.start = offset; result.audioLayers.append(sound)
                }
                if ProcessInfo.processInfo.arguments.contains("-VizStressNoAudio") {
                    for index in result.mainTrack?.indices ?? (0..<0) { result.mainTrack?[index].muted = true }
                    for index in result.audioLayers.indices { result.audioLayers[index].muted = true }
                }
                if ProcessInfo.processInfo.arguments.contains("-VizStressVolumeZero") {
                    for index in result.mainTrack?.indices ?? (0..<0) { result.mainTrack?[index].sourceVolume = 0 }
                    for index in result.audioLayers.indices { result.audioLayers[index].volume = 0 }
                }
                try ProjectStore.save(result)
            }
            try "PASS project=\(project.id) text=\(text.id) duration=\(result.playbackDuration)".write(to: report, atomically: true, encoding: .utf8)
            return result
        } catch {
            try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8)
            return nil
        }
    }

    // DEBUG-only controlled experiment. The minimal path copies the same source
    // track edit lists into a fresh AVFoundation composition and omits Viz's
    // video compositor and EditorModel's seek scheduler. It is not visually
    // equivalent to the editor and must not be used as an export reference.
    private static func seekIsolationTest() async {
        let args = ProcessInfo.processInfo.arguments
        let mode = args.firstIndex(of: "-VizIsolationMode").flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } ?? "A"
        let report = ProjectStore.root.appendingPathComponent("seek-isolation-\(mode).txt")
        try? "START mode=\(mode)".write(to: report, atomically: true, encoding: .utf8)
        guard let project = await createUIFixture(start: 1, stress: "C") else {
            try? "FAIL fixture".write(to: report, atomically: true, encoding: .utf8); return
        }
        var flattenedURL: URL?
        defer {
            try? ProjectStore.delete(project)
            if let flattenedURL { try? FileManager.default.removeItem(at: flattenedURL) }
        }
        do {
            let model: EditorModel?
            let player: AVPlayer
            if mode == "E" {
                let built = try await MainTrackEngine.build(project: project, outputShortSide: 720)
                guard let export = AVAssetExportSession(asset: built.composition, presetName: AVAssetExportPresetHighestQuality) else { throw CocoaError(.fileWriteUnknown) }
                export.audioMix = built.audioMix
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("viz-isolation-flat-\(UUID().uuidString).mp4")
                flattenedURL = url
                try? "PREPARING mode=\(mode) project=\(project.id.uuidString)".write(to: report, atomically: true, encoding: .utf8)
                try await export.export(to: url, as: .mp4)
                player = AVPlayer(url: url); model = nil
            } else if mode == "D" {
                let built = try await MainTrackEngine.build(project: project, outputShortSide: 720)
                let duration = try await built.composition.load(.duration)
                let clone = AVMutableComposition()
                for mediaType in [AVMediaType.video, .audio] {
                    for track in try await built.composition.loadTracks(withMediaType: mediaType) {
                        guard let dest = clone.addMutableTrack(withMediaType: mediaType, preferredTrackID: track.trackID) else { throw CocoaError(.fileWriteUnknown) }
                        let range = try await track.load(.timeRange)
                        guard range.duration > .zero, range.start < duration else { continue }
                        try dest.insertTimeRange(range, of: track, at: range.start)
                        if mediaType == .video { dest.preferredTransform = try await track.load(.preferredTransform) }
                    }
                }
                let item = AVPlayerItem(asset: clone)
                item.audioMix = built.audioMix
                player = AVPlayer(playerItem: item); model = nil
            } else {
                let editor = EditorModel(project: project)
                for _ in 0..<100 {
                    if editor.previewReady { break }
                    try await Task.sleep(for: .milliseconds(100))
                }
                guard editor.previewReady else { throw CocoaError(.fileReadUnknown) }
                model = editor; player = editor.player
            }
            guard let asset = player.currentItem?.asset else { throw CocoaError(.fileReadUnknown) }
            let audioTracks = try await asset.loadTracks(withMediaType: .audio).count
            for index in 0..<2000 {
                let time = Double((index * 71) % 18000) / 100
                if let model { model.seek(to: time) }
                else { player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: { _ in }) }
                if index % 250 == 0 { try? "RUN mode=\(mode) project=\(project.id.uuidString) audioTracks=\(audioTracks) submitted=\(index)".write(to: report, atomically: true, encoding: .utf8) }
                try await Task.sleep(for: .milliseconds(30))
            }
            try await Task.sleep(for: .seconds(1))
            let counts = model.map { "requests=\($0.debugSeekRequests) submissions=\($0.debugSeekSubmissions) completions=\($0.debugSeekCompletions) stale=\($0.debugStaleSeekCompletions)" } ?? "minimal-direct-seeks=2000"
            try "PASS mode=\(mode) project=\(project.id.uuidString) audioTracks=\(audioTracks) \(counts) playerTime=\(player.currentTime().seconds)".write(to: report, atomically: true, encoding: .utf8)
        } catch {
            try? "FAIL mode=\(mode) error=\(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8)
        }
    }

    private static func seekReplacementTest() async {
        let report = ProjectStore.root.appendingPathComponent("seek-replacement-test.txt")
        guard let project = await createUIFixture(start: 1) else {
            try? "FAIL fixture".write(to: report, atomically: true, encoding: .utf8); return
        }
        defer { try? ProjectStore.delete(project) }
        let model = EditorModel(project: project)
        for _ in 0..<100 {
            if model.previewReady { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard model.previewReady else {
            try? "FAIL initial readiness".write(to: report, atomically: true, encoding: .utf8); return
        }
        var replaced = 0
        for index in 0..<8 {
            let previous = model.player.currentItem
            model.seek(to: Double(index % 5) + 0.5)
            model.rebuildPlayer()
            for _ in 0..<100 {
                if model.player.currentItem !== previous { replaced += 1; break }
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
        model.seek(to: 3.25)
        try? await Task.sleep(for: .seconds(2))
        let actual = model.player.currentTime().seconds
        let ok = replaced == 8 && actual.isFinite && abs(actual - 3.25) < 0.05
        try? "\(ok ? "PASS" : "FAIL") replacements=\(replaced)/8 requests=\(model.debugSeekRequests) submissions=\(model.debugSeekSubmissions) completions=\(model.debugSeekCompletions) stale=\(model.debugStaleSeekCompletions) finalPlayerTime=\(actual)".write(to: report, atomically: true, encoding: .utf8)
    }

    private static func audioTimingTest(overlap: Bool) async {
        let report = ProjectStore.root.appendingPathComponent(overlap ? "audio-overlap-test.txt" : "audio-timing-test.txt")
        guard var project = await createUIFixture(start: 1) else {
            try? "FAIL fixture".write(to: report, atomically: true, encoding: .utf8); return
        }
        defer { try? ProjectStore.delete(project) }
        guard var sound = project.audioLayers.first(where: { $0.kind == .sound }) else {
            try? "FAIL sound".write(to: report, atomically: true, encoding: .utf8); return
        }
        sound.start = 3; sound.duration = 0.2; sound.sourceOffset = 0
        sound.fadeIn = 0; sound.fadeOut = 0; sound.loop = false; sound.muted = false
        if overlap, var music = project.audioLayers.first(where: { $0.kind == .music }) {
            music.start = 2; music.duration = 2; music.sourceOffset = 0
            music.fadeIn = 0; music.fadeOut = 0; music.loop = false; music.muted = false
            project.audioLayers = [music, sound]
        } else if overlap {
            try? "FAIL music".write(to: report, atomically: true, encoding: .utf8); return
        } else { project.audioLayers = [sound] }
        for index in project.mainTrack?.indices ?? (0..<0) { project.mainTrack?[index].muted = true }
        let model = EditorModel(project: project)
        await model.export(size: 720, fps: 30)
        guard let output = model.exportURL else {
            try? "FAIL export \(model.errorMessage ?? "unknown")".write(to: report, atomically: true, encoding: .utf8); return
        }
        try? "EXPORTED music=\(overlap ? "2.0–4.0" : "none") sound=3.0–3.2 path=\(output.path)".write(to: report, atomically: true, encoding: .utf8)
    }

    static func reorderedClipExportTest(id: String) async -> String {
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  source.timelineItems.count >= 2,
                  source.timelineItems[0].kind == .video,
                  source.timelineItems[1].kind == .image else { return "FAIL expected reordered video/image" }
            let copy = try ProjectStore.duplicate(source)
            defer { try? ProjectStore.delete(copy) }
            let model = EditorModel(project: copy)
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { return "FAIL export \(model.errorMessage ?? "unknown")" }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: output))
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
            let times = [0.5, source.timelineItems[0].timelineDuration + 0.5]
            var samples: [[[UInt8]]] = []
            for seconds in times {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: seconds, preferredTimescale: 600))
                var bytes = [UInt8](repeating: 0, count: 64 * 64 * 4)
                guard let context = CGContext(data: &bytes, width: 64, height: 64, bitsPerComponent: 8,
                                              bytesPerRow: 64 * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "FAIL pixel buffer" }
                context.draw(frame, in: CGRect(x: 0, y: 0, width: 64, height: 64))
                samples.append([8, 56].map { x in Array(bytes[((32 * 64 + x) * 4)..<((32 * 64 + x) * 4 + 3)]) })
            }
            let video = samples[0], image = samples[1]
            let pass = video.allSatisfy { Int($0[0]) > Int($0[2]) + 80 } &&
                Int(image[0][0]) > Int(image[0][2]) + 80 && Int(image[1][2]) > Int(image[1][0]) + 80
            return "\(pass ? "PASS" : "FAIL") reordered export times=\(times) RGB=\(samples)"
        } catch { return "FAIL \(error.localizedDescription)" }
    }

    static func textTimingExportTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("text-timing-export-test.txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  let text = source.textLayers.first, text.start > 0.25, text.end + 0.25 < source.playbackDuration else { throw CocoaError(.fileReadCorruptFile) }
            let copy = try ProjectStore.duplicate(source)
            defer { try? ProjectStore.delete(copy) }
            let model = EditorModel(project: copy)
            let times = [text.start - 0.2, (text.start + text.end) / 2, text.end + 0.2]
            func samples(_ url: URL) async throws -> [[UInt8]] {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
                var output: [[UInt8]] = []
                for time in times {
                    let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                    var pixels = [UInt8](repeating: 0, count: 96 * 96 * 4)
                    guard let context = CGContext(data: &pixels, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 96 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadCorruptFile) }
                    context.draw(frame, in: CGRect(x: 0, y: 0, width: 96, height: 96)); output.append(pixels)
                }
                return output
            }
            await model.export(size: 720, fps: 30)
            guard let withText = model.exportURL else { throw CocoaError(.fileWriteUnknown) }
            let actual = try await samples(withText)
            model.change { $0.textLayers = [] }
            await model.export(size: 720, fps: 30)
            guard let withoutText = model.exportURL else { throw CocoaError(.fileWriteUnknown) }
            let baseline = try await samples(withoutText)
            let differences = zip(actual, baseline).map { a, b in zip(a, b).reduce(0.0) { $0 + Double(abs(Int($1.0) - Int($1.1))) } / Double(a.count) }
            let passed = differences[0] < 1 && differences[1] > 0.02 && differences[2] < 1
            try "\(passed ? "PASS" : "FAIL") start=\(text.start) end=\(text.end) times=\(times) frameDiffs=\(differences)".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func rebuildPlaybackTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("rebuild-playback-test.txt")
        guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }), source.mainTrack != nil else {
            try? "FAIL missing multiclip fixture".write(to: report, atomically: true, encoding: .utf8); return
        }
        let model = EditorModel(project: source)
        for _ in 0..<100 {
            if model.previewReady { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard model.previewReady, let original = model.player.currentItem else {
            try? "FAIL initial player not ready".write(to: report, atomically: true, encoding: .utf8); return
        }
        model.togglePlay()
        model.rebuildPlayer()
        let retained = model.player.currentItem === original && model.isPlaying && model.previewReady
        for _ in 0..<100 {
            if model.player.currentItem !== original { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        let replaced = model.player.currentItem !== original
        let resumed = model.isPlaying
        try? await Task.sleep(for: .seconds(1))
        let before = model.player.currentTime().seconds
        try? await Task.sleep(for: .milliseconds(500))
        let advance = model.player.currentTime().seconds - before
        let moving = advance.isFinite && advance > 0.1
        try? "\(retained && replaced && resumed && moving ? "PASS" : "FAIL") retained=\(retained) replaced=\(replaced) playbackState=\(resumed) timeAdvance=\(advance)".write(to: report, atomically: true, encoding: .utf8)
    }

    private static func creativeDraftTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("creative-draft-test.txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  let sound = Bundle.main.url(forResource: "sfx_pop", withExtension: "wav") else { throw NSError(domain: "VizCreativeDraft", code: 1) }
            let copy = try ProjectStore.duplicate(source)
            let model = EditorModel(project: copy)
            let initial = model.project
            model.beginSheetDraft(); let textID = model.addText()
            model.change { if let i = $0.textLayers.firstIndex(where: { $0.id == textID }) { $0.textLayers[i].text = "Việt 日本語" } }
            model.finishSheetDraft(apply: false)
            guard model.project == initial else { throw NSError(domain: "VizCreativeDraft", code: 2) }
            model.beginSheetDraft(); let appliedText = model.addText()
            model.change { if let i = $0.textLayers.firstIndex(where: { $0.id == appliedText }) { $0.textLayers[i].animation = .fade } }
            model.finishSheetDraft(apply: true)
            model.undo(); guard model.project.textLayers.count == initial.textLayers.count else { throw NSError(domain: "VizCreativeDraft", code: 8) }
            model.redo(); guard model.project.textLayers.first(where: { $0.id == appliedText })?.animation == .fade else { throw NSError(domain: "VizCreativeDraft", code: 9) }
            model.beginSheetDraft(); await model.addAudio(url: sound, name: "Pop", kind: .sound)
            guard model.pendingSheetAudio == 0, model.project.audioLayers.count == initial.audioLayers.count + 1,
                  ProjectStore.load().first(where: { $0.id == copy.id })?.audioLayers.count == initial.audioLayers.count else { throw NSError(domain: "VizCreativeDraft", code: 3) }
            model.finishSheetDraft(apply: false)
            guard model.project.audioLayers.count == initial.audioLayers.count else { throw NSError(domain: "VizCreativeDraft", code: 4) }
            model.beginSheetDraft(); await model.addAudio(url: sound, name: "Pop", kind: .sound); model.finishSheetDraft(apply: true)
            model.undo(); guard model.project.audioLayers.count == initial.audioLayers.count else { throw NSError(domain: "VizCreativeDraft", code: 5) }
            model.redo(); guard model.project.audioLayers.count == initial.audioLayers.count + 1 else { throw NSError(domain: "VizCreativeDraft", code: 6) }
            let committedCount = model.project.audioLayers.count
            model.beginSheetDraft()
            let ticket = model.reserveSheetAudioImport()
            let pending = Task { await model.addAudio(url: sound, name: "Pop", kind: .sound, sheetTicket: ticket) }
            model.finishSheetDraft(apply: false)
            await pending.value
            guard model.project.audioLayers.count == committedCount, model.pendingSheetAudio == 0 else { throw NSError(domain: "VizCreativeDraft", code: 7) }
            try "PASS textCancel=true textAnimationApplyUndoRedo=true audioNotSavedBeforeApply=true audioCancel=true audioApplyUndoRedo=true cancelDuringImport=true".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func allFilterExportTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("all-filter-export-test.txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }), source.timelineItems.count == 3,
                  source.timelineItems.filter({ $0.kind == .video }).count == 2,
                  source.timelineItems.filter({ $0.kind == .image }).count == 1 else { throw NSError(domain: "VizAllFilter", code: 1) }
            let copy = try ProjectStore.duplicate(source)
            let model = EditorModel(project: copy)
            model.change { project in
                project.filter = "Original"; project.intensity = 1
                for index in project.mainTrack?.indices ?? 0..<0 {
                    project.mainTrack?[index].filterOverride = "Original"
                    project.mainTrack?[index].intensityOverride = 1
                    project.mainTrack?[index].adjustmentsOverride = Adjustments()
                }
                project.textLayers = []; project.stickerLayers = []; project.imageOverlays = []; project.audioLayers = []
            }
            let times = [model.project.timelineItems[0].timelineDuration / 2,
                         model.project.timelineItems[0].timelineDuration + model.project.timelineItems[1].timelineDuration / 2,
                         model.project.timelineItems[0].timelineDuration + model.project.timelineItems[1].timelineDuration + model.project.timelineItems[2].timelineDuration / 2]
            func samples(_ url: URL) async throws -> [[UInt8]] {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
                var output: [[UInt8]] = []
                for time in times {
                    let image = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                    var pixels = [UInt8](repeating: 0, count: 24 * 24 * 4)
                    guard let context = CGContext(data: &pixels, width: 24, height: 24, bitsPerComponent: 8, bytesPerRow: 24 * 4,
                                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw NSError(domain: "VizAllFilter", code: 2) }
                    context.draw(image, in: CGRect(x: 0, y: 0, width: 24, height: 24))
                    output.append(pixels)
                }
                return output
            }
            await model.export(size: 720, fps: 30)
            guard let ungraded = model.exportURL else { throw NSError(domain: "VizAllFilter", code: 3, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "baseline export failed"]) }
            let baseline = try await samples(ungraded)
            model.beginSheetDraft(); model.applyFilterToAll("Saigon Chrome", intensity: 1); model.finishSheetDraft(apply: true)
            let applied = model.project.mainTrack
            model.undo()
            guard model.project.mainTrack?.allSatisfy({ $0.filterOverride == "Original" }) == true else { throw NSError(domain: "VizAllFilter", code: 4) }
            model.redo()
            guard model.project.mainTrack == applied else { throw NSError(domain: "VizAllFilter", code: 5) }
            await model.export(size: 720, fps: 30)
            guard let graded = model.exportURL else { throw NSError(domain: "VizAllFilter", code: 6, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "filtered export failed"]) }
            let filtered = try await samples(graded)
            let differences = zip(baseline, filtered).map { a, b in
                zip(a, b).reduce(0.0) { $0 + Double(abs(Int($1.0) - Int($1.1))) } / Double(a.count)
            }
            guard differences.allSatisfy({ $0 > 0.15 }) else { throw NSError(domain: "VizAllFilter", code: 7, userInfo: [NSLocalizedDescriptionKey: "frame differences \(differences)"]) }
            model.beginSheetDraft(); model.applyFilterToAll("Saigon Chrome", intensity: 0); model.finishSheetDraft(apply: true)
            await model.export(size: 720, fps: 30)
            guard let zero = model.exportURL else { throw NSError(domain: "VizAllFilter", code: 8) }
            let zeroFrames = try await samples(zero)
            let zeroDifferences = zip(baseline, zeroFrames).map { a, b in
                zip(a, b).reduce(0.0) { $0 + Double(abs(Int($1.0) - Int($1.1))) } / Double(a.count)
            }
            guard zeroDifferences.allSatisfy({ $0 < 1 }) else { throw NSError(domain: "VizAllFilter", code: 9, userInfo: [NSLocalizedDescriptionKey: "zero intensity differences \(zeroDifferences)"]) }
            try "PASS clips=video,video,image filter=Saigon Chrome intensity=1 differences=\(differences) zeroIntensityDifferences=\(zeroDifferences) undo=true redo=true".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func speedMatrixTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("speed-matrix-test.txt")
        var results: [String] = []
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  let original = source.timelineItems.last(where: { $0.kind == .video && ($0.sourceDuration ?? 0) >= 1 }) else { throw NSError(domain: "VizSpeedMatrix", code: 1) }
            let copy = try ProjectStore.duplicate(source)
            let model = EditorModel(project: copy)
            var clip = original; clip.sourceIn = 0; clip.sourceOut = 1; clip.speed = 1; clip.muted = false
            model.change { project in
                project.mainTrack = [clip]; project.audioLayers = []; project.textLayers = []
                project.stickerLayers = []; project.imageOverlays = []
            }
            let sourceAsset = AVURLAsset(url: ProjectStore.mediaURL(for: model.project, item: clip))
            let sourceAudio = try await sourceAsset.loadTracks(withMediaType: .audio).count
            for speed in [0.1, 0.5, 1.0, 2.0, 5.0, 10.0] {
                model.setMainSpeed(id: clip.id, speed: speed)
                let start = CFAbsoluteTimeGetCurrent()
                await model.export(size: 720, fps: 30)
                guard let output = model.exportURL else { throw NSError(domain: "VizSpeedMatrix", code: 2, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
                let result = AVURLAsset(url: output)
                let duration = try await result.load(.duration).seconds
                let audioTracks = try await result.loadTracks(withMediaType: .audio)
                let audioCount = audioTracks.count
                let videoTracks = try await result.loadTracks(withMediaType: .video)
                let videoRange = try await videoTracks.first?.load(.timeRange)
                var meanAudio = 0.0
                if let audioTrack = audioTracks.first {
                    let reader = try AVAssetReader(asset: result)
                    let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM,
                        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false])
                    guard reader.canAdd(output) else { throw NSError(domain: "VizSpeedMatrix", code: 4) }
                    reader.add(output); guard reader.startReading() else { throw NSError(domain: "VizSpeedMatrix", code: 5) }
                    var sum = 0.0, count = 0
                    while let sample = output.copyNextSampleBuffer() {
                        guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
                        var length = 0; var pointer: UnsafeMutablePointer<Int8>?
                        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == kCMBlockBufferNoErr, let pointer else { continue }
                        let values = UnsafeRawPointer(pointer).assumingMemoryBound(to: Int16.self)
                        for index in 0..<(length / 2) { sum += Double(abs(Int(values[index]))); count += 1 }
                    }
                    meanAudio = count == 0 ? 0 : sum / Double(count)
                }
                let expected = 1 / speed
                guard abs(duration - expected) <= 0.05, sourceAudio == 0 || audioCount > 0 else {
                    throw NSError(domain: "VizSpeedMatrix", code: 3, userInfo: [NSLocalizedDescriptionKey: "speed=\(speed) expected=\(expected) actual=\(duration) sourceAudio=\(sourceAudio) outputAudio=\(audioCount)"])
                }
                results.append("\(speed)x expected=\(expected)s actual=\(duration)s video=\(videoRange?.duration.seconds ?? -1)s audio=\(audioCount) decodedAudioMean=\(meanAudio) export=\(CFAbsoluteTimeGetCurrent() - start)s")
            }
            try ("PASS sourceAudio=\(sourceAudio)\n" + results.joined(separator: "\n")).write(to: report, atomically: true, encoding: .utf8)
        } catch { try? ("FAIL \(error.localizedDescription)\n" + results.joined(separator: "\n")).write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func draftTest(id: String) {
        let report = ProjectStore.root.appendingPathComponent("draft-test.txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  (source.mainTrack?.count ?? 0) >= 2 else { throw NSError(domain: "VizDraft", code: 1) }
            let copy = try ProjectStore.duplicate(source)
            let model = EditorModel(project: copy)
            let initial = model.project
            model.beginSheetDraft()
            model.applyFilterToAll("Golden 200", intensity: 0.6)
            guard ProjectStore.load().first(where: { $0.id == copy.id }) == initial else { throw NSError(domain: "VizDraft", code: 2) }
            model.finishSheetDraft(apply: false)
            guard model.project == initial else { throw NSError(domain: "VizDraft", code: 3) }
            model.beginSheetDraft()
            model.applyFilterToAll("Golden 200", intensity: 0.6)
            model.finishSheetDraft(apply: true)
            guard model.project.mainTrack?.allSatisfy({ $0.filterOverride == "Golden 200" && $0.intensityOverride == 0.6 }) == true,
                  ProjectStore.load().first(where: { $0.id == copy.id })?.mainTrack?.allSatisfy({ $0.filterOverride == "Golden 200" }) == true else { throw NSError(domain: "VizDraft", code: 4) }
            model.undo()
            guard model.project.mainTrack == initial.mainTrack else { throw NSError(domain: "VizDraft", code: 5) }
            model.redo()
            guard model.project.mainTrack?.allSatisfy({ $0.filterOverride == "Golden 200" }) == true else { throw NSError(domain: "VizDraft", code: 6) }
            model.change { $0.mainTrack?[0].filterOverride = "Saigon Chrome" }
            guard model.project.mainTrack?[1].filterOverride == "Golden 200",
                  model.project.mainTrack?[0].speed == initial.mainTrack?[0].speed,
                  model.project.mainTrack?[0].muted == initial.mainTrack?[0].muted else { throw NSError(domain: "VizDraft", code: 7) }
            try "PASS draftNotSaved=true cancel=true allClips=true persistence=true undo=true redo=true independent=true".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func clipGradeTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("clip-grade-test.txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { throw NSError(domain: "ClipGrade", code: 1) }
            let copy = try ProjectStore.duplicate(source)
            let model = EditorModel(project: copy)
            model.change { project in
                var items = (0..<3).map { _ in MainTrackItem(kind: .video, filename: project.mediaFilename, sourceOut: 0.5, sourceDuration: project.sourceDuration) }
                items[0].filterOverride = "Saigon Chrome"; items[0].adjustmentsOverride = Adjustments(brightness: -3)
                items[1].filterOverride = "Golden 200"; items[1].adjustmentsOverride = Adjustments(brightness: -1)
                items[2].filterOverride = "Original"; items[2].adjustmentsOverride = Adjustments()
                project.mainTrack = items
            }
            guard let saved = ProjectStore.load().first(where: { $0.id == copy.id }),
                  saved.timelineItems.map(\.filterOverride) == ["Saigon Chrome", "Golden 200", "Original"] else { throw NSError(domain: "ClipGrade", code: 2) }
            await model.export(size: 720, fps: 30)
            guard let url = model.exportURL else { throw NSError(domain: "ClipGrade", code: 3, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
            var colors: [[UInt8]] = []
            for time in [0.25, 0.75, 1.25] {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                guard let crop = frame.cropping(to: CGRect(x: frame.width / 2, y: frame.height / 2, width: 1, height: 1)),
                      let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw NSError(domain: "ClipGrade", code: 4) }
                context.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                let p = context.data!.assumingMemoryBound(to: UInt8.self); colors.append([p[0], p[1], p[2]])
            }
            guard colors[0] != colors[1], colors[1] != colors[2] else { throw NSError(domain: "ClipGrade", code: 5, userInfo: [NSLocalizedDescriptionKey: "Colors unchanged: \(colors)"]) }
            let middleID = model.project.timelineItems[1].id
            guard model.splitMainVideo(id: middleID, at: 0.75), model.project.timelineItems.count == 4,
                  model.project.timelineItems[1].filterOverride == "Golden 200", model.project.timelineItems[2].filterOverride == "Golden 200" else { throw NSError(domain: "ClipGrade", code: 6) }
            model.change { $0.mainTrack?[1].filterOverride = "Original" }
            guard model.project.timelineItems[2].filterOverride == "Golden 200" else { throw NSError(domain: "ClipGrade", code: 7) }
            model.undo()
            guard model.project.timelineItems[1].filterOverride == "Golden 200" else { throw NSError(domain: "ClipGrade", code: 8) }
            model.redo()
            guard model.project.timelineItems[1].filterOverride == "Original" else { throw NSError(domain: "ClipGrade", code: 9) }
            try "PASS filters=Saigon Chrome,Golden 200,Original saved=true splitInheritance=true independentEditUndoRedo=true colors=\(colors) output=\(url.path)".write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func splitTest() async {
        let report = ProjectStore.root.appendingPathComponent("split-test.txt")
        let input = ProjectStore.root.appendingPathComponent("split-two-color.mov")
        do {
            if !FileManager.default.fileExists(atPath: input.path) { try await makeTwoColorVideo(at: input) }
            let duration = try await AVURLAsset(url: input).load(.duration).seconds
            let project = try await ProjectStore.importVideo(input, duration: duration)
            let model = EditorModel(project: project)
            model.seek(to: 1)
            guard model.splitMainVideo(id: project.id, at: 1), model.project.timelineItems.count == 2 else {
                throw NSError(domain: "VizSplitTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "split failed"])
            }
            let splitIDs = model.project.timelineItems.map(\.id)
            model.undo()
            guard model.project.timelineItems.count == 1 else { throw NSError(domain: "VizSplitTest", code: 2) }
            model.redo()
            guard model.project.timelineItems.map(\.id) == splitIDs else { throw NSError(domain: "VizSplitTest", code: 3) }
            model.moveMainItem(from: 1, to: 0)
            let reordered = model.project.timelineItems.map(\.id)
            guard reordered == splitIDs.reversed() else { throw NSError(domain: "VizSplitTest", code: 4) }
            let restored = ProjectStore.load().first { $0.id == project.id }
            guard restored?.timelineItems.map(\.id) == reordered else { throw NSError(domain: "VizSplitTest", code: 5) }
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "VizSplitTest", code: 6, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: output))
            generator.appliesPreferredTrackTransform = true
            var colors: [[UInt8]] = []
            var framePaths: [String] = []
            for (index, seconds) in [0.35, 1.35].enumerated() {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: seconds, preferredTimescale: 600))
                let path = ProjectStore.root.appendingPathComponent("split-frame-\(index)-\(project.id).png")
                try UIImage(cgImage: frame).pngData()?.write(to: path)
                framePaths.append(path.path)
                let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(frame, in: CGRect(x: -frame.width / 2, y: -frame.height / 2, width: frame.width, height: frame.height))
                let pointer = context.data!.assumingMemoryBound(to: UInt8.self)
                colors.append([pointer[0], pointer[1], pointer[2]])
            }
            let blueFirst = colors[0][2] > 190 && colors[0][0] < 65
            let redSecond = colors[1][0] > 190 && colors[1][2] < 65
            let first = model.project.timelineItems[0]
            model.trimMainVideo(id: first.id, isStart: true, sourceTime: 1.25)
            let trimmed = model.project.timelineItems[0]
            guard abs(trimmed.sourceIn - 1.25) < 0.01,
                  abs(model.project.playbackDuration - 1.75) < 0.02 else { throw NSError(domain: "VizSplitTest", code: 14) }
            model.undo()
            guard abs(model.project.playbackDuration - 2) < 0.02 else { throw NSError(domain: "VizSplitTest", code: 15) }
            model.redo()
            guard abs(model.project.playbackDuration - 1.75) < 0.02 else { throw NSError(domain: "VizSplitTest", code: 16) }
            let result = "\(blueFirst && redSecond ? "PASS" : "FAIL") split=2 undoRedo=true reorder=true persisted=true trimStart=1.25 trimmedDuration=\(model.project.playbackDuration) trimUndoRedo=true colors=\(colors) project=\(project.id) output=\(output.path) frames=\(framePaths)"
            try result.write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func layeredMultiClipTest(id: String, moveLayer: Bool = false) async {
        let report = ProjectStore.root.appendingPathComponent("\(moveLayer ? "moved-layer" : "layered-multiclip")-\(id).txt")
        do {
            guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
                  source.timelineItems.count == 3,
                  let effect = Bundle.main.url(forResource: "sfx_pop", withExtension: "wav"),
                  let music = Bundle.main.url(forResource: "music_ambient", withExtension: "wav") else {
                throw NSError(domain: "VizLayeredMultiClip", code: 1)
            }
            let project = try ProjectStore.duplicate(source)
            let model = EditorModel(project: project)
            model.change { project in
                for index in project.mainTrack?.indices ?? 0..<0 { project.mainTrack?[index].muted = true }
            }
            model.seek(to: 0)
            let textID = model.addText()
            model.change { project in
                guard let index = project.textLayers.firstIndex(where: { $0.id == textID }) else { return }
                project.textLayers[index].text = "Việt 日本語 한국어 中文"
                project.textLayers[index].start = 0
                project.textLayers[index].end = project.playbackDuration
                project.textLayers[index].centerY = 0.18
                project.textLayers[index].fontSize = 52
            }
            let gif = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(gif, "com.compuserve.gif" as CFString, 2, nil) else {
                throw NSError(domain: "VizLayeredMultiClip", code: 2)
            }
            for (color, delay) in [(UIColor.red, 0.2), (UIColor.blue, 0.6)] {
                guard let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                    throw NSError(domain: "VizLayeredMultiClip", code: 3)
                }
                context.clear(CGRect(x: 0, y: 0, width: 64, height: 64))
                context.setFillColor(color.cgColor)
                context.fillEllipse(in: CGRect(x: 4, y: 4, width: 56, height: 56))
                guard let frame = context.makeImage() else { throw NSError(domain: "VizLayeredMultiClip", code: 3) }
                CGImageDestinationAddImage(destination, frame, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
            }
            guard CGImageDestinationFinalize(destination) else { throw NSError(domain: "VizLayeredMultiClip", code: 4) }
            await model.addOwnedGIF(data: gif as Data, name: "Original QA GIF")
            await model.addAudio(url: effect, name: "Pop", kind: .sound)
            model.seek(to: 0.6)
            await model.addAudio(url: music, name: "Ambient", kind: .music)
            model.change { project in
                project.filter = "Saigon Chrome"
                project.intensity = 0.55
                if let index = project.stickerLayers.indices.first {
                    project.stickerLayers[index].start = 0.3
                    project.stickerLayers[index].end = min(2.3, project.playbackDuration)
                }
            }
            guard model.errorMessage == nil,
                  model.project.textLayers.count == 1,
                  model.project.stickerLayers.count == 1,
                  model.project.audioLayers.count == 2 else {
                throw NSError(domain: "VizLayeredMultiClip", code: 5, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "layer insertion failed"])
            }
            if moveLayer, let layer = model.project.stickerLayers.first {
                model.change { project in
                    if let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) { project.stickerLayers[index].end = 1.4 }
                }
                model.beginInteractiveEdit()
                model.updateInteractiveEdit { project in
                    if let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) {
                        let length = project.stickerLayers[index].end - project.stickerLayers[index].start
                        project.stickerLayers[index].start = 1.0; project.stickerLayers[index].end = 1.0 + length
                    }
                }
                model.endInteractiveEdit()
                model.undo()
                guard abs((model.project.stickerLayers.first?.start ?? -1) - 0.3) < 0.001 else { throw NSError(domain: "VizMoveLayer", code: 1) }
                model.redo()
                guard abs((model.project.stickerLayers.first?.start ?? -1) - 1.0) < 0.001 else { throw NSError(domain: "VizMoveLayer", code: 2) }
            }
            let exportStart = CFAbsoluteTimeGetCurrent()
            await model.export(size: 720, fps: 30)
            let exportSeconds = CFAbsoluteTimeGetCurrent() - exportStart
            guard let output = model.exportURL else {
                throw NSError(domain: "VizLayeredMultiClip", code: 6, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"])
            }
            let asset = AVURLAsset(url: output)
            let duration = try await asset.load(.duration).seconds
            let video = try await asset.loadTracks(withMediaType: .video)
            let audio = try await asset.loadTracks(withMediaType: .audio)
            let rate = try await video.first?.load(.nominalFrameRate) ?? 0
            var audioMeanAbsolute = 0.0
            if let track = audio.first {
                let reader = try AVAssetReader(asset: asset)
                let pcm = AVAssetReaderTrackOutput(track: track, outputSettings: [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsNonInterleaved: false
                ])
                guard reader.canAdd(pcm) else { throw NSError(domain: "VizLayeredMultiClip", code: 8) }
                reader.add(pcm)
                guard reader.startReading() else { throw reader.error ?? NSError(domain: "VizLayeredMultiClip", code: 9) }
                var total = 0.0
                var count = 0
                while let sample = pcm.copyNextSampleBuffer() {
                    guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
                    var length = 0
                    var pointer: UnsafeMutablePointer<Int8>?
                    guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil,
                                                      totalLengthOut: &length, dataPointerOut: &pointer) == kCMBlockBufferNoErr,
                          let pointer else { continue }
                    let values = UnsafeRawPointer(pointer).assumingMemoryBound(to: Int16.self)
                    for index in 0..<(length / MemoryLayout<Int16>.size) {
                        total += Double(abs(Int(values[index])))
                        count += 1
                    }
                }
                audioMeanAbsolute = count > 0 ? total / Double(count) : 0
            }
            let saved = ProjectStore.load().first(where: { $0.id == project.id })
            guard video.count == 1, audio.count > 0, abs(duration - project.playbackDuration) < 0.06,
                  audioMeanAbsolute > 10,
                  saved?.textLayers.count == 1, saved?.stickerLayers.count == 1,
                  saved?.audioLayers.count == 2 else { throw NSError(domain: "VizLayeredMultiClip", code: 7) }
            if moveLayer && abs((saved?.stickerLayers.first?.start ?? -1) - 1.0) > 0.001 {
                throw NSError(domain: "VizMoveLayer", code: 3)
            }
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            var paths: [String] = []
            var centerColors: [[UInt8]] = []
            let sampleTimes = moveLayer ? [0.15, 0.35, 0.55, 1.15, 1.55, 2.45] : [0.15, 0.35, 0.55, 1.15, 2.25, 2.45]
            for (index, time) in sampleTimes.enumerated() {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                let path = ProjectStore.root.appendingPathComponent("layered-frame-\(index)-\(project.id).png")
                try UIImage(cgImage: frame).pngData()?.write(to: path)
                paths.append(path.path)
                if let crop = frame.cropping(to: CGRect(x: frame.width / 2, y: frame.height / 2, width: 1, height: 1)),
                   let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                    context.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
                    centerColors.append([bytes[0], bytes[1], bytes[2]])
                }
            }
            let matchesMoved = centerColors.count == 6 && abs(Int(centerColors[1][0]) - Int(centerColors[1][2])) < 60 && Int(centerColors[3][0]) > Int(centerColors[3][2]) + 60 && Int(centerColors[4][2]) > Int(centerColors[4][0]) + 60
            let matchesOriginal = centerColors.count == 6 &&
                  Int(centerColors[1][0]) > Int(centerColors[1][2]) + 60 &&
                  Int(centerColors[2][2]) > Int(centerColors[2][0]) + 60 &&
                  Int(centerColors[4][2]) > Int(centerColors[4][0]) + 60 &&
                  centerColors[5].allSatisfy({ $0 > 180 })
            guard moveLayer ? matchesMoved : matchesOriginal else {
                throw NSError(domain: "VizLayeredMultiClip", code: 10,
                              userInfo: [NSLocalizedDescriptionKey: "GIF samples did not match timeline timing: \(centerColors)"])
            }
            let copy = ProjectStore.root.appendingPathComponent("layered-multiclip-output-\(project.id).mp4")
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: output, to: copy)
            let result = "PASS moved=\(moveLayer) project=\(project.id) duration=\(duration) fps=\(rate) videoTracks=\(video.count) audioTracks=\(audio.count) decodedAudioMeanAbsolute=\(audioMeanAbsolute) sourceMuted=true text=1 gif=1 audioLayers=2 filter=Saigon Chrome sampleTimes=\(sampleTimes) gifCenterColors=\(centerColors) exportSeconds=\(exportSeconds) frames=\(paths.joined(separator: ",")) output=\(copy.path)"
            try result.write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    private static func makeTwoColorVideo(at url: URL, patterned: Bool = false) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264,
                                                                          AVVideoWidthKey: 360, AVVideoHeightKey: 640])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: 360, kCVPixelBufferHeightKey as String: 640
        ])
        writer.add(input)
        guard writer.startWriting(), let pool = adaptor.pixelBufferPool else { throw NSError(domain: "VizSplitTest", code: 10) }
        writer.startSession(atSourceTime: .zero)
        let context = CIContext(options: [.cacheIntermediates: false])
        let designScene: CIImage? = {
            guard ProcessInfo.processInfo.arguments.contains("-VizDesignFixture") else { return nil }
            let format = UIGraphicsImageRendererFormat(); format.scale = 1
            let image = UIGraphicsImageRenderer(size: CGSize(width: 360, height: 640), format: format).image { canvas in
                let cg = canvas.cgContext
                let colors = [UIColor(red: 0.25, green: 0.43, blue: 0.48, alpha: 1).cgColor,
                              UIColor(red: 0.86, green: 0.69, blue: 0.50, alpha: 1).cgColor] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 460), options: [.drawsAfterEndLocation])
                UIColor(red: 0.98, green: 0.84, blue: 0.63, alpha: 1).setFill()
                cg.fillEllipse(in: CGRect(x: 232, y: 110, width: 66, height: 66))
                func mountain(_ points: [CGPoint], _ color: UIColor) {
                    let path = UIBezierPath(); path.move(to: points[0]); points.dropFirst().forEach { path.addLine(to: $0) }; path.close(); color.setFill(); path.fill()
                }
                mountain([CGPoint(x: 0, y: 365), CGPoint(x: 95, y: 222), CGPoint(x: 188, y: 366), CGPoint(x: 270, y: 250), CGPoint(x: 360, y: 350), CGPoint(x: 360, y: 640), CGPoint(x: 0, y: 640)], UIColor(red: 0.26, green: 0.36, blue: 0.34, alpha: 1))
                mountain([CGPoint(x: 0, y: 470), CGPoint(x: 100, y: 345), CGPoint(x: 210, y: 435), CGPoint(x: 360, y: 320), CGPoint(x: 360, y: 640), CGPoint(x: 0, y: 640)], UIColor(red: 0.13, green: 0.24, blue: 0.23, alpha: 1))
                UIColor(red: 0.15, green: 0.29, blue: 0.29, alpha: 1).setFill(); cg.fill(CGRect(x: 0, y: 530, width: 360, height: 110))
            }
            return CIImage(image: image)
        }()
        for frame in 0..<60 {
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer) == kCVReturnSuccess,
                  let buffer else { throw NSError(domain: "VizSplitTest", code: 11) }
            let color = frame < 30 ? CIColor.red : CIColor.blue
            var frameImage = CIImage(color: color).cropped(to: CGRect(x: 0, y: 0, width: 360, height: 640))
            if let designScene { frameImage = designScene }
            if patterned {
                let marker = CIImage(color: .green).cropped(to: CGRect(x: 0, y: 320, width: 180, height: 320))
                frameImage = marker.composited(over: frameImage)
                let moving = CIImage(color: .yellow).cropped(to: CGRect(x: 190 + frame % 30 * 4, y: 30, width: 32, height: 32))
                frameImage = moving.composited(over: frameImage)
                if ProcessInfo.processInfo.arguments.contains("-VizTrimEvidence") {
                    let stamp = UIGraphicsImageRenderer(size: CGSize(width: 150, height: 48)).image { canvas in
                        UIColor.black.setFill(); canvas.fill(CGRect(x: 0, y: 0, width: 150, height: 48))
                        let value = String(format: "SRC %02d:%02d", frame / 30, frame % 30)
                        (value as NSString).draw(at: CGPoint(x: 5, y: 5), withAttributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 22, weight: .bold), .foregroundColor: UIColor.white])
                    }
                    if let overlay = CIImage(image: stamp) {
                        frameImage = overlay.transformed(by: CGAffineTransform(translationX: 10, y: 490)).composited(over: frameImage)
                    }
                }
            }
            context.render(frameImage, to: buffer)
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)) else {
                throw writer.error ?? NSError(domain: "VizSplitTest", code: 12)
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? NSError(domain: "VizSplitTest", code: 13) }
    }

    static func imageFirstTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("image-first-\(id).txt")
        guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }),
              let imageItem = source.timelineItems.first(where: { $0.kind == .image }),
              let videoItem = source.timelineItems.first(where: { $0.kind == .video }) else {
            try? "FAIL test media missing".write(to: report, atomically: true, encoding: .utf8); return
        }
        do {
            let imageURL = ProjectStore.mediaURL(for: source, item: imageItem)
            let videoURL = ProjectStore.mediaURL(for: source, item: videoItem)
            let imageProject = try await ProjectStore.importImage(imageURL)
            let model = EditorModel(project: imageProject)
            await model.appendMedia([videoURL])
            guard model.project.timelineItems.count == 2 else { throw NSError(domain: "VizImageFirst", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "append failed"]) }
            model.change { $0.mainTrack?[1].sourceOut = 0.8 }
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "VizImageFirst", code: 2, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let asset = AVURLAsset(url: output)
            let duration = try await asset.load(.duration).seconds
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            let first = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.5, preferredTimescale: 600))
            let second = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 3.3, preferredTimescale: 600))
            let firstPath = ProjectStore.root.appendingPathComponent("image-first-photo-\(imageProject.id).png")
            let secondPath = ProjectStore.root.appendingPathComponent("image-first-video-\(imageProject.id).png")
            try UIImage(cgImage: first).pngData()?.write(to: firstPath)
            try UIImage(cgImage: second).pngData()?.write(to: secondPath)
            let restored = ProjectStore.load().first(where: { $0.id == imageProject.id })
            let result = "EXPORTED project=\(imageProject.id) duration=\(duration) persisted=\(restored?.timelineItems.count == 2) photo=\(firstPath.path) video=\(secondPath.path)"
            try result.write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func multiClipTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("multiclip-\(id).txt")
        guard let existing = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL source project missing".write(to: report, atomically: true, encoding: .utf8); return
        }
        do {
            let sourceURL = ProjectStore.mediaURL(for: existing)
            let alternate = ProjectStore.load().first { $0.id.uuidString == "6973674E-6C56-43B0-8AA6-04219485E3B6" }
            let secondVideoURL = alternate.map(ProjectStore.mediaURL(for:)) ?? sourceURL
            var project = try await ProjectStore.importVideo(sourceURL, duration: existing.sourceDuration)
            project.trimStart = 0; project.trimEnd = 0.8
            try ProjectStore.save(project)
            let model = EditorModel(project: project)
            let imageURL = ProjectStore.root.appendingPathComponent("test-still-\(project.id).png")
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 720, height: 1280))
            let still = renderer.pngData { context in
                UIColor.magenta.setFill(); context.fill(CGRect(x: 0, y: 0, width: 720, height: 1280))
                UIColor.white.setFill(); context.fill(CGRect(x: 120, y: 300, width: 480, height: 400))
            }
            try still.write(to: imageURL)
            await model.appendMedia([imageURL, secondVideoURL])
            try? FileManager.default.removeItem(at: imageURL)
            guard model.project.timelineItems.count == 3 else { throw NSError(domain: "VizMultiClip", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "append failed"]) }
            model.change { project in
                project.mainTrack?[1].sourceOut = 1.0
                project.mainTrack?[2].sourceIn = 0.4
                project.mainTrack?[2].sourceOut = 1.2
            }
            model.moveMainItem(from: 2, to: 0)
            guard model.project.timelineItems.map(\.kind) == [.video, .video, .image] else { throw NSError(domain: "VizMultiClip", code: 2) }
            let restored = ProjectStore.load().first { $0.id == project.id }
            guard restored?.timelineItems.map(\.id) == model.project.timelineItems.map(\.id) else { throw NSError(domain: "VizMultiClip", code: 3) }
            let start = CFAbsoluteTimeGetCurrent()
            await model.export(size: 720, fps: 30)
            guard let output = model.exportURL else { throw NSError(domain: "VizMultiClip", code: 4, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let exportSeconds = CFAbsoluteTimeGetCurrent() - start
            let asset = AVURLAsset(url: output)
            guard let video = try await asset.loadTracks(withMediaType: .video).first else { throw NSError(domain: "VizMultiClip", code: 5) }
            let duration = try await asset.load(.duration).seconds
            let size = try await video.load(.naturalSize)
            let rate = try await video.load(.nominalFrameRate)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            var framePaths: [String] = []
            for (index, time) in [0.3, 1.1, 2.1].enumerated() {
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                let path = ProjectStore.root.appendingPathComponent("multiclip-frame-\(index)-\(project.id).png")
                try UIImage(cgImage: frame).pngData()?.write(to: path)
                framePaths.append(path.path)
            }
            let audio = try await asset.loadTracks(withMediaType: .audio).count
            for _ in 0..<100 {
                if model.player.currentItem?.status == .readyToPlay { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
            model.seek(to: 0.65)
            try? await Task.sleep(for: .milliseconds(250))
            model.togglePlay()
            try? await Task.sleep(for: .milliseconds(500))
            let firstBoundaryPlayback = model.player.currentTime().seconds
            let firstPlaybackRate = model.player.rate
            let firstControlStatus = model.player.timeControlStatus.rawValue
            model.player.pause(); model.isPlaying = false
            model.seek(to: 1.5)
            try? await Task.sleep(for: .milliseconds(250))
            model.togglePlay()
            try? await Task.sleep(for: .milliseconds(500))
            let imageBoundaryPlayback = model.player.currentTime().seconds
            let imagePlaybackRate = model.player.rate
            let imageControlStatus = model.player.timeControlStatus.rawValue
            model.player.pause(); model.isPlaying = false
            let copy = ProjectStore.root.appendingPathComponent("multiclip-output-\(project.id).mp4")
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: output, to: copy)
            let result = "EXPORTED project=\(project.id) duration=\(duration) size=\(Int(size.width))x\(Int(size.height)) fps=\(rate) audioTracks=\(audio) playerStatus=\(model.player.currentItem?.status.rawValue ?? -99) playerError=\(model.player.currentItem?.error?.localizedDescription ?? "none") firstPlayback=\(firstBoundaryPlayback) firstRate=\(firstPlaybackRate) firstControlStatus=\(firstControlStatus) imagePlayback=\(imageBoundaryPlayback) imageRate=\(imagePlaybackRate) imageControlStatus=\(imageControlStatus) playbackAcrossVideoBoundary=\(firstBoundaryPlayback > 0.82) playbackAcrossImageBoundary=\(imageBoundaryPlayback > 1.68) exportSeconds=\(exportSeconds) frames=\(framePaths.joined(separator: ",")) output=\(copy.path)"
            try result.write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: report, atomically: true, encoding: .utf8) }
    }

    static func angleTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("angle-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.trimStart = 0; project.trimEnd = min(0.6, project.sourceDuration)
        var lines: [String] = []
        for angle in [45.0, -90.0] {
            project.rotationQuarterTurns = 0
            project.rotationDegrees = angle
            do {
                let saved = try JSONDecoder().decode(VideoProject.self, from: JSONEncoder().encode(project))
                guard saved.rotationDegrees == angle else { throw NSError(domain: "VizAngleTest", code: 1) }
                let model = EditorModel(project: project)
                await model.export(size: 720, fps: 30)
                guard let url = model.exportURL else { throw NSError(domain: "VizAngleTest", code: 2, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
                let asset = AVURLAsset(url: url)
                guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw NSError(domain: "VizAngleTest", code: 3) }
                let size = try await track.load(.naturalSize)
                let duration = try await asset.load(.duration).seconds
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.requestedTimeToleranceBefore = .zero
                generator.requestedTimeToleranceAfter = .zero
                let image = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.2, preferredTimescale: 600))
                let frameURL = ProjectStore.root.appendingPathComponent("angle-frame-\(Int(angle))-\(id).png")
                guard let png = UIImage(cgImage: image).pngData() else { throw NSError(domain: "VizAngleTest", code: 4) }
                try png.write(to: frameURL)
                let copy = ProjectStore.root.appendingPathComponent("angle-\(Int(angle))-\(id).mp4")
                try? FileManager.default.removeItem(at: copy); try FileManager.default.copyItem(at: url, to: copy)
                lines.append("\(angle) dimensions=\(Int(size.width))x\(Int(size.height)) frame=\(image.width)x\(image.height) duration=\(duration) persistence=true")
            } catch { lines.append("\(angle) FAIL \(error.localizedDescription)") }
            try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
        }
    }

    static func ownedGIFTest(id: String, keepProject: Bool = false) async {
        let report = ProjectStore.root.appendingPathComponent("owned-gif-\(id).txt")
        guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL source project missing".write(to: report, atomically: true, encoding: .utf8); return
        }
        var testProject: VideoProject?
        do {
            let gif = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(gif, "com.compuserve.gif" as CFString, 2, nil) else { throw AnimatedGIFError.invalid }
            CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            for (color, delay) in [(UIColor.red, 0.2), (UIColor.blue, 0.6)] {
                guard let context = CGContext(data: nil, width: 80, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw AnimatedGIFError.invalid }
                context.clear(CGRect(x: 0, y: 0, width: 80, height: 80))
                context.setFillColor(color.cgColor); context.fillEllipse(in: CGRect(x: 18, y: 18, width: 44, height: 44))
                guard let image = context.makeImage() else { throw AnimatedGIFError.invalid }
                CGImageDestinationAddImage(destination, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
            }
            guard CGImageDestinationFinalize(destination) else { throw AnimatedGIFError.invalid }
            let decodeStarted = CFAbsoluteTimeGetCurrent()
            let sequence = try AnimatedGIF(data: gif as Data)
            let decodeMilliseconds = (CFAbsoluteTimeGetCurrent() - decodeStarted) * 1000
            guard sequence.frameCount == 2, abs(sequence.duration - 0.8) < 0.05 else { throw AnimatedGIFError.invalid }
            var project = try await ProjectStore.importVideo(ProjectStore.mediaURL(for: source), duration: source.sourceDuration)
            testProject = project
            project.trimStart = 0; project.trimEnd = min(1.5, source.sourceDuration)
            let model = EditorModel(project: project)
            await model.addOwnedGIF(data: gif as Data, name: "Original test GIF")
            guard model.errorMessage == nil, model.project.stickerLayers.count == 1 else { throw AnimatedGIFError.invalid }
            model.change { $0.stickerLayers[0].start = 0.2; $0.stickerLayers[0].end = 1.2 }
            guard ProjectStore.load().first(where: { $0.id == project.id })?.stickerLayers.count == 1 else { throw AnimatedGIFError.invalid }
            let exportStarted = CFAbsoluteTimeGetCurrent()
            await model.export(size: 720, fps: 30)
            let exportSeconds = CFAbsoluteTimeGetCurrent() - exportStarted
            guard let url = model.exportURL else { throw NSError(domain: "VizOwnedGIFTest", code: 1, userInfo: [NSLocalizedDescriptionKey: model.errorMessage ?? "export failed"]) }
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            var samples: [String] = []
            var colors: [[UInt8]] = []
            for time in [0.1, 0.3, 0.45, 0.7, 1.3] {
                let image = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: time, preferredTimescale: 600))
                let x = image.width / 2, y = image.height / 2
                let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.interpolationQuality = .low
                context.draw(image, in: CGRect(x: -x, y: -y, width: image.width, height: image.height))
                let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
                let rgb = [bytes[0], bytes[1], bytes[2]]
                colors.append(rgb)
                samples.append("\(time):\(rgb.map(String.init).joined(separator: ","))")
            }
            let redFrame = colors[1][0] > 220 && colors[1][2] < 40
            let blueFrame = [colors[2], colors[3]].allSatisfy { $0[2] > 220 && $0[0] < 40 }
            let hiddenBefore = colors[0][0] < 220 && colors[0][2] < 220
            let hiddenAfter = colors[4][0] < 220 && colors[4][2] < 220
            let passed = redFrame && blueFrame && hiddenBefore && hiddenAfter
            let copy = ProjectStore.root.appendingPathComponent("owned-gif-output-\(id).mp4")
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: url, to: copy)
            try ("\(passed ? "PASS" : "FAIL") decoded=2 persistence=1 visibility=\(hiddenBefore && hiddenAfter) animation=\(redFrame && blueFrame) projectID=\(project.id.uuidString) decodeMs=\(decodeMilliseconds) exportSeconds=\(exportSeconds) output=\(copy.path) pixels=" + samples.joined(separator: " "))
                .write(to: report, atomically: true, encoding: .utf8)
        } catch {
            try? "FAIL \(error)".write(to: report, atomically: true, encoding: .utf8)
        }
        if let testProject, !keepProject { try? ProjectStore.delete(testProject) }
    }

    static func persistenceTest(id: String) {
        let report = ProjectStore.root.appendingPathComponent("persistence-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.id = UUID()
        project.speed = 0.75
        project.rotationQuarterTurns = 3
        project.sourceVolume = 0.35
        project.sourceMuted = true
        project.sourceFadeIn = 0.5
        project.sourceFadeOut = 0.75
        if !project.audioLayers.isEmpty { project.audioLayers[0].volume = 0.27 }
        do {
            try ProjectStore.save(project)
            let restored = ProjectStore.load().first { $0.id == project.id }
            let passed = restored?.speed == 0.75 && restored?.rotationQuarterTurns == 3 &&
                restored?.sourceVolume == 0.35 && restored?.sourceMuted == true &&
                restored?.sourceFadeIn == 0.5 && restored?.sourceFadeOut == 0.75 &&
                (project.audioLayers.isEmpty || restored?.audioLayers.first?.volume == 0.27)
            try (passed ? "PASS model save/load speed rotation audio" : "FAIL model save/load")
                .write(to: report, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error)".write(to: report, atomically: true, encoding: .utf8) }
        try? ProjectStore.delete(project)
    }

    static func additionalLUTExportTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("lut-export-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.trimStart = 0; project.trimEnd = min(0.35, project.sourceDuration)
        project.intensity = 1; project.adjustments = Adjustments()
        let context = CIContext()
        var lines: [String] = []
        for name in ["Original", "Ancient Town", "Cenchrus", "Green Hill", "HDF", "Monolism"] {
            project.filter = name
            let model = EditorModel(project: project)
            await model.export(size: 720, fps: 24)
            guard let url = model.exportURL else { lines.append("\(name) FAIL \(model.errorMessage ?? "unknown")"); continue }
            do {
                let asset = AVURLAsset(url: url)
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                let frame = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.1, preferredTimescale: 600))
                let image = CIImage(cgImage: frame)
                let average = image.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: image.extent)])
                var pixel = [UInt8](repeating: 0, count: 4)
                context.render(average, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                               format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
                lines.append("\(name) RGB=\(pixel.prefix(3).map(String.init).joined(separator: ","))")
            } catch { lines.append("\(name) INSPECT FAIL \(error)") }
            try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
        }
    }

    static func highExportTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("high-export-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.trimStart = 0; project.trimEnd = min(0.5, project.sourceDuration)
        var lines: [String] = []
        for (size, requestedFPS) in [(1080, 60), (1440, 60), (2160, 30)] {
            let model = EditorModel(project: project)
            await model.export(size: size, fps: requestedFPS)
            guard let url = model.exportURL else { lines.append("\(size) FAIL \(model.errorMessage ?? "unknown")"); continue }
            do {
                let asset = AVURLAsset(url: url)
                let track = try await asset.loadTracks(withMediaType: .video).first!
                let dimensions = try await track.load(.naturalSize)
                let fps = try await track.load(.nominalFrameRate)
                let duration = try await asset.load(.duration).seconds
                let audio = try await asset.loadTracks(withMediaType: .audio).count
                lines.append("\(size) dimensions=\(dimensions) fps=\(fps) duration=\(duration) audio=\(audio)")
            } catch { lines.append("\(size) INSPECT FAIL \(error)") }
            try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
        }
    }

    static func audioMixTest(id: String) async {
        let report = ProjectStore.root.appendingPathComponent("audio-mix-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }), project.audioLayers.count >= 2 else { return }
        project.trimStart = 0; project.trimEnd = min(1, project.sourceDuration)
        project.sourceMuted = true
        for index in project.audioLayers.indices {
            project.audioLayers[index].start = 0
            project.audioLayers[index].duration = index == 0 ? 1 : 0.2
            project.audioLayers[index].muted = false
        }
        var lines: [String] = []
        for gains in [(0.2, 0.8), (0.8, 0.2)] {
            project.audioLayers[0].volume = gains.0; project.audioLayers[1].volume = gains.1
            let model = EditorModel(project: project)
            await model.export(size: 720, fps: 30)
            guard let url = model.exportURL else { lines.append("FAIL \(model.errorMessage ?? "unknown")"); continue }
            do {
                let asset = AVURLAsset(url: url)
                let track = try await asset.loadTracks(withMediaType: .audio).first!
                let reader = try AVAssetReader(asset: asset)
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM,
                    AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false])
                reader.add(output); reader.startReading()
                var bytes = Data()
                while let sample = output.copyNextSampleBuffer() {
                    guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
                    let length = CMBlockBufferGetDataLength(block)
                    var chunk = Data(count: length)
                    let copied = chunk.withUnsafeMutableBytes { buffer in
                        CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: buffer.baseAddress!)
                    }
                    if copied == noErr { bytes.append(chunk) }
                }
                let digest = SHA256.hash(data: bytes).prefix(8).map { String(format: "%02x", $0) }.joined()
                lines.append("gains=\(gains) pcmBytes=\(bytes.count) sha256prefix=\(digest) reader=\(reader.status.rawValue)")
            } catch { lines.append("INSPECT FAIL \(error)") }
            try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
        }
    }

    static func fontTest() {
        let url = ProjectStore.root.appendingPathComponent("font-viz21.txt")
        let samples = ["Ắ", "Đ", "ư", "こんにちは", "한국어", "你好"]
        let lines = FontLibrary.choices.map { item in
            let registered = UIFont(name: item.postScript, size: 23) != nil
            let resolved = samples.map { sample -> Bool in
                let fallback = FontLibrary.fallback(for: sample, selected: item.id, size: 23)
                return FontLibrary.hasGlyphs(fallback ?? FontLibrary.font(for: item.id, size: 23), for: sample)
            }
            return "\(item.id) \(item.name) registered=\(registered) glyphs=\(resolved)"
        }
        try? lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    static func resolutionTest(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("resolution-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.trimStart = 0; project.trimEnd = min(1, project.sourceDuration)
        let model = EditorModel(project: project)
        var lines: [String] = []
        for size in [720, 1080, 1440] {
            await model.export(size: size, fps: 30)
            guard let url = model.exportURL else { lines.append("\(size) FAIL \(model.errorMessage ?? "unknown")"); continue }
            do {
                let asset = AVURLAsset(url: url)
                let track = try await asset.loadTracks(withMediaType: .video).first!
                let dimensions = try await track.load(.naturalSize)
                let duration = try await asset.load(.duration).seconds
                let fps = try await track.load(.nominalFrameRate)
                lines.append("\(size) dimensions=\(dimensions) duration=\(duration) fps=\(fps)")
                let copy = ProjectStore.root.appendingPathComponent("resolution-\(size)-\(id).mp4")
                try? FileManager.default.removeItem(at: copy); try FileManager.default.copyItem(at: url, to: copy)
            } catch { lines.append("\(size) INSPECT FAIL \(error)") }
            try? lines.joined(separator: "\n").write(to: reportURL, atomically: true, encoding: .utf8)
        }
    }

    static func motionTest(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("motion-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL missing project".write(to: reportURL, atomically: true, encoding: .utf8); return
        }
        project.trimStart = 0
        project.trimEnd = min(3, project.sourceDuration)
        project.speed = 2
        project.rotationQuarterTurns = 1
        project.sourceVolume = 0.5
        let model = EditorModel(project: project)
        await model.export(size: 720, fps: 24)
        guard let output = model.exportURL else {
            try? "FAIL export \(model.errorMessage ?? "unknown")".write(to: reportURL, atomically: true, encoding: .utf8); return
        }
        do {
            let result = AVURLAsset(url: output)
            let duration = try await result.load(.duration).seconds
            let tracks = try await result.loadTracks(withMediaType: .video)
            guard let video = tracks.first else { throw AudioEngineError.missingVideo }
            let natural = try await video.load(.naturalSize)
            let transform = try await video.load(.preferredTransform)
            let displayed = natural.applying(transform)
            let audioCount = try await result.loadTracks(withMediaType: .audio).count
            let frameRate = try await video.load(.nominalFrameRate)
            let destination = ProjectStore.root.appendingPathComponent("motion-\(id).mp4")
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: output, to: destination)
            let line = "duration=\(duration) expected=\(project.playbackDuration) displayed=\(abs(displayed.width))x\(abs(displayed.height)) fps=\(frameRate) audioTracks=\(audioCount) file=\(destination.path)"
            try line.write(to: reportURL, atomically: true, encoding: .utf8)
        } catch {
            try? "FAIL inspect \(error)".write(to: reportURL, atomically: true, encoding: .utf8)
        }
    }

    static func validateProject(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("validation-\(id).txt")
        var lines: [String] = []
        func record(_ line: String) {
            lines.append(line)
            try? lines.joined(separator: "\n").write(to: reportURL, atomically: true, encoding: .utf8)
        }
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            record("FAIL project missing"); return
        }
        let url = ProjectStore.mediaURL(for: project)
        record("START mediaExists=\(FileManager.default.fileExists(atPath: url.path))")
        let context = CIContext()
        let input = CIImage(color: CIColor(red: 0.72, green: 0.38, blue: 0.24)).cropped(to: CGRect(x: 0, y: 0, width: 4, height: 4))
        func pixels(_ image: CIImage) -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: 4 * 4 * 4)
            context.render(image, toBitmap: &bytes, rowBytes: 16, bounds: input.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
            return bytes
        }
        let baseline = pixels(input)
        project.adjustments = Adjustments()
        for filter in FilterEngine.names.dropFirst() {
            project.filter = filter; project.intensity = 1
            let changed = pixels(FilterEngine.apply(input, project: project)) != baseline
            project.intensity = 0
            let zeroIsOriginal = pixels(FilterEngine.apply(input, project: project)) == baseline
            record("LUT \(filter) changed=\(changed) zeroIsOriginal=\(zeroIsOriginal)")
        }
        project.filter = "Saigon Chrome"; project.intensity = 0.5
        project.adjustments.brightness = 1
        record("ADJUST changed=\(pixels(FilterEngine.apply(input, project: project)) != baseline)")
        project.trimStart = 0
        project.trimEnd = min(1.2, project.sourceDuration)
        let model = EditorModel(project: project)
        for size in [720, 1080] {
            let began = Date()
            await model.export(size: size)
            if let output = model.exportURL {
                do {
                    let asset = AVURLAsset(url: output)
                    let duration = try await asset.load(.duration).seconds
                    let video = try await asset.loadTracks(withMediaType: .video)
                    let audio = try await asset.loadTracks(withMediaType: .audio)
                    let dimensions = try await video.first?.load(.naturalSize)
                    record("EXPORT \(size) PASS seconds=\(Date().timeIntervalSince(began)) duration=\(duration) dimensions=\(String(describing: dimensions)) audio=\(audio.count) path=\(output.path)")
                } catch { record("EXPORT \(size) INSPECT_FAIL \(error)") }
            } else { record("EXPORT \(size) FAIL seconds=\(Date().timeIntervalSince(began)) error=\(model.errorMessage ?? "none")") }
        }
        record("DONE")
    }
    static func cancelTest(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("cancel-\(id).txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        project.trimStart = 0
        project.trimEnd = project.sourceDuration
        let tmp = FileManager.default.temporaryDirectory
        func exports() -> Set<String> {
            Set(((try? FileManager.default.contentsOfDirectory(atPath: tmp.path)) ?? []).filter { $0.hasPrefix("Viz-") && $0.hasSuffix(".mp4") })
        }
        let before = exports()
        let model = EditorModel(project: project)
        let began = Date()
        let job = Task { await model.export(size: 1080) }
        try? await Task.sleep(for: .milliseconds(500))
        let wasExporting = model.isExporting
        let progress = model.exportProgress
        model.cancelExport()
        await job.value
        let newFiles = exports().subtracting(before)
        let report = "wasExporting=\(wasExporting) progress=\(progress) seconds=\(Date().timeIntervalSince(began)) hasOutput=\(model.exportURL != nil) partialFiles=\(newFiles.count)"
        try? report.write(to: reportURL, atomically: true, encoding: .utf8)
    }

    static func assetTest() async {
        let reportURL = ProjectStore.root.appendingPathComponent("asset-validation.txt")
        var lines: [String] = []
        for name in ["hearts", "emoji", "celebration", "arrows", "sparkles", "travel", "nature", "social", "decorative"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json") ?? Bundle.main.url(forResource: name, withExtension: "lottie"),
                  let data = try? Data(contentsOf: url) else { lines.append("STICKER \(name) FAIL missing"); continue }
            let animation = DotLottieAnimation(lottieData: data, config: AnimationConfig(autoplay: false, width: 128, height: 128))
            animation.setFrame(frame: 0)
            let first = animation.frameImage().flatMap { UIImage(cgImage: $0).pngData() }
            animation.setFrame(frame: min(15, animation.totalFrames() - 1))
            let second = animation.frameImage().flatMap { UIImage(cgImage: $0).pngData() }
            lines.append("STICKER \(name) frames=\(animation.totalFrames()) rendered=\(first != nil && second != nil) animated=\(first != second)")
        }
        for prefix in ["music_", "sfx_"] {
            let urls = (try? FileManager.default.contentsOfDirectory(at: Bundle.main.bundleURL, includingPropertiesForKeys: nil)) ?? []
            let files = urls.filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "wav" }
            let playable = files.filter { ((try? AVAudioPlayer(contentsOf: $0).duration) ?? 0) > 0 }
            lines.append("AUDIO \(prefix) count=\(files.count) playable=\(playable.count)")
        }
        let testProject = VideoProject(title: "Static sticker check", mediaFilename: "none", trimEnd: 2, sourceDuration: 2)
        let testFolder = ProjectStore.root.appendingPathComponent(testProject.id.uuidString)
        do {
            try FileManager.default.createDirectory(at: testFolder, withIntermediateDirectories: true)
            let image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { context in
                UIColor.systemPink.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
            }
            try image.pngData()?.write(to: testFolder.appendingPathComponent("sample.png"))
            var project = testProject
            project.stickerLayers = [StickerLayer(name: "Sample", filename: "sample.png", start: 0, end: 2)]
            let input = CIImage(color: .black).cropped(to: CGRect(x: 0, y: 0, width: 100, height: 100))
            let output = StickerRenderer(project: project).draw(over: input, at: 1)
            let changed = CIContext().createCGImage(output, from: output.extent).flatMap { UIImage(cgImage: $0).pngData() } !=
                CIContext().createCGImage(input, from: input.extent).flatMap { UIImage(cgImage: $0).pngData() }
            lines.append("STATIC PNG composited=\(changed)")
        } catch { lines.append("STATIC PNG FAIL \(error.localizedDescription)") }
        try? FileManager.default.removeItem(at: testFolder)
        try? lines.joined(separator: "\n").write(to: reportURL, atomically: true, encoding: .utf8)
    }

    static func textTest(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("text-validation.txt")
        guard let sourceProject = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL source project missing".write(to: reportURL, atomically: true, encoding: .utf8); return
        }
        var project = sourceProject
        project.id = UUID(); project.title = "Text QA"; project.lastEditedAt = .now
        project.trimStart = 0; project.trimEnd = min(3, sourceProject.sourceDuration)
        project.filter = "Original"; project.adjustments = Adjustments()
        project.stickerLayers = []; project.audioLayers = []
        project.textLayers = [TextLayer(text: "Xin chào Việt Nam\nこんにちは 한국어 你好", fontChoice: 0,
                                        fontSize: 70, color: "#FF2666", animation: .fade,
                                        start: 0, end: project.trimEnd)]
        let media = ProjectStore.mediaURL(for: project)
        do {
            try FileManager.default.createDirectory(at: media.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.linkItem(at: ProjectStore.mediaURL(for: sourceProject), to: media)
            try ProjectStore.save(project)
            let input = CIImage(color: .black).cropped(to: CGRect(x: 0, y: 0, width: 1080, height: 1920))
            let renderer = TextRenderer(layers: project.textLayers)
            let startFrame = renderer.draw(over: input, at: 0.01)
            let middleFrame = renderer.draw(over: input, at: 0.7)
            let context = CIContext()
            let startImage = context.createCGImage(startFrame, from: startFrame.extent)
            let middleImage = context.createCGImage(middleFrame, from: middleFrame.extent)
            let changed = startImage.flatMap { UIImage(cgImage: $0).pngData() } != middleImage.flatMap { UIImage(cgImage: $0).pngData() }
            let model = EditorModel(project: project)
            await model.export(size: 720)
            guard let output = model.exportURL else {
                try "FAIL rasterChanged=\(changed) export=\(model.errorMessage ?? "unknown")".write(to: reportURL, atomically: true, encoding: .utf8)
                return
            }
            let asset = AVURLAsset(url: output)
            let duration = try await asset.load(.duration).seconds
            let video = try await asset.loadTracks(withMediaType: .video)
            let audio = try await asset.loadTracks(withMediaType: .audio)
            let report = "PASS project=\(project.id.uuidString) fonts=\(FontLibrary.choices.count) rasterChanged=\(changed) export=\(output.path) duration=\(duration) video=\(video.count) audio=\(audio.count)"
            try report.write(to: reportURL, atomically: true, encoding: .utf8)
        } catch {
            try? "FAIL \(error.localizedDescription)".write(to: reportURL, atomically: true, encoding: .utf8)
        }
    }

    static func overlayTest(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("overlay-validation.txt")
        guard let source = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL source project missing".write(to: reportURL, atomically: true, encoding: .utf8); return
        }
        var project = source
        project.id = UUID(); project.title = "Overlay QA"; project.lastEditedAt = .now
        project.trimStart = 0; project.trimEnd = min(2.2, source.sourceDuration)
        project.filter = "Original"; project.adjustments = Adjustments()
        project.stickerLayers = []; project.audioLayers = []; project.textLayers = []
        project.imageOverlays = [ImageOverlayLayer(filename: "test-overlay.png", start: 0.25, end: 1.4)]
        do {
            let media = ProjectStore.mediaURL(for: project)
            try FileManager.default.createDirectory(at: media.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.linkItem(at: ProjectStore.mediaURL(for: source), to: media)
            let image = UIGraphicsImageRenderer(size: CGSize(width: 160, height: 160), format: UIGraphicsImageRendererFormat())
                .image { context in
                    UIColor.red.setFill()
                    context.fill(CGRect(x: 40, y: 40, width: 80, height: 80))
                }
            try image.pngData()!.write(to: ProjectStore.audioURL(for: project, filename: "test-overlay.png"))
            try ProjectStore.save(project)
            let reopened = ProjectStore.load().first(where: { $0.id == project.id })?.imageOverlays.count == 1
            let model = EditorModel(project: project)
            await model.export(size: 720)
            guard let output = model.exportURL else {
                try "FAIL reopen=\(reopened) export=\(model.errorMessage ?? "unknown")".write(to: reportURL, atomically: true, encoding: .utf8); return
            }
            let asset = AVURLAsset(url: output)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
            let context = CIContext()
            func centerRed(_ second: Double) async -> Int {
                guard let cg = try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: second, preferredTimescale: 600)) else { return -1 }
                let image = CIImage(cgImage: cg)
                let bounds = image.extent
                let point = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
                var pixel = [UInt8](repeating: 0, count: 4)
                context.render(image, toBitmap: &pixel, rowBytes: 4, bounds: point,
                               format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
                return Int(pixel[0]) - Int(pixel[1])
            }
            let before = await centerRed(0.1), during = await centerRed(0.7), after = await centerRed(1.8)
            let duration = try await asset.load(.duration).seconds
            let audio = try await asset.loadTracks(withMediaType: .audio)
            let passed = reopened && during > before + 60 && during > after + 60 && audio.count == 1
            let report = "\(passed ? "PASS" : "FAIL") project=\(project.id.uuidString) reopen=\(reopened) redDelta=\(before),\(during),\(after) duration=\(duration) audio=\(audio.count) export=\(output.path)"
            try report.write(to: reportURL, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: reportURL, atomically: true, encoding: .utf8) }
    }

    static func exportMatrix(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("export-matrix.txt")
        guard var project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else {
            try? "FAIL source project missing".write(to: reportURL, atomically: true, encoding: .utf8); return
        }
        project.trimStart = 0; project.trimEnd = min(0.8, project.sourceDuration)
        project.filter = "Original"; project.adjustments = Adjustments()
        project.imageOverlays = []; project.textLayers = []; project.stickerLayers = []; project.audioLayers = []
        var lines: [String] = []
        for (size, fps) in [(1080, 24), (1080, 30), (1080, 60), (2160, 30)] {
            let model = EditorModel(project: project)
            let began = Date()
            await model.export(size: size, fps: fps)
            guard let url = model.exportURL else {
                lines.append("FAIL size=\(size) fps=\(fps) error=\(model.errorMessage ?? "unknown")")
                try? lines.joined(separator: "\n").write(to: reportURL, atomically: true, encoding: .utf8)
                continue
            }
            do {
                let asset = AVURLAsset(url: url)
                let track = try await asset.loadTracks(withMediaType: .video).first!
                let dimensions = try await track.load(.naturalSize)
                let nominal = try await track.load(.nominalFrameRate)
                let audio = try await asset.loadTracks(withMediaType: .audio)
                let duration = try await asset.load(.duration).seconds
                let format = try await track.load(.formatDescriptions).first
                let codec = format.map { CMFormatDescriptionGetMediaSubType($0) } ?? 0
                let reader = try AVAssetReader(asset: asset)
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
                reader.add(output)
                reader.startReading()
                var samples = 0
                var firstPTS = Double.infinity
                var lastPTS = -Double.infinity
                var inRange = 0
                while let sample = output.copyNextSampleBuffer() {
                    samples += 1
                    let pts = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                    if pts.isFinite {
                        firstPTS = min(firstPTS, pts); lastPTS = max(lastPTS, pts)
                        if pts >= 0 && pts < duration { inRange += 1 }
                    }
                    CMSampleBufferInvalidate(sample)
                }
                let line = "PASS size=\(size) fps=\(fps) dimensions=\(Int(dimensions.width))x\(Int(dimensions.height)) nominal=\(nominal) samples=\(samples) inRange=\(inRange) pts=\(firstPTS)...\(lastPTS) duration=\(duration) audio=\(audio.count) codec=\(codec) seconds=\(Date().timeIntervalSince(began)) path=\(url.path)"
                lines.append(line)
                if size != 2160 { try? FileManager.default.removeItem(at: url) }
            } catch { lines.append("FAIL size=\(size) fps=\(fps) inspect=\(error.localizedDescription)") }
            try? lines.joined(separator: "\n").write(to: reportURL, atomically: true, encoding: .utf8)
        }
    }

    static func filterBenchmark(id: String) async {
        let reportURL = ProjectStore.root.appendingPathComponent("filter-benchmark.txt")
        guard let project = ProjectStore.load().first(where: { $0.id.uuidString == id }) else { return }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: ProjectStore.mediaURL(for: project)))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 180, height: 180)
        do {
            let cg = try await VideoFrameGenerator.image(generator, at: CMTime(seconds: 0.5, preferredTimescale: 600))
            let source = UIImage(cgImage: cg).jpegData(compressionQuality: 0.9)!
            let began = Date()
            var encoded = 0
            for _ in 0..<5 {
                for name in FilterEngine.names.dropFirst() {
                    var sample = project; sample.filter = name; sample.intensity = 1
                    if FilterEngine.thumbnail(data: source, project: sample) != nil {
                        encoded += 1
                    }
                }
            }
            let report = "encoded=\(encoded) seconds=\(Date().timeIntervalSince(began)) source=\(cg.width)x\(cg.height)"
            try report.write(to: reportURL, atomically: true, encoding: .utf8)
        } catch { try? "FAIL \(error.localizedDescription)".write(to: reportURL, atomically: true, encoding: .utf8) }
    }

}
#endif
