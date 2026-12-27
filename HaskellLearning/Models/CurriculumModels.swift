import Foundation

// MARK: - 1. Chapters Dataset (`chapters.json` -> `[Chapter]`)

public struct Epigraph: Codable, Hashable, Sendable {
    public let quote: String
    public let source: String?

    public init(quote: String, source: String? = nil) {
        self.quote = quote
        self.source = source
    }
}

public struct ImperativeContrast: Codable, Hashable, Sendable {
    public let title: String
    public let imperativeLabel: String?
    public let imperative: String
    public let haskell: String
    public let insight: String

    public init(
        title: String,
        imperativeLabel: String? = nil,
        imperative: String,
        haskell: String,
        insight: String
    ) {
        self.title = title
        self.imperativeLabel = imperativeLabel
        self.imperative = imperative
        self.haskell = haskell
        self.insight = insight
    }
}

public struct DerivationStep: Codable, Hashable, Sendable, Identifiable {
    public let expression: String
    public let note: String

    public var id: String { "\(expression)::\(note)" }

    public init(expression: String, note: String) {
        self.expression = expression
        self.note = note
    }
}

public struct SectionDerivation: Codable, Hashable, Sendable {
    public let title: String
    public let steps: [DerivationStep]

    public init(title: String, steps: [DerivationStep]) {
        self.title = title
        self.steps = steps
    }
}

public struct PitfallCallout: Codable, Hashable, Sendable {
    public let title: String
    public let body: String
    public let wrongCode: String?
    public let rightCode: String?

    public init(
        title: String,
        body: String,
        wrongCode: String? = nil,
        rightCode: String? = nil
    ) {
        self.title = title
        self.body = body
        self.wrongCode = wrongCode
        self.rightCode = rightCode
    }
}

public struct CodeSnippet: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let description: String
    public let code: String
    public let displayCode: String?
    public let typeQuery: String?
    public let expectedOutput: String?

    public var renderedCode: String {
        if let displayCode, !displayCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return displayCode
        }
        return code
    }

    public init(
        id: String,
        title: String,
        description: String,
        code: String,
        displayCode: String? = nil,
        typeQuery: String? = nil,
        expectedOutput: String? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.code = code
        self.displayCode = displayCode
        self.typeQuery = typeQuery
        self.expectedOutput = expectedOutput
    }
}

public struct ChapterSection: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let heading: String
    public let lead: String?
    public let content: [String]
    public let imperativeContrast: ImperativeContrast?
    public let derivation: SectionDerivation?
    public let keyPoints: [String]?
    public let pitfall: PitfallCallout?
    public let code: CodeSnippet?
    public let extraCodes: [CodeSnippet]?
    public let embedReduction: String?
    public let embedAnimation: String?

    public init(
        id: String,
        heading: String,
        lead: String? = nil,
        content: [String],
        imperativeContrast: ImperativeContrast? = nil,
        derivation: SectionDerivation? = nil,
        keyPoints: [String]? = nil,
        pitfall: PitfallCallout? = nil,
        code: CodeSnippet? = nil,
        extraCodes: [CodeSnippet]? = nil,
        embedReduction: String? = nil,
        embedAnimation: String? = nil
    ) {
        self.id = id
        self.heading = heading
        self.lead = lead
        self.content = content
        self.imperativeContrast = imperativeContrast
        self.derivation = derivation
        self.keyPoints = keyPoints
        self.pitfall = pitfall
        self.code = code
        self.extraCodes = extraCodes
        self.embedReduction = embedReduction
        self.embedAnimation = embedAnimation
    }
}

public struct PitfallSummaryItem: Codable, Hashable, Sendable, Identifiable {
    public let title: String
    public let detail: String

    public var id: String { title }

    public init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }
}

public struct QuizQuestion: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let question: String
    public let options: [String]
    public let correctIndex: Int
    public let hint: String
    public let explanation: String
    public let codeCheck: String?

    public init(
        id: String,
        question: String,
        options: [String],
        correctIndex: Int,
        hint: String,
        explanation: String,
        codeCheck: String? = nil
    ) {
        self.id = id
        self.question = question
        self.options = options
        self.correctIndex = correctIndex
        self.hint = hint
        self.explanation = explanation
        self.codeCheck = codeCheck
    }
}

