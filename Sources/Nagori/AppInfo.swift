struct AppInfo: Decodable {
  let identifier: String
  let executable: String
  let packageType: String

  private enum CodingKeys: String, CodingKey {
    case identifier = "CFBundleIdentifier"
    case executable = "CFBundleExecutable"
    case packageType = "CFBundlePackageType"
  }
}
