public protocol TempoAnalyzing: Sendable {
    func analyze(_ window: AudioWindow) -> TempoEstimate?
}