public struct ChapterExercise: Codable, Hashable, Sendable, Identifiable {
    public let prompt: String
    public let hint: String
    public let solution: String
    public let ghciCode: String?
    public let expectedOutput: String?
    public let isConceptual: Bool?

    public var id: String { prompt }

    public init(
        prompt: String,
        hint: String,
        solution: String,
        ghciCode: String? = nil,
        expectedOutput: String? = nil,
        isConceptual: Bool? = nil
    ) {
        self.prompt = prompt
        self.hint = hint
        self.solution = solution
        self.ghciCode = ghciCode
        self.expectedOutput = expectedOutput
        self.isConceptual = isConceptual
    }
}

public struct Chapter: Codable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let slug: String
    public let partNumber: String
    public let lyahTitle: String
    public let title: String
    public let subtitle: String
    public let stage: String
    public let stageLabel: String
    public let difficulty: String
    public let readingMinutes: Int
    public let summary: String
    public let epigraph: Epigraph?
    public let learningGoals: [String]
    public let relatedReduction: String?
    public let relatedAnimation: String?
    public let relatedLab: String?
    public let hackageRefs: [String]
    public let sections: [ChapterSection]
    public let pitfallsSummary: [PitfallSummaryItem]?
    public let takeaways: [String]?
    public let nextChapterPreview: String?
    public let quizzes: [QuizQuestion]
    public let exercises: [ChapterExercise]

    public var formattedNumber: String {
        String(format: "%02d", id)
    }
}

// MARK: - 2. Chapter Knowledge Dataset (`chapter_knowledge.json` -> `[ChapterKnowledge]`)

public struct GhcExtensionItem: Codable, Hashable, Sendable, Identifiable {
    public let name: String
    public let pragma: String
    public let since: String
    public let status: String
    public let summary: String
    public let example: String

    public var id: String { name }

    public init(
        name: String,
        pragma: String,
        since: String,
        status: String,
        summary: String,
        example: String
    ) {
        self.name = name
        self.pragma = pragma
        self.since = since
        self.status = status
        self.summary = summary
        self.example = example
    }
}

public struct DeepInsightItem: Codable, Hashable, Sendable, Identifiable {
    public let title: String
    public let tag: String
    public let source: String
    public let body: String
    public let code: String?

    public var id: String { title }

    public init(
        title: String,
        tag: String,
        source: String,
        body: String,
        code: String? = nil
    ) {
        self.title = title
        self.tag = tag
        self.source = source
        self.body = body
        self.code = code
    }
}

public struct ChapterMentalModel: Codable, Hashable, Sendable {
    public let title: String
    public let analogy: String
    public let coreFormula: String
    public let whyItMatters: String

    public init(
        title: String,
        analogy: String,
        coreFormula: String,
        whyItMatters: String
    ) {
        self.title = title
        self.analogy = analogy
        self.coreFormula = coreFormula
        self.whyItMatters = whyItMatters
    }
}

public struct ChapterKeyLaw: Codable, Hashable, Sendable, Identifiable {
    public var id: String { name }
    public let name: String
    public let formula: String
    public let meaning: String

    public init(name: String, formula: String, meaning: String) {
        self.name = name
        self.formula = formula
        self.meaning = meaning
    }
}

public struct EngineeringBridgeItem: Codable, Hashable, Sendable, Identifiable {
    public var id: String { "\(ecosystem)-\(concept)" }
    public let ecosystem: String
    public let concept: String
    public let comparison: String

    public init(ecosystem: String, concept: String, comparison: String) {
        self.ecosystem = ecosystem
        self.concept = concept
        self.comparison = comparison
    }
}

public struct ChapterKnowledge: Codable, Hashable, Sendable, Identifiable {
    public let chapterId: Int
    public let ghcExtensions: [GhcExtensionItem]
    public let deepInsights: [DeepInsightItem]
    public let relatedReductionIds: [String]
    public let relatedTypeclassIds: [String]
    public let advancedReductionIds: [String]
    public let advancedTypeclassIds: [String]
    public let recommendedHoleIds: [String]
    public let mentalModel: ChapterMentalModel?
    public let keyLaws: [ChapterKeyLaw]
    public let engineeringBridge: [EngineeringBridgeItem]

