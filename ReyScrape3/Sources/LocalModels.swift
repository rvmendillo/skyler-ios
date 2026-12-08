import Foundation
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

// Optional on-device language models for AI scraping (MLX, no API keys).
// Models are downloaded from Hugging Face only when the user taps Install,
// stored in Application Support (excluded from backup) and can be removed.
// This file is the only one that imports MLX and Hugging Face, so their
// type names never clash with the app's own.

struct LocalModelInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let download: String
    let note: String
}

enum LocalModelError: LocalizedError {
    case notInstalled
    case emptyAnswer
    var errorDescription: String? {
        switch self {
        case .notInstalled: return "The selected on-device model is not installed. Install it in Settings → On-device models."
        case .emptyAnswer: return "The on-device model returned no answer."
        }
    }
}

@MainActor
final class LocalModelManager: ObservableObject {
    static let shared = LocalModelManager()

    static let catalog: [LocalModelInfo] = [
        LocalModelInfo(id: "mlx-community/Qwen3-0.6B-4bit", name: "Qwen3 0.6B", download: "≈ 350 MB", note: "Smallest and fastest; fine for picking columns."),
        LocalModelInfo(id: "mlx-community/gemma-3-1b-it-qat-4bit", name: "Gemma 3 1B", download: "≈ 750 MB", note: "Balanced quality and speed."),
        LocalModelInfo(id: "mlx-community/Llama-3.2-1B-Instruct-4bit", name: "Llama 3.2 1B", download: "≈ 700 MB", note: "Good at following table instructions."),
        LocalModelInfo(id: "mlx-community/Qwen3-1.7B-4bit", name: "Qwen3 1.7B", download: "≈ 1 GB", note: "Best quality here; needs a recent iPhone or iPad.")
    ]

    /// Empty means Apple Intelligence.
    @Published var activeModelID: String {
        didSet { UserDefaults.standard.set(activeModelID, forKey: Self.activeKey) }
    }
    @Published private(set) var installed: Set<String> = []
    @Published private(set) var progress: [String: Double] = [:]
    @Published private(set) var sizes: [String: Int64] = [:]
    @Published var lastError: String?

    private static let activeKey = "ReyScrape.localModels.active.v1"
    private let directory: URL
    private var tasks: [String: Task<Void, Never>] = [:]
    private var loaded: (id: String, container: ModelContainer)?

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var dir = base.appendingPathComponent("LocalModels", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? dir.setResourceValues(values)
        directory = dir
        activeModelID = UserDefaults.standard.string(forKey: Self.activeKey) ?? ""
        refresh()
        if !activeModelID.isEmpty && !installed.contains(activeModelID) { activeModelID = "" }
    }

    var activeModel: LocalModelInfo? { Self.catalog.first { $0.id == activeModelID } }
    var totalSize: Int64 { sizes.values.reduce(0, +) }
    func isInstalling(_ id: String) -> Bool { tasks[id] != nil }

    func install(_ id: String) {
        guard tasks[id] == nil, !installed.contains(id) else { return }
        lastError = nil
        progress[id] = 0
        tasks[id] = Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await self.container(for: id)
                try Data("ok".utf8).write(to: self.marker(id))
                // Free the memory until the model is used.
                self.loaded = nil
            } catch is CancellationError {
                self.deleteFiles(id)
            } catch {
                if !Task.isCancelled { self.lastError = "Could not install \(Self.name(id)): \(error.localizedDescription)" }
                self.deleteFiles(id)
            }
            self.progress[id] = nil
            self.tasks[id] = nil
            self.refresh()
        }
    }

    func cancel(_ id: String) {
        tasks[id]?.cancel()
    }

    func remove(_ id: String) {
        tasks[id]?.cancel()
        if loaded?.id == id { loaded = nil }
        deleteFiles(id)
        if activeModelID == id { activeModelID = "" }
        refresh()
    }

    func generate(instructions: String, prompt: String) async throws -> String {
        let id = activeModelID
        guard !id.isEmpty, installed.contains(id) else { throw LocalModelError.notInstalled }
        let container = try await container(for: id)
        let session = ChatSession(container, instructions: instructions, generateParameters: GenerateParameters(maxTokens: 900, temperature: 0.1))
        // Qwen3 thinks aloud unless asked not to; the answer is all we need.
        let suffix = id.contains("Qwen3") ? "\n/no_think" : ""
        var answer = try await session.respond(to: prompt + suffix)
        answer = answer.replacingOccurrences(of: #"(?s)<think>.*?</think>"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answer.isEmpty else { throw LocalModelError.emptyAnswer }
        return answer
    }

    // MARK: - Files

    func refresh() {
        var found = Set<String>()
        var sizes: [String: Int64] = [:]
        for model in Self.catalog where FileManager.default.fileExists(atPath: marker(model.id).path) {
            found.insert(model.id)
            sizes[model.id] = folderSize(repoDirectory(model.id))
        }
        installed = found
        self.sizes = sizes
    }

    private func container(for id: String) async throws -> ModelContainer {
        if let loaded, loaded.id == id { return loaded.container }
        loaded = nil
        let hub = HubClient(cache: HubCache(cacheDirectory: directory))
        let container = try await loadModelContainer(
            from: #hubDownloader(hub),
            using: #huggingFaceTokenizerLoader(),
            configuration: Self.configuration(for: id),
            progress: .download { value in
                let fraction = value.fractionCompleted
                Task { @MainActor in
                    if LocalModelManager.shared.progress[id] != nil { LocalModelManager.shared.progress[id] = fraction }
                }
            }
        )
        loaded = (id, container)
        return container
    }

    private static func configuration(for id: String) -> ModelConfiguration {
        switch id {
        case "mlx-community/Qwen3-0.6B-4bit": return LLMRegistry.qwen3_0_6b_4bit
        case "mlx-community/gemma-3-1b-it-qat-4bit": return LLMRegistry.gemma3_1B_qat_4bit
        case "mlx-community/Llama-3.2-1B-Instruct-4bit": return LLMRegistry.llama3_2_1B_4bit
        case "mlx-community/Qwen3-1.7B-4bit": return LLMRegistry.qwen3_1_7b_4bit
        default: return ModelConfiguration(id: id)
        }
    }

    private static func name(_ id: String) -> String { catalog.first { $0.id == id }?.name ?? id }

    private func repoDirectory(_ id: String) -> URL {
        directory.appendingPathComponent("models--" + id.replacingOccurrences(of: "/", with: "--"), isDirectory: true)
    }

    private func marker(_ id: String) -> URL {
        directory.appendingPathComponent(id.replacingOccurrences(of: "/", with: "--") + ".installed")
    }

    private func deleteFiles(_ id: String) {
        try? FileManager.default.removeItem(at: repoDirectory(id))
        try? FileManager.default.removeItem(at: marker(id))
    }

    private func folderSize(_ url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey]) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            let values = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey])
            if values?.isRegularFile == true { total += Int64(values?.totalFileAllocatedSize ?? 0) }
        }
        return total
    }
}
