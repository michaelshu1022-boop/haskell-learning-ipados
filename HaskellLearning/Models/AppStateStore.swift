import Foundation
import Observation
import SwiftUI

// MARK: - App Navigation Modes

public enum AppMode: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case reader
    case reduction
    case typeclass
    case patterns
    case flashcards
    case hackage

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .reader: return "精读"
        case .reduction: return "归约步进"
        case .typeclass: return "类型类图谱"
        case .patterns: return "实战模式"
        case .flashcards: return "概念卡片"
        case .hackage: return "Hackage 速查"
        }
    }

    public var shortTitle: String {
        switch self {
        case .reader: return "精读"
        case .reduction: return "归约"
        case .typeclass: return "图谱"
        case .patterns: return "模式"
        case .flashcards: return "卡片"
        case .hackage: return "速查"
        }
    }

    public var subtitle: String {
        switch self {
        case .reader: return "16 章现代 Haskell 交互式中文专著"
        case .reduction: return "Call-by-Need 等式规约与 Thunk 追踪"
        case .typeclass: return "代数层级图谱与 Typed Holes 推导"
        case .patterns: return "生产级纯函数式架构与反模式对比"
        case .flashcards: return "间隔复习与核心类型签名记忆卡"
        case .hackage: return "base 核心签名与 Hackage 包索引"
        }
    }

    public var icon: String {
        switch self {
        case .reader: return "book.closed"
        case .reduction: return "arrow.triangle.branch"
        case .typeclass: return "point.3.connected.trianglepath.dotted"
        case .patterns: return "square.stack.3d.up"
        case .flashcards: return "rectangle.on.rectangle.angled"
        case .hackage: return "books.vertical"
        }
    }

    public var systemImage: String { icon }

    public var shortcutDigit: KeyEquivalent {
        switch self {
        case .reader: return "1"
        case .reduction: return "2"
        case .typeclass: return "3"
        case .patterns: return "4"
        case .flashcards: return "5"
        case .hackage: return "6"
        }
    }
}

// MARK: - App State Store

@MainActor
@Observable
public final class AppStateStore {
    // MARK: Persistence Keys
    private enum StorageKey {
        static let readerTheme = "haskell.readerTheme"
        static let completedChapters = "haskell.completedChapterIds"
        static let bookmarkedChapters = "haskell.bookmarkedChapterIds"
        static let chapterNotes = "haskell.chapterNotes"
        static let flashcardMastery = "haskell.flashcardMastery"
        static let quizAnswers = "haskell.quizAnswers"
        static let studiedPatterns = "haskell.studiedPatternIds"
        static let solvedHoles = "haskell.solvedHoleIds"
        static let activeChapterId = "haskell.activeChapterId"
    }

    private let defaults: UserDefaults
    private var celebrationDismissTask: Task<Void, Never>?

    public static let minChapterId: Int = 0
    public static let maxChapterId: Int = 15
    public static var chapterIdRange: ClosedRange<Int> { minChapterId...maxChapterId }

    // MARK: Navigation & Workspace State
    public var activeMode: AppMode = .reader

    public var activeChapterId: Int = 0 {
        didSet {
            let clamped = min(max(activeChapterId, Self.minChapterId), Self.maxChapterId)
            if activeChapterId != clamped {
                activeChapterId = clamped
                return
            }
            defaults.set(activeChapterId, forKey: StorageKey.activeChapterId)
        }
    }

    public var selectedReductionId: String? = "lazy-sharing"
    public var selectedTypeclassId: String? = "Monad"
    public var selectedTypedHoleId: String? = nil
    public var selectedFlashcardStage: Int? = nil
    public var selectedPatternId: String? = nil
    public var selectedHackageId: String? = nil
    public var hackageSearchQuery: String = ""
    public var showScratchpad: Bool = false
    public var showDirectoryInCompact: Bool = false