    public var id: Int { chapterId }

    private enum CodingKeys: String, CodingKey {
        case chapterId
        case ghcExtensions
        case deepInsights
        case relatedReductionIds
        case relatedTypeclassIds
        case advancedReductionIds
        case advancedTypeclassIds
        case recommendedHoleIds
        case mentalModel
        case keyLaws
        case engineeringBridge
    }

    public init(
        chapterId: Int,
        ghcExtensions: [GhcExtensionItem] = [],
        deepInsights: [DeepInsightItem] = [],
        relatedReductionIds: [String] = [],
        relatedTypeclassIds: [String] = [],
        advancedReductionIds: [String] = [],
        advancedTypeclassIds: [String] = [],
        recommendedHoleIds: [String] = [],
        mentalModel: ChapterMentalModel? = nil,
        keyLaws: [ChapterKeyLaw] = [],
        engineeringBridge: [EngineeringBridgeItem] = []
    ) {
        self.chapterId = chapterId
        self.ghcExtensions = ghcExtensions
        self.deepInsights = deepInsights
        self.relatedReductionIds = relatedReductionIds
        self.relatedTypeclassIds = relatedTypeclassIds
        self.advancedReductionIds = advancedReductionIds
        self.advancedTypeclassIds = advancedTypeclassIds
        self.recommendedHoleIds = recommendedHoleIds
        self.mentalModel = mentalModel
        self.keyLaws = keyLaws
        self.engineeringBridge = engineeringBridge
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.chapterId = try container.decode(Int.self, forKey: .chapterId)
        self.ghcExtensions = try container.decodeIfPresent([GhcExtensionItem].self, forKey: .ghcExtensions) ?? []
        self.deepInsights = try container.decodeIfPresent([DeepInsightItem].self, forKey: .deepInsights) ?? []
        self.relatedReductionIds = try container.decodeIfPresent([String].self, forKey: .relatedReductionIds) ?? []
        self.relatedTypeclassIds = try container.decodeIfPresent([String].self, forKey: .relatedTypeclassIds) ?? []
        self.advancedReductionIds = try container.decodeIfPresent([String].self, forKey: .advancedReductionIds) ?? []
        self.advancedTypeclassIds = try container.decodeIfPresent([String].self, forKey: .advancedTypeclassIds) ?? []
        self.recommendedHoleIds = try container.decodeIfPresent([String].self, forKey: .recommendedHoleIds) ?? []
        self.mentalModel = try container.decodeIfPresent(ChapterMentalModel.self, forKey: .mentalModel)
        self.keyLaws = try container.decodeIfPresent([ChapterKeyLaw].self, forKey: .keyLaws) ?? []
        self.engineeringBridge = try container.decodeIfPresent([EngineeringBridgeItem].self, forKey: .engineeringBridge) ?? []
    }
}

// MARK: - 3. Equational Reduction Scenarios (`reduction_scenarios.json` -> `[ReductionScenario]`)

public struct ReductionStep: Codable, Hashable, Sendable, Identifiable {
    public let before: String
    public let redex: String
    public let after: String
    public let rule: String
    public let ruleKind: String
    public let explanation: String
    public let heapNote: String?

    public var id: String { "\(before)|\(redex)|\(after)|\(rule)" }

    public var fullExpression: String {
        "\(before)\(redex)\(after)"
    }
}

public struct ReductionVariant: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let shortLabel: String
    public let expression: String
    public let summary: String
    public let ghciCode: String?
    public let ghciLabel: String?
    public let relatedChapterId: Int
    public let steps: [ReductionStep]

    private enum CodingKeys: String, CodingKey {
        case id, label, shortLabel, expression, summary, ghciCode, ghciLabel, relatedChapterId, steps
    }

    public init(
        id: String,
        label: String,
        shortLabel: String,
        expression: String,
        summary: String,
        ghciCode: String? = nil,
        ghciLabel: String? = nil,
        relatedChapterId: Int,
        steps: [ReductionStep]
    ) {
        self.id = id
        self.label = label
        self.shortLabel = shortLabel
        self.expression = expression
        self.summary = summary
        self.ghciCode = ghciCode
        self.ghciLabel = ghciLabel
        self.relatedChapterId = relatedChapterId
        self.steps = steps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.label = try c.decode(String.self, forKey: .label)
        self.shortLabel = try c.decode(String.self, forKey: .shortLabel)
        self.expression = try c.decode(String.self, forKey: .expression)
        self.summary = try c.decode(String.self, forKey: .summary)
        self.ghciCode = try c.decodeIfPresent(String.self, forKey: .ghciCode)
        self.ghciLabel = try c.decodeIfPresent(String.self, forKey: .ghciLabel)
        self.relatedChapterId = try c.decode(Int.self, forKey: .relatedChapterId)
        self.steps = try c.decodeIfPresent([ReductionStep].self, forKey: .steps) ?? []
    }
}

