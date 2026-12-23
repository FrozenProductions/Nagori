import Foundation

struct Item: Identifiable, Sendable {
  let url: URL
  let category: String
  let identity: String
  var id: URL { url }

  init?(_ url: URL, category: String) {
    let path = url.standardizedFileURL
    guard path.resolvingSymlinksInPath().path == path.path,
      let info = try? FileManager.default.attributesOfItem(atPath: path.path),
      let device = info[.systemNumber] as? NSNumber,
      let inode = info[.systemFileNumber] as? NSNumber,
      let kind = info[.type] as? FileAttributeType,
      kind == .typeDirectory || kind == .typeRegular
    else { return nil }
    self.url = path
    self.category = category
    identity = "\(device):\(inode)"
  }

  @concurrent func measure() async throws -> Int64? {
    let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .fileSizeKey]
    let values = try url.resourceValues(forKeys: keys)
    guard values.isDirectory == true else { return values.fileSize.map(Int64.init) }
    var incomplete = false
    guard
      let files = FileManager.default.enumerator(
        at: url, includingPropertiesForKeys: Array(keys),
        errorHandler: { _, _ in
          incomplete = true
          return false
        }
      )
    else { return nil }
    var total: Int64 = 0
    while let file = files.nextObject() as? URL {
      try Task.checkCancellation()
      let entry = try file.resourceValues(forKeys: keys)
      if entry.isRegularFile == true, let size = entry.fileSize { total += Int64(size) }
    }
    return incomplete ? nil : total
  }
}