    // MARK: Reading Theme
    public var readerTheme: ReaderTheme = .paper {
        didSet {
            defaults.set(readerTheme.rawValue, forKey: StorageKey.readerTheme)
        }
    }

    // MARK: Persisted Study Progress
    public var completedChapterIds: Set<Int> = [] {
        didSet { saveJSON(Array(completedChapterIds).sorted(), forKey: StorageKey.completedChapters) }
    }

    public var bookmarkedChapterIds: Set<Int> = [] {
        didSet { saveJSON(Array(bookmarkedChapterIds).sorted(), forKey: StorageKey.bookmarkedChapters) }
    }

    public var chapterNotes: [Int: String] = [:] {
        didSet {
            let stringKeyed = Dictionary(uniqueKeysWithValues: chapterNotes.map { (String($0.key), $0.value) })
            saveJSON(stringKeyed, forKey: StorageKey.chapterNotes)
        }
    }

    /// Mastery level per flashcard ID: 0 = new, 1 = again, 2 = good, 3 = mastered.
    public var flashcardMastery: [String: Int] = [:] {
        didSet { saveJSON(flashcardMastery, forKey: StorageKey.flashcardMastery) }
    }

    /// Recorded chosen option index per quiz question ID.
    public var quizAnswers: [String: Int] = [:] {
        didSet { saveJSON(quizAnswers, forKey: StorageKey.quizAnswers) }
    }

    /// IDs of FP real-world patterns the reader has marked as studied.
    public var studiedPatternIds: Set<String> = [] {
        didSet { saveJSON(Array(studiedPatternIds).sorted(), forKey: StorageKey.studiedPatterns) }
    }

    /// IDs of Typed Hole challenges the reader has solved.
    public var solvedHoleIds: Set<String> = [] {
        didSet { saveJSON(Array(solvedHoleIds).sorted(), forKey: StorageKey.solvedHoles) }
    }

    // MARK: Celebration Toast State
    public var celebrationMessage: String? = nil

    // MARK: Initialization

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawTheme = defaults.string(forKey: StorageKey.readerTheme),
           let savedTheme = ReaderTheme(rawValue: rawTheme) {
            self.readerTheme = savedTheme
        }

        if let savedChapter = defaults.object(forKey: StorageKey.activeChapterId) as? Int,
           Self.chapterIdRange.contains(savedChapter) {
            self.activeChapterId = savedChapter
        }