public struct ReductionScenario: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let num: String
    public let title: String
    public let shortTitle: String
    public let enTitle: String
    public let tagline: String
    public let relatedChapterId: Int
    public let relatedChapterLabel: String
    public let variants: [ReductionVariant]

    private enum CodingKeys: String, CodingKey {
        case id, num, title, shortTitle, enTitle, tagline, relatedChapterId, relatedChapterLabel, variants
    }

    public init(
        id: String,
        num: String,
        title: String,
        shortTitle: String,
        enTitle: String,
        tagline: String,
        relatedChapterId: Int,
        relatedChapterLabel: String,
        variants: [ReductionVariant]
    ) {
        self.id = id
        self.num = num
        self.title = title
        self.shortTitle = shortTitle
        self.enTitle = enTitle
        self.tagline = tagline
        self.relatedChapterId = relatedChapterId
        self.relatedChapterLabel = relatedChapterLabel
        self.variants = variants
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.num = try c.decode(String.self, forKey: .num)
        self.title = try c.decode(String.self, forKey: .title)
        self.shortTitle = try c.decode(String.self, forKey: .shortTitle)
        self.enTitle = try c.decode(String.self, forKey: .enTitle)
        self.tagline = try c.decode(String.self, forKey: .tagline)
        self.relatedChapterId = try c.decode(Int.self, forKey: .relatedChapterId)
        self.relatedChapterLabel = try c.decode(String.self, forKey: .relatedChapterLabel)
        self.variants = try c.decodeIfPresent([ReductionVariant].self, forKey: .variants) ?? []
    }
}

// MARK: - 4. Typeclass Graph & Typed Holes (`typeclass_graph.json` -> `TypeclassGraphDataset`)

public struct TypeclassCluster: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let labelZh: String
    public let labelEn: String
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
}

public struct TypeclassLaw: Codable, Hashable, Sendable, Identifiable {
    public let name: String
    public let equation: String
    public let explanation: String

    public var id: String { "\(name)::\(equation)" }
}

public struct TypeclassInstanceNote: Codable, Hashable, Sendable, Identifiable {
    public let typeName: String
    public let behavior: String
    public let example: String?

    public var id: String { typeName }
}

