import Foundation

/// Thread-safe candidate rotation engine supporting `.sequential`, `.random` (non-repeating),
/// and `.weighted` strategies.
internal final class AdRotationEngine: @unchecked Sendable {
    private let lock = NSLock()
    private var sequentialCursor: Int = 0
    private var lastSelectedId: String?
    private let randomInt: (Int) -> Int
    private let randomInt64: (Int64) -> Int64

    init(
        randomInt: @escaping (Int) -> Int = { Int.random(in: 0..<$0) },
        randomInt64: @escaping (Int64) -> Int64 = { Int64.random(in: 0..<$0) }
    ) {
        self.randomInt = randomInt
        self.randomInt64 = randomInt64
    }

    func selectNext(
        items: [UrlAdItem],
        strategy: RotationStrategy,
        excludeIds: Set<String> = []
    ) -> UrlAdItem? {
        lock.lock()
        defer { lock.unlock() }

        guard !items.isEmpty else { return nil }

        let selected: UrlAdItem?
        switch strategy {
        case .sequential:
            selected = selectSequential(items: items, excludeIds: excludeIds)
        case .random:
            selected = selectRandom(items: items, excludeIds: excludeIds)
        case .weighted:
            selected = selectWeighted(items: items, excludeIds: excludeIds)
        }

        if let selected {
            lastSelectedId = selected.id
        }
        return selected
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        sequentialCursor = 0
        lastSelectedId = nil
    }

    private func selectSequential(items: [UrlAdItem], excludeIds: Set<String>) -> UrlAdItem? {
        let size = items.count
        let start = ((sequentialCursor % size) + size) % size
        for offset in 0..<size {
            let index = (start + offset) % size
            let candidate = items[index]
            if !excludeIds.contains(candidate.id) {
                sequentialCursor = (index + 1) % size
                return candidate
            }
        }
        return nil
    }

    private func selectRandom(items: [UrlAdItem], excludeIds: Set<String>) -> UrlAdItem? {
        let eligible = items.filter { !excludeIds.contains($0.id) }
        guard !eligible.isEmpty else { return nil }
        if eligible.count == 1 { return eligible[0] }

        let nonRepeating = eligible.filter { $0.id != lastSelectedId }
        let pool = nonRepeating.isEmpty ? eligible : nonRepeating
        return pool[randomInt(pool.count)]
    }

    private func selectWeighted(items: [UrlAdItem], excludeIds: Set<String>) -> UrlAdItem? {
        let eligible = items.filter { !excludeIds.contains($0.id) }
        guard !eligible.isEmpty else { return nil }
        if eligible.count == 1 { return eligible[0] }

        var totalWeight: Int64 = 0
        for item in eligible {
            totalWeight += Int64(max(1, item.weight))
        }
        guard totalWeight > 0 else { return eligible[0] }

        let target = randomInt64(totalWeight)
        var cumulative: Int64 = 0
        for item in eligible {
            cumulative += Int64(max(1, item.weight))
            if cumulative > target {
                return item
            }
        }
        return eligible.last
    }
}