        if let completed: [Int] = Self.loadJSON([Int].self, from: defaults, forKey: StorageKey.completedChapters) {
            self.completedChapterIds = Set(completed)
        }
        if let bookmarks: [Int] = Self.loadJSON([Int].self, from: defaults, forKey: StorageKey.bookmarkedChapters) {
            self.bookmarkedChapterIds = Set(bookmarks)
        }
        if let rawNotes: [String: String] = Self.loadJSON([String: String].self, from: defaults, forKey: StorageKey.chapterNotes) {
            var restored: [Int: String] = [:]
            for (key, value) in rawNotes {
                if let intKey = Int(key) {
                    restored[intKey] = value
                }
            }
            self.chapterNotes = restored
        }
        if let mastery: [String: Int] = Self.loadJSON([String: Int].self, from: defaults, forKey: StorageKey.flashcardMastery) {
            self.flashcardMastery = mastery
        }
        if let answers: [String: Int] = Self.loadJSON([String: Int].self, from: defaults, forKey: StorageKey.quizAnswers) {
            self.quizAnswers = answers
        }
        if let patterns: [String] = Self.loadJSON([String].self, from: defaults, forKey: StorageKey.studiedPatterns) {
            self.studiedPatternIds = Set(patterns)
        }
        if let holes: [String] = Self.loadJSON([String].self, from: defaults, forKey: StorageKey.solvedHoles) {
            self.solvedHoleIds = Set(holes)
        }
    }

    // MARK: - Deep-Link Navigation Helpers

    public func jumpToChapter(_ id: Int) {
        activeChapterId = min(max(id, Self.minChapterId), Self.maxChapterId)
        activeMode = .reader
        showDirectoryInCompact = false
    }

    public func jumpToReduction(_ id: String) {
        selectedReductionId = id
        activeMode = .reduction
        showDirectoryInCompact = false
    }

    public func jumpToTypeclass(_ id: String) {
        selectedTypedHoleId = nil
        selectedTypeclassId = id
        activeMode = .typeclass
        showDirectoryInCompact = false
    }

    public func jumpToTypedHole(_ id: String) {
        selectedTypedHoleId = id
        activeMode = .typeclass
        showDirectoryInCompact = false
    }

    public func jumpToFlashcards(stage: Int? = nil) {
        selectedFlashcardStage = stage
        activeMode = .flashcards
        showDirectoryInCompact = false
    }

    public func jumpToPattern(_ id: String) {
        selectedPatternId = id
        activeMode = .patterns
        showDirectoryInCompact = false
    }

    public func jumpToHackage(query: String, signatureId: String? = nil) {
        hackageSearchQuery = query
        if let signatureId {
            selectedHackageId = signatureId
        }
        activeMode = .hackage
        showDirectoryInCompact = false
    }

    // MARK: - Study Progress Helpers

    public func toggleChapterCompleted(_ chapterId: Int, chapterTitle: String? = nil) {
        if completedChapterIds.contains(chapterId) {
            completedChapterIds.remove(chapterId)
        } else {
            completedChapterIds.insert(chapterId)
            let label = chapterTitle.map { "已完成第 \(String(format: "%02d", chapterId)) 章 · \($0)" }
                ?? "已完成第 \(String(format: "%02d", chapterId)) 章精读"
            triggerCelebration(label)
        }
    }

    public func toggleChapterBookmarked(_ chapterId: Int) {
        if bookmarkedChapterIds.contains(chapterId) {
            bookmarkedChapterIds.remove(chapterId)
        } else {
            bookmarkedChapterIds.insert(chapterId)
        }
    }

    public func saveChapterNote(_ note: String, for chapterId: Int) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            chapterNotes.removeValue(forKey: chapterId)
        } else {
            chapterNotes[chapterId] = note
        }
    }

    public func setFlashcardMastery(_ level: Int, for cardId: String) {
        let clamped = min(max(level, 0), 3)
        flashcardMastery[cardId] = clamped
        if clamped == 3 {
            let masteredCount = flashcardMastery.values.filter { $0 == 3 }.count
            if masteredCount > 0 && masteredCount % 6 == 0 {
                triggerCelebration("已掌握 \(masteredCount) 张核心概念卡片")
            }
        }
    }

    public func recordQuizAnswer(_ optionIndex: Int, for questionId: String, isCorrect: Bool? = nil) {
        quizAnswers[questionId] = optionIndex
        if isCorrect == true {
            triggerCelebration("回答正确，类型与语义验证通过")
        }
    }

    public func togglePatternStudied(_ id: String) {
        if studiedPatternIds.contains(id) {
            studiedPatternIds.remove(id)
        } else {
            studiedPatternIds.insert(id)
            triggerCelebration("已掌握实战模式 · 累计 \(studiedPatternIds.count) 项")
        }
    }

    public func markHoleSolved(_ id: String) {
        let inserted = solvedHoleIds.insert(id).inserted
        if inserted {
            triggerCelebration("Typed Hole 类型推导达成 · 累计 \(solvedHoleIds.count) 题")
        }
    }

    // MARK: - Celebration Trigger

    public func triggerCelebration(_ message: String) {
        celebrationDismissTask?.cancel()
        celebrationMessage = message
        celebrationDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            self?.celebrationMessage = nil
        }
    }

    public func dismissCelebration() {
        celebrationDismissTask?.cancel()
        celebrationMessage = nil
    }

    // MARK: - Private JSON Persistence Helpers

    private func saveJSON<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private static func loadJSON<T: Decodable>(_ type: T.Type, from defaults: UserDefaults, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