public struct TypeclassNode: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let cluster: String
    public let x: Double
    public let y: Double
    public let kind: String
    public let kindShort: String
    public let module: String
    public let hackageUrl: String
    public let chapterId: Int
    public let chapterLabel: String
    public let superclasses: [String]
    public let subclasses: [String]
    public let companions: [String]?
    public let intuition: String
    public let minimalDefinition: String
    public let coreSignature: String
    public let laws: [TypeclassLaw]
    public let instances: [TypeclassInstanceNote]
    public let ghciExample: String?
    public let zhSubtitle: String?
    public let categoryBridge: String?

    private enum CodingKeys: String, CodingKey {
        case id, cluster, x, y, kind, kindShort, module, hackageUrl
        case chapterId, chapterLabel, superclasses, subclasses, companions
        case intuition, minimalDefinition, coreSignature, laws, instances
        case ghciExample, zhSubtitle, categoryBridge
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.cluster = try c.decode(String.self, forKey: .cluster)
        self.x = try c.decode(Double.self, forKey: .x)
        self.y = try c.decode(Double.self, forKey: .y)
        self.kind = try c.decode(String.self, forKey: .kind)
        self.kindShort = try c.decode(String.self, forKey: .kindShort)
        self.module = try c.decode(String.self, forKey: .module)
        self.hackageUrl = try c.decode(String.self, forKey: .hackageUrl)
        self.chapterId = try c.decode(Int.self, forKey: .chapterId)
        self.chapterLabel = try c.decode(String.self, forKey: .chapterLabel)
        self.superclasses = try c.decodeIfPresent([String].self, forKey: .superclasses) ?? []
        self.subclasses = try c.decodeIfPresent([String].self, forKey: .subclasses) ?? []
        self.companions = try c.decodeIfPresent([String].self, forKey: .companions)
        self.intuition = try c.decode(String.self, forKey: .intuition)
        self.minimalDefinition = try c.decode(String.self, forKey: .minimalDefinition)
        self.coreSignature = try c.decode(String.self, forKey: .coreSignature)
        self.laws = try c.decodeIfPresent([TypeclassLaw].self, forKey: .laws) ?? []
        self.instances = try c.decodeIfPresent([TypeclassInstanceNote].self, forKey: .instances) ?? []
        self.ghciExample = try c.decodeIfPresent(String.self, forKey: .ghciExample)
        self.zhSubtitle = try c.decodeIfPresent(String.self, forKey: .zhSubtitle)
        self.categoryBridge = try c.decodeIfPresent(String.self, forKey: .categoryBridge)
    }
}

public struct TypeclassEdgeLabelPos: Codable, Hashable, Sendable {
    public let x: Double
    public let y: Double
}

public struct TypeclassEdge: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let from: String
    public let to: String
    public let relation: String
    public let label: String?
    public let path: String?
    public let labelPos: TypeclassEdgeLabelPos?
}

public struct TypedHoleStep: Codable, Hashable, Sendable, Identifiable {
    public let step: Int
    public let source: String
    public let constraint: String
    public let detail: String

    public var id: Int { step }
}

public struct TypedHoleCandidate: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let code: String
    public let typeSignature: String
    public let isValid: Bool
    public let evalResult: String?
    public let ghcError: String?
    public let explanation: String
    public let ghciCode: String?
}

public struct TypedHoleChallenge: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let conceptTag: String
    public let relatedTypeclass: String?
    public let exprBefore: String
    public let exprAfter: String
    public let holeDisplay: String
    public let fullTemplate: String
    public let inferredHoleType: String
    public let ghcHoleDiagnostic: String
    public let unificationSteps: [TypedHoleStep]
    public let candidates: [TypedHoleCandidate]
    public let defaultGhciTypeQuery: String?
}

public struct TypeclassGraphDataset: Codable, Hashable, Sendable {
    public let clusters: [TypeclassCluster]
    public let nodes: [TypeclassNode]
    public let edges: [TypeclassEdge]
    public let typedHoles: [TypedHoleChallenge]

    public static let empty = TypeclassGraphDataset(clusters: [], nodes: [], edges: [], typedHoles: [])
}

// MARK: - 5. Hackage Curated Signatures (`hackage_signatures.json` -> `[HackageSignature]`)

public struct HackageSignature: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let module: String
    public let signature: String
    public let hackageUrl: String
    public let category: String
    public let summary: String
    public let laws: [TypeclassLaw]?
    public let exampleUsage: String?
    public let expectedOutput: String?

    public init(
        id: String,
        name: String,
        module: String,
        signature: String,
        hackageUrl: String,
        category: String,
        summary: String,
        laws: [TypeclassLaw]? = nil,
        exampleUsage: String? = nil,
        expectedOutput: String? = nil
    ) {
        self.id = id
        self.name = name
        self.module = module
        self.signature = signature
        self.hackageUrl = hackageUrl
        self.category = category
        self.summary = summary
        self.laws = laws
        self.exampleUsage = exampleUsage
        self.expectedOutput = expectedOutput
    }
}

// MARK: - 6. Hackage Full Index (`hackage_index.json` -> `HackageIndexDataset`)

public struct HackageCorePackage: Codable, Hashable, Sendable, Identifiable {
    public let name: String
    public let version: String?
    public let modules: [String]?
    public let hackage_url: String?

    public var id: String { name }
}

public struct HackageIndexSignature: Codable, Hashable, Sendable, Identifiable {
    public let p: String
    public let m: String
    public let k: String
    public let n: String
    public let t: String
    public let d: String?
    public let ms: [String]?

