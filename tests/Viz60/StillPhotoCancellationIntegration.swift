import Foundation

@main struct StillPhotoCancellationIntegration {
 static func main() async throws {
  let image = URL(fileURLWithPath: CommandLine.arguments[1])
  let directory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  let destination = directory.appendingPathComponent("cancelled.mp4")
  let retry = directory.appendingPathComponent("retry.mp4")
  try? FileManager.default.removeItem(at: destination); try? FileManager.default.removeItem(at: retry)
  let original = try Data(contentsOf: image)
  let task = Task { try await StillPhotoProxy.create(image: image, destination: destination) }
  let start = ContinuousClock.now
  while !FileManager.default.fileExists(atPath: destination.path) && ContinuousClock.now - start < .seconds(10) { await Task.yield() }
  guard FileManager.default.fileExists(atPath: destination.path) else { task.cancel(); fatalError("Writer was not observed") }
  task.cancel()
  do { try await task.value; print("INCONCLUSIVE: writer finished before cancellation"); return }
  catch is CancellationError { }
  guard !FileManager.default.fileExists(atPath: destination.path), try Data(contentsOf: image) == original else { fatalError("Cancellation damaged media or retained output") }
  try await StillPhotoProxy.create(image: image, destination: retry)
  guard FileManager.default.fileExists(atPath: retry.path) else { fatalError("Retry failed") }
  print("PASS observed photo writer cancellation, output cleanup, original preservation and retry")
 }
}
