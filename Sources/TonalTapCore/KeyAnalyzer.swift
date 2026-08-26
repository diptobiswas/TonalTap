public enum CamelotNotation {
    private static let major = ["8B", "3B", "10B", "5B", "12B", "7B", "2B", "9B", "4B", "11B", "6B", "1B"]
    private static let minor = ["5A", "12A", "7A", "2A", "9A", "4A", "11A", "6A", "1A", "8A", "3A", "10A"]

    public static func value(for pitchClass: PitchClass, mode: MusicalMode) -> String {
        (mode == .major ? major : minor)[pitchClass.rawValue]
    }
}