    private enum CodingKeys: String, CodingKey {
        case p, m, k, n, t, d, ms
    }

    public init(
        p: String,
        m: String,
        k: String,
        n: String,
        t: String = "",
        d: String? = nil,
        ms: [String]? = nil
    ) {
        self.p = p
        self.m = m
        self.k = k
        self.n = n
        self.t = t
        self.d = d
        self.ms = ms
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.p = try container.decode(String.self, forKey: .p)
        self.m = try container.decode(String.self, forKey: .m)
        self.k = try container.decode(String.self, forKey: .k)
        self.n = try container.decode(String.self, forKey: .n)
        // Some typeclass/data declarations in hackage_index.json omit `t`.
        self.t = try container.decodeIfPresent(String.self, forKey: .t) ?? ""
        self.d = try container.decodeIfPresent(String.self, forKey: .d)
        self.ms = try container.decodeIfPresent([String].self, forKey: .ms)
    }

    public var id: String { "\(p)::\(m)::\(k)::\(n)::\(t)" }

    public var packageName: String { p }
    public var moduleName: String { m }
    public var kind: String { k }
    public var symbolName: String { n }
    public var typeSignature: String { t }
    public var docSummary: String? { d }

    public var hackageUrl: String {
        let dashed = m.replacingOccurrences(of: ".", with: "-")
        return "https://hackage.haskell.org/package/\(p)/docs/\(dashed).html"
    }
}

public struct HackageIndexPackage: Codable, Hashable, Sendable, Identifiable {
    public let n: String
    public let v: String
    public let vc: Int?
    public let s: String?
    public let c: String?
    public let l: String?
    public let r: Int?

    public var id: String { n }

    public var name: String { n }
    public var version: String { v }
    public var versionCount: Int { vc ?? 1 }
    public var synopsis: String { s ?? "" }
    public var category: String { c ?? "Uncategorized" }
    public var license: String { l ?? "" }
    public var reverseDeps: Int { r ?? 0 }

    public var hackageUrl: String {
        "https://hackage.haskell.org/package/\(n)"
    }
}

public struct HackageIndexCategory: Codable, Hashable, Sendable, Identifiable {
    public let category: String
    public let count: Int
    public let top: [String]?

    public var id: String { category }
}

public struct HackageIndexDataset: Codable, Hashable, Sendable {
    public let core_packages: [HackageCorePackage]?
    public let signatures: [HackageIndexSignature]
    public let packages: [HackageIndexPackage]
    public let categories: [HackageIndexCategory]?

    public var corePackages: [HackageCorePackage] { core_packages ?? [] }

    public static let empty = HackageIndexDataset(
        core_packages: [],
        signatures: [],
        packages: [],
        categories: []
    )
}

// MARK: - 7. FP Real-World Patterns (`fp_patterns.json` -> `[FPPatternItem]`)

public struct FPPatternItem: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let num: String
    public let title: String
    public let enTitle: String
    public let category: String
    public let difficulty: String
    public let summary: String
    public let problemStatement: String
    public let solutionExplanation: String
    public let antiPatternCode: String
    public let idiomaticCode: String
    public let ghciDemo: String?
    public let expectedOutput: String?
    public let relatedChapterIds: [Int]
    public let keyTakeaways: [String]
}

// MARK: - 8. Concept Flashcards (`flashcards.json` -> `[FlashcardItem]`)

public struct FlashcardItem: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let chapterId: Int
    public let stageLabel: String
    public let category: String
    public let frontTitle: String
    public let frontPrompt: String
    public let frontCode: String?
    public let backAnswer: String
    public let backCode: String?
    public let intuitionNote: String
    public let ghciCheck: String?
    public let expectedOutput: String?
}

// MARK: - 9. Animations Manifest (`animations_manifest.json` -> `[AnimationManifestItem]`)

public struct AnimationManifestItem: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let description: String
    public let kind: String
    public let resourceName: String
    public let durationLabel: String
    public let concepts: [String]
    public let relatedChapterId: Int?

    public var isLottie: Bool { kind.lowercased() == "lottie" }
    public var isVideo: Bool { kind.lowercased() == "video" }
}
