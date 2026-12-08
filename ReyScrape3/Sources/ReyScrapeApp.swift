import SwiftUI
import Foundation
import UniformTypeIdentifiers
import WebKit
#if canImport(FoundationModels)
import FoundationModels
#endif

@main
struct ReyScrapeApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

enum AppTab: Hashable {
    case search, scraper, reports, settings
}

struct RootView: View {
    @StateObject private var store = SearchStore()
    @StateObject private var scraperStore = WebScraperStore()
    @State private var selectedTab: AppTab = .search

    var body: some View {
        TabView(selection: $selectedTab) {
            SearchScreen(store: store) { url in
                scraperStore.open(urlString: url)
                selectedTab = .scraper
            }
            .tag(AppTab.search)
            .tabItem { Label("Search", systemImage: "person.crop.rectangle.badge.magnifyingglass") }

            WebScraperScreen(store: scraperStore)
                .tag(AppTab.scraper)
                .tabItem { Label("Web Scraper", systemImage: "cursorarrow.click.2") }

            ReportsScreen(store: store, scraperStore: scraperStore)
                .tag(AppTab.reports)
                .tabItem { Label("Reports", systemImage: "doc.text.magnifyingglass") }

            SettingsScreen(store: store, scraperStore: scraperStore)
                .tag(AppTab.settings)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
        .tint(.indigo)
    }
}

enum SearchDepth: String, CaseIterable, Codable, Identifiable {
    case quick = "Quick"
    case max = "Max"
    var id: String { rawValue }
    var engineLimit: Int { self == .quick ? 5 : 12 }
    var profileFetchLimit: Int { self == .quick ? 8 : 40 }
    var githubLimit: Int { self == .quick ? 6 : 20 }
    var wikidataLimit: Int { self == .quick ? 6 : 20 }
    var apiLimit: Int { self == .quick ? 6 : 20 }
    var queryVariantLimit: Int { self == .quick ? 1 : 3 }
    var subtitle: String {
        self == .quick ? "Fast pass across core public sources" : "All enabled sources, targeted web queries and broader page analysis"
    }
}

enum SourceGroup: String, CaseIterable, Identifiable {
    case web = "Web search"
    case developer = "Developer"
    case knowledge = "Knowledge"
    case research = "Research & publications"
    case archives = "Archives & books"
    var id: String { rawValue }
}

enum SourceKind: String, CaseIterable, Codable, Identifiable {
    case google = "Google"
    case bing = "Bing"
    case duckduckgo = "DuckDuckGo"
    case brave = "Brave Search"
    case yahoo = "Yahoo"
    case mojeek = "Mojeek"
    case github = "GitHub"
    case gitlab = "GitLab"
    case stackoverflow = "Stack Overflow"
    case wikidata = "Wikidata"
    case wikipedia = "Wikipedia"
    case orcid = "ORCID"
    case openalex = "OpenAlex"
    case semanticScholar = "Semantic Scholar"
    case crossref = "Crossref"
    case arxiv = "arXiv"
    case internetArchive = "Internet Archive"
    case openLibrary = "Open Library"

    var id: String { rawValue }
    var group: SourceGroup {
        switch self {
        case .google, .bing, .duckduckgo, .brave, .yahoo, .mojeek: return .web
        case .github, .gitlab, .stackoverflow: return .developer
        case .wikidata, .wikipedia: return .knowledge
        case .orcid, .openalex, .semanticScholar, .crossref, .arxiv: return .research
        case .internetArchive, .openLibrary: return .archives
        }
    }
    var isWebEngine: Bool { group == .web }
    var quickEligible: Bool {
        switch self {
        case .google, .bing, .duckduckgo, .github, .wikidata, .orcid, .openalex: return true
        default: return false
        }
    }
    var icon: String {
        switch self {
        case .github: return "chevron.left.forwardslash.chevron.right"
        case .gitlab: return "hammer"
        case .stackoverflow: return "square.stack.3d.up"
        case .wikidata: return "books.vertical"
        case .wikipedia: return "w.circle"
        case .orcid: return "person.text.rectangle"
        case .openalex: return "graduationcap"
        case .semanticScholar: return "brain.head.profile"
        case .crossref: return "link"
        case .arxiv: return "doc.text.magnifyingglass"
        case .internetArchive: return "building.columns"
        case .openLibrary: return "books.vertical.fill"
        case .google: return "g.circle"
        case .bing: return "b.circle"
        case .duckduckgo: return "magnifyingglass.circle"
        case .brave: return "shield.lefthalf.filled"
        case .yahoo: return "y.circle"
        case .mojeek: return "m.circle"
        }
    }
}

struct SourceStatus: Identifiable, Codable, Hashable {
    var id: String { source.rawValue }
    let source: SourceKind
    var state: String
    var count: Int
    var detail: String
}

struct SearchResult: Identifiable, Codable, Hashable {
    let id: UUID
    let source: SourceKind
    let title: String
    let url: String
    let snippet: String
    let rank: Int
    let collectedAt: Date
    let identityScore: Int

    init(source: SourceKind, title: String, url: String, snippet: String, rank: Int, collectedAt: Date = Date(), identityScore: Int = 0) {
        self.id = UUID()
        self.source = source
        self.title = title
        self.url = url
        self.snippet = snippet
        self.rank = rank
        self.collectedAt = collectedAt
        self.identityScore = max(0, min(identityScore, 100))
    }
}

struct PublicProfile: Identifiable, Codable, Hashable {
    let id: UUID
    let source: String
    let sourceURL: String
    let name: String
    let role: String
    let organization: String
    let skills: [String]
    let publishedWork: [String]
    let evidence: [String]
    let note: String

    init(source: String, sourceURL: String, name: String, role: String = "", organization: String = "", skills: [String] = [], publishedWork: [String] = [], evidence: [String] = [], note: String = "") {
        self.id = UUID()
        self.source = source
        self.sourceURL = sourceURL
        self.name = name
        self.role = role
        self.organization = organization
        self.skills = skills
        self.publishedWork = publishedWork
        self.evidence = evidence
        self.note = note
    }
}

struct SearchSnapshot: Identifiable, Codable, Hashable {
    let id: UUID
    let createdAt: Date
    let query: String
    let depth: SearchDepth
    let searchResults: [SearchResult]
    let profiles: [PublicProfile]
    let analysis: AnalysisSummary
}

struct AnalysisSummary: Codable, Hashable {
    var headline: String
    var ambiguity: String
    var commonRoles: [String]
    var commonOrganizations: [String]
    var commonSkills: [String]
    var sourceCoverage: [String]
    var corroboratedFindings: [String]
    var contradictions: [String]
    var engineBreakdown: [String]
    var caveats: [String]
}

struct ImportedEvidence: Identifiable, Codable, Hashable {
    let id: UUID
    let filename: String
    let importedAt: Date
    let byteCount: Int
    let text: String

    init(filename: String, byteCount: Int, text: String) {
        self.id = UUID()
        self.filename = filename
        self.importedAt = Date()
        self.byteCount = byteCount
        self.text = String(text.prefix(60_000))
    }
}

struct ReportExport: Codable {
    let report: SearchSnapshot
    let authorizedImports: [ImportedEvidence]
}

@MainActor
final class SearchStore: ObservableObject {
    @Published var personName = ""
    @Published var depth: SearchDepth = .quick
    @Published var enabledSources = Set(SourceKind.allCases.filter { $0 != .gitlab })
    @Published var statuses: [SourceStatus] = SourceKind.allCases.map { SourceStatus(source: $0, state: "Ready", count: 0, detail: "") }
    @Published var searchResults: [SearchResult] = []
    @Published var profiles: [PublicProfile] = []
    @Published var analysis = AnalysisSummary(headline: "No report yet", ambiguity: "", commonRoles: [], commonOrganizations: [], commonSkills: [], sourceCoverage: [], corroboratedFindings: [], contradictions: [], engineBreakdown: [], caveats: [])
    @Published var running = false
    @Published var progress: Double = 0
    @Published var elapsed: TimeInterval = 0
    @Published var errorMessage: String?
    @Published var history: [SearchSnapshot] = []
    @Published var includeSearchResultURLs = true
    @Published var fetchPublicProfilePages = true
    @Published var safeProfessionalScope = true
    @Published var minimumDisplayScore = 0
    @Published var sortHighConfidenceFirst = true
    @Published var authorizedImportConfirmed = false
    @Published var imports: [ImportedEvidence] = []

    private var searchTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private let historyKey = "ReyScrape.history.v3"
    private let importsKey = "ReyScrape.authorizedImports.v1"
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 30
        session = URLSession(configuration: config)
        loadHistory()
        loadImports()
    }

    var displayedSearchResults: [SearchResult] {
        var values = searchResults.filter { $0.identityScore >= minimumDisplayScore }
        if sortHighConfidenceFirst {
            values.sort { lhs, rhs in
                if lhs.identityScore != rhs.identityScore { return lhs.identityScore > rhs.identityScore }
                if lhs.source != rhs.source { return lhs.source.rawValue < rhs.source.rawValue }
                return lhs.rank < rhs.rank
            }
        }
        return values
    }

    var validatedName: String? {
        let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 100 else { return nil }
        let allowed = CharacterSet.letters.union(.whitespaces).union(CharacterSet(charactersIn: "-'’.") )
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        return trimmed
    }

    func toggle(_ source: SourceKind) {
        if enabledSources.contains(source) {
            enabledSources.remove(source)
        } else {
            enabledSources.insert(source)
        }
    }

    func start() {
        guard let name = validatedName else {
            errorMessage = "Enter a person's name only (up to 100 characters)."
            return
        }
        guard !enabledSources.isEmpty else {
            errorMessage = "Enable at least one source."
            return
        }
        stop()
        errorMessage = nil
        running = true
        progress = 0
        elapsed = 0
        searchResults = []
        profiles = []
        analysis = AnalysisSummary(headline: "Searching public professional sources…", ambiguity: "", commonRoles: [], commonOrganizations: [], commonSkills: [], sourceCoverage: [], corroboratedFindings: [], contradictions: [], engineBreakdown: [], caveats: [])
        statuses = SourceKind.allCases.map { source in
            if !enabledSources.contains(source) { return SourceStatus(source: source, state: "Off", count: 0, detail: "") }
            if depth == .quick && !source.quickEligible { return SourceStatus(source: source, state: "Max only", count: 0, detail: "Enable Max to query this source") }
            return SourceStatus(source: source, state: "Queued", count: 0, detail: "")
        }

        let started = Date()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self else { return }
                self.elapsed = Date().timeIntervalSince(started)
            }
        }
        searchTask = Task { [weak self] in
            guard let self else { return }
            await self.runSearch(name: name)
        }
    }

    func stop() {
        searchTask?.cancel()
        timerTask?.cancel()
        searchTask = nil
        timerTask = nil
        if running {
            running = false
            statuses = statuses.map { item in
                if item.state == "Queued" || item.state == "Searching" || item.state == "Reading pages" {
                    return SourceStatus(source: item.source, state: "Stopped", count: item.count, detail: item.detail)
                }
                return item
            }
            analysis = buildAnalysis(query: personName, profiles: profiles, results: searchResults, stopped: true)
        }
    }

    private enum SourceOutcome {
        case results([SearchResult])
        case profiles([PublicProfile])
        case failed(state: String, detail: String)
        case cancelled
    }

    private func runSource(_ source: SourceKind, name: String) async -> SourceOutcome {
        do {
            if source.isWebEngine {
                return .results(try await searchEngine(source, name: name, limit: depth.engineLimit))
            }
            switch source {
            case .github: return .profiles(try await searchGitHub(name: name, limit: depth.githubLimit))
            case .gitlab: return .profiles(try await searchGitLab(name: name, limit: depth.apiLimit))
            case .stackoverflow: return .profiles(try await searchStackOverflow(name: name, limit: depth.apiLimit))
            case .wikidata: return .profiles(try await searchWikidata(name: name, limit: depth.wikidataLimit))
            case .wikipedia: return .profiles(try await searchWikipedia(name: name, limit: depth.apiLimit))
            case .orcid: return .profiles(try await searchORCID(name: name, limit: depth.apiLimit))
            case .openalex: return .profiles(try await searchOpenAlex(name: name, limit: depth.apiLimit))
            case .semanticScholar: return .profiles(try await searchSemanticScholar(name: name, limit: depth.apiLimit))
            case .crossref: return .profiles(try await searchCrossref(name: name, limit: depth.apiLimit))
            case .arxiv: return .profiles(try await searchArxiv(name: name, limit: depth.apiLimit))
            case .internetArchive: return .profiles(try await searchInternetArchive(name: name, limit: depth.apiLimit))
            case .openLibrary: return .profiles(try await searchOpenLibrary(name: name, limit: depth.apiLimit))
            default: return .profiles([])
            }
        } catch is CancellationError {
            return .cancelled
        } catch let error as SearchNetworkError {
            switch error {
            case .unavailable: return .failed(state: "Unavailable", detail: friendly(error))
            case .blocked, .challenged: return .failed(state: "Blocked", detail: friendly(error))
            case .http: return .failed(state: "Paused", detail: friendly(error))
            }
        } catch {
            if (error as? URLError)?.code == .cancelled { return .cancelled }
            return .failed(state: "Paused", detail: friendly(error))
        }
    }

    private func runSearch(name: String) async {
        let active = SourceKind.allCases.filter { enabledSources.contains($0) && (depth == .max || $0.quickEligible) }
        var completed = 0
        for source in active { updateStatus(source, state: "Searching", count: 0, detail: "") }

        // Sources run side by side; each one's requests stay sequential, so no
        // provider sees more than one request at a time from ReyScrape.
        await withTaskGroup(of: (SourceKind, SourceOutcome, TimeInterval).self) { group in
            for source in active {
                group.addTask { [weak self] in
                    let started = Date()
                    guard let self else { return (source, .cancelled, 0) }
                    let outcome = await self.runSource(source, name: name)
                    return (source, outcome, Date().timeIntervalSince(started))
                }
            }
            for await (source, outcome, seconds) in group {
                let timing = String(format: " · %.1fs", seconds)
                switch outcome {
                case .results(let found):
                    searchResults.append(contentsOf: found)
                    updateStatus(source, state: "Done", count: found.count, detail: "Search-result URLs collected" + timing)
                case .profiles(let found):
                    profiles.append(contentsOf: found)
                    updateStatus(source, state: "Done", count: found.count, detail: "Public records collected" + timing)
                case .failed(let state, let detail):
                    updateStatus(source, state: state, count: 0, detail: detail)
                case .cancelled:
                    updateStatus(source, state: "Stopped", count: 0, detail: "")
                }
                completed += 1
                progress = active.isEmpty ? 0 : (Double(completed) / Double(active.count)) * (fetchPublicProfilePages ? 0.72 : 1.0)
            }
        }

        if !Task.isCancelled, fetchPublicProfilePages {
            await enrichFromSearchResults(name: name)
        }

        if !Task.isCancelled {
            searchResults = dedupeResults(searchResults)
            profiles = dedupeProfiles(profiles)
            analysis = buildAnalysis(query: name, profiles: profiles, results: searchResults, stopped: false)
            progress = 1
            running = false
            timerTask?.cancel()
            saveSnapshot(query: name)
        }
    }

    private func enrichFromSearchResults(name: String) async {
        let candidates = dedupeResults(searchResults)
            .filter { safeResultURL($0.url) }
            .prefix(depth.profileFetchLimit)

        guard !candidates.isEmpty else {
            progress = 1
            return
        }

        var processed = 0
        for result in candidates {
            if Task.isCancelled { return }
            updateStatus(result.source, state: "Reading pages", count: statusCount(result.source), detail: "Checking public profile metadata")
            do {
                if let profile = try await profileFromPage(result: result, searchedName: name) {
                    profiles.append(profile)
                }
            } catch {
                // Search-result URLs remain in the report even if a page blocks automated reading.
            }
            processed += 1
            progress = 0.72 + 0.28 * Double(processed) / Double(candidates.count)
        }
        for source in SourceKind.allCases.filter({ $0.isWebEngine && enabledSources.contains($0) }) {
            let count = searchResults.filter { $0.source == source }.count
            if status(for: source)?.state == "Reading pages" {
                updateStatus(source, state: "Done", count: count, detail: "Results saved; accessible profile pages analyzed")
            }
        }
    }

    private func searchGitHub(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://api.github.com/search/users?q=\(q)&per_page=\(min(limit, 30))")!
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(request)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any], let items = object["items"] as? [[String: Any]] else { return [] }

        var profiles: [PublicProfile] = []
        for item in items.prefix(limit) {
            if Task.isCancelled { throw CancellationError() }
            guard let login = item["login"] as? String else { continue }
            let detailURL = URL(string: "https://api.github.com/users/\(login)")!
            var detailReq = URLRequest(url: detailURL)
            detailReq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            detailReq.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
            guard let detailData = try? await fetch(detailReq), let detail = try? JSONSerialization.jsonObject(with: detailData) as? [String: Any] else { continue }
            let publishedName = clean(detail["name"] as? String) ?? login
            guard namesLikelyMatch(search: name, candidate: publishedName) else { continue }
            let bio = scrubProfessionalText(detail["bio"] as? String ?? "")
            let company = scrubProfessionalText(detail["company"] as? String ?? "")
            let html = detail["html_url"] as? String ?? "https://github.com/\(login)"
            var work: [String] = []
            let reposURL = URL(string: "https://api.github.com/users/\(login)/repos?sort=updated&per_page=\(depth == .quick ? 3 : 10)")!
            var repoReq = URLRequest(url: reposURL)
            repoReq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            repoReq.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
            if let repoData = try? await fetch(repoReq), let repos = try? JSONSerialization.jsonObject(with: repoData) as? [[String: Any]] {
                work = repos.compactMap { clean($0["name"] as? String) }.filter { !$0.isEmpty }
            }
            profiles.append(PublicProfile(source: "GitHub", sourceURL: html, name: publishedName, role: bio, organization: company, publishedWork: work, evidence: ["GitHub public profile", "Published repositories"], note: "Possible name match; identity not confirmed."))
        }
        return profiles
    }

    private func searchWikidata(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://www.wikidata.org/w/api.php?action=wbsearchentities&search=\(q)&language=en&format=json&limit=\(min(limit, 50))")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let items = obj["search"] as? [[String: Any]] else { return [] }
        return items.prefix(limit).compactMap { item in
            guard let label = clean(item["label"] as? String), !label.isEmpty, namesLikelyMatch(search: name, candidate: label) else { return nil }
            let id = item["id"] as? String ?? ""
            let description = scrubProfessionalText(item["description"] as? String ?? "")
            let url = "https://www.wikidata.org/wiki/\(id)"
            return PublicProfile(source: "Wikidata", sourceURL: url, name: label, role: description, evidence: ["Wikidata public entity search"], note: "Description is source-provided and may be historical or incomplete.")
        }
    }

    private func searchGitLab(name: String, limit: Int) async throws -> [PublicProfile] {
        // GitLab.com now requires sign-in for user search, and ReyScrape uses no API keys.
        throw SearchNetworkError.unavailable("GitLab.com no longer allows user search without signing in.")
    }

    private func searchStackOverflow(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://api.stackexchange.com/2.3/users?pagesize=\(min(limit, 20))&order=desc&sort=reputation&inname=\(q)&site=stackoverflow")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let items = obj["items"] as? [[String: Any]] else { return [] }
        return items.prefix(limit).compactMap { item in
            let candidate = decodeEntities(clean(item["display_name"] as? String) ?? "")
            guard !candidate.isEmpty, namesLikelyMatch(search: name, candidate: candidate) else { return nil }
            let link = item["link"] as? String ?? "https://stackoverflow.com/users"
            let rep = item["reputation"] as? Int ?? 0
            return PublicProfile(source: "Stack Overflow", sourceURL: link, name: candidate, role: "Stack Overflow contributor · reputation \(rep)", evidence: ["Stack Exchange public API"], note: "Possible name match; identity not confirmed.")
        }
    }

    private func searchWikipedia(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = ("\"" + name + "\"").addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://en.wikipedia.org/w/api.php?action=query&list=search&srsearch=\(q)&srlimit=\(min(limit, 20))&format=json&utf8=1")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let query = obj["query"] as? [String: Any], let items = query["search"] as? [[String: Any]] else { return [] }
        return items.prefix(limit).compactMap { item in
            let title = clean(item["title"] as? String) ?? ""
            guard !title.isEmpty, namesLikelyMatch(search: name, candidate: title) else { return nil }
            let pageid = item["pageid"] as? Int ?? 0
            let snippet = scrubProfessionalText(item["snippet"] as? String ?? "")
            let url = pageid > 0 ? "https://en.wikipedia.org/?curid=\(pageid)" : "https://en.wikipedia.org/wiki/\(title.replacingOccurrences(of: " ", with: "_"))"
            return PublicProfile(source: "Wikipedia", sourceURL: url, name: title, role: snippet, evidence: ["Wikipedia public search"], note: "Public encyclopedia result; verify identity and recency.")
        }
    }

    private func searchORCID(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://pub.orcid.org/v3.0/expanded-search/?q=\(q)&rows=\(min(limit, 20))")!
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let items = (obj["expanded-result"] as? [[String: Any]]) ?? (obj["result"] as? [[String: Any]]) ?? []
        return items.prefix(limit).compactMap { item in
            let given = clean(item["given-names"] as? String) ?? ""
            let family = clean(item["family-names"] as? String) ?? ""
            let display = clean(item["credit-name"] as? String) ?? [given, family].filter { !$0.isEmpty }.joined(separator: " ")
            guard !display.isEmpty, namesLikelyMatch(search: name, candidate: display) else { return nil }
            let orcid = clean(item["orcid-id"] as? String) ?? clean((item["orcid-identifier"] as? [String: Any])?["path"] as? String) ?? ""
            guard !orcid.isEmpty else { return nil }
            let institution = scrubProfessionalText(item["institution-name"] as? String ?? "")
            return PublicProfile(source: "ORCID", sourceURL: "https://orcid.org/\(orcid)", name: display, organization: institution, evidence: ["ORCID public registry"], note: "Researcher registry entry; identity still requires source verification.")
        }
    }

    private func searchOpenAlex(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://api.openalex.org/authors?search=\(q)&per-page=\(min(limit, 20))")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let items = obj["results"] as? [[String: Any]] else { return [] }
        return items.prefix(limit).compactMap { item in
            let display = clean(item["display_name"] as? String) ?? ""
            guard !display.isEmpty, namesLikelyMatch(search: name, candidate: display) else { return nil }
            let id = item["id"] as? String ?? ""
            let works = item["works_count"] as? Int ?? 0
            var org = ""
            if let institutions = item["last_known_institutions"] as? [[String: Any]], let first = institutions.first { org = scrubProfessionalText(first["display_name"] as? String ?? "") }
            if org.isEmpty, let inst = item["last_known_institution"] as? [String: Any] { org = scrubProfessionalText(inst["display_name"] as? String ?? "") }
            return PublicProfile(source: "OpenAlex", sourceURL: id, name: display, role: works > 0 ? "Research author · \(works) indexed works" : "Research author", organization: org, evidence: ["OpenAlex public author index"], note: "Bibliographic identity candidate; verify against works and affiliations.")
        }
    }

    private func searchSemanticScholar(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://api.semanticscholar.org/graph/v1/author/search?query=\(q)&limit=\(min(limit, 20))&fields=name,affiliations,paperCount,url")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let items = obj["data"] as? [[String: Any]] else { return [] }
        return items.prefix(limit).compactMap { item in
            let display = clean(item["name"] as? String) ?? ""
            guard !display.isEmpty, namesLikelyMatch(search: name, candidate: display) else { return nil }
            let paperCount = item["paperCount"] as? Int ?? 0
            let affiliations = (item["affiliations"] as? [String] ?? []).map(scrubProfessionalText).filter { !$0.isEmpty }
            let url = item["url"] as? String ?? "https://www.semanticscholar.org/author/\(item["authorId"] ?? "")"
            return PublicProfile(source: "Semantic Scholar", sourceURL: url, name: display, role: paperCount > 0 ? "Research author · \(paperCount) papers" : "Research author", organization: affiliations.prefix(3).joined(separator: " · "), evidence: ["Semantic Scholar public author index"], note: "Bibliographic identity candidate; verify source works and affiliations.")
        }
    }

    private func searchCrossref(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://api.crossref.org/works?query.author=\(q)&rows=\(min(limit, 20))&select=DOI,title,author,URL,publisher")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let message = obj["message"] as? [String: Any], let items = message["items"] as? [[String: Any]] else { return [] }
        var output: [PublicProfile] = []
        for item in items.prefix(limit) {
            let title = (item["title"] as? [String])?.first ?? ""
            let sourceURL = item["URL"] as? String ?? ""
            let publisher = scrubProfessionalText(item["publisher"] as? String ?? "")
            let authors = item["author"] as? [[String: Any]] ?? []
            for author in authors {
                let display = [clean(author["given"] as? String) ?? "", clean(author["family"] as? String) ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
                guard !display.isEmpty, namesLikelyMatch(search: name, candidate: display) else { continue }
                output.append(PublicProfile(source: "Crossref", sourceURL: sourceURL, name: display, organization: publisher, publishedWork: title.isEmpty ? [] : [scrubProfessionalText(title)], evidence: ["Crossref DOI metadata"], note: "Publication metadata match; names can be non-unique."))
                break
            }
        }
        return output
    }

    private func searchArxiv(name: String, limit: Int) async throws -> [PublicProfile] {
        let query = "au:\"\(name)\""
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let url = URL(string: "https://export.arxiv.org/api/query?search_query=\(q)&start=0&max_results=\(min(limit, 20))")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let xml = String(data: data, encoding: .utf8) else { return [] }
        let entries = matches(xml, pattern: #"(?is)<entry>(.*?)</entry>"#, group: 1)
        var output: [PublicProfile] = []
        for entry in entries {
            let title = scrubProfessionalText(firstMatch(entry, pattern: #"(?is)<title>(.*?)</title>"#) ?? "")
            let url = clean(firstMatch(entry, pattern: #"(?is)<id>(.*?)</id>"#)) ?? "https://arxiv.org"
            let authors = matches(entry, pattern: #"(?is)<author>.*?<name>(.*?)</name>.*?</author>"#, group: 1).map { stripTags(decodeEntities($0)) }
            guard let display = authors.first(where: { namesLikelyMatch(search: name, candidate: $0) }) else { continue }
            output.append(PublicProfile(source: "arXiv", sourceURL: url, name: display, role: "Research author", publishedWork: title.isEmpty ? [] : [title], evidence: ["arXiv public metadata"], note: "Publication metadata match; names can be non-unique."))
        }
        return output
    }

    private func searchInternetArchive(name: String, limit: Int) async throws -> [PublicProfile] {
        let query = "creator:\"\(name)\""
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let url = URL(string: "https://archive.org/advancedsearch.php?q=\(q)&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&rows=\(min(limit, 20))&page=1&output=json")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let response = obj["response"] as? [String: Any], let docs = response["docs"] as? [[String: Any]] else { return [] }
        return docs.prefix(limit).compactMap { doc in
            let creator = stringValue(doc["creator"])
            guard !creator.isEmpty, namesLikelyMatch(search: name, candidate: creator) else { return nil }
            let title = scrubProfessionalText(stringValue(doc["title"]))
            let identifier = clean(doc["identifier"] as? String) ?? ""
            let url = identifier.isEmpty ? "https://archive.org" : "https://archive.org/details/\(identifier)"
            return PublicProfile(source: "Internet Archive", sourceURL: url, name: creator, publishedWork: title.isEmpty ? [] : [title], evidence: ["Internet Archive public metadata"], note: "Archive metadata match; creator fields can be broad or historical.")
        }
    }

    private func searchOpenLibrary(name: String, limit: Int) async throws -> [PublicProfile] {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = URL(string: "https://openlibrary.org/search/authors.json?q=\(q)&limit=\(min(limit, 20))")!
        var req = URLRequest(url: url)
        req.setValue(apiUserAgent, forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let docs = obj["docs"] as? [[String: Any]] else { return [] }
        return docs.prefix(limit).compactMap { doc in
            let display = clean(doc["name"] as? String) ?? ""
            guard !display.isEmpty, namesLikelyMatch(search: name, candidate: display) else { return nil }
            let key = clean(doc["key"] as? String) ?? ""
            let top = (doc["top_work"] as? String).map(scrubProfessionalText) ?? ""
            let count = doc["work_count"] as? Int ?? 0
            let url = key.isEmpty ? "https://openlibrary.org/authors" : "https://openlibrary.org/authors/\(key)"
            return PublicProfile(source: "Open Library", sourceURL: url, name: display, role: count > 0 ? "Author · \(count) catalogued works" : "Author", publishedWork: top.isEmpty ? [] : [top], evidence: ["Open Library public author index"], note: "Public catalogue match; names may refer to different authors.")
        }
    }

    private func searchEngine(_ source: SourceKind, name: String, limit: Int) async throws -> [SearchResult] {
        guard source.isWebEngine else { return [] }
        let variants = searchQueryVariants(name: name)
        var all: [SearchResult] = []
        var nextRank = 1
        for query in variants.prefix(depth.queryVariantLimit) {
            if Task.isCancelled { throw CancellationError() }
            let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
            let url: URL
            switch source {
            case .google: url = URL(string: "https://www.google.com/search?q=\(encoded)&num=10&hl=en")!
            case .bing: url = URL(string: "https://www.bing.com/search?q=\(encoded)&count=10")!
            case .duckduckgo: url = URL(string: "https://html.duckduckgo.com/html/?q=\(encoded)")!
            case .brave: url = URL(string: "https://search.brave.com/search?q=\(encoded)&source=web")!
            case .yahoo: url = URL(string: "https://search.yahoo.com/search?p=\(encoded)")!
            case .mojeek: url = URL(string: "https://www.mojeek.com/search?q=\(encoded)")!
            default: return []
            }
            var req = URLRequest(url: url)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
            let data = try await fetch(req)
            guard let html = String(data: data, encoding: .utf8) else { continue }
            let parsed: [SearchResult]
            switch source {
            case .google: parsed = parseGoogle(html)
            case .bing: parsed = parseBing(html)
            case .duckduckgo: parsed = parseDuckDuckGo(html)
            case .brave, .yahoo, .mojeek: parsed = parseGenericSearch(html, source: source)
            default: parsed = []
            }
            // A bot check is reported as such; ReyScrape does not try to get past it.
            if parsed.isEmpty, looksLikeChallenge(html) { throw SearchNetworkError.challenged(source.rawValue) }
            for item in parsed where safeResultURL(item.url) {
                all.append(SearchResult(source: source, title: item.title, url: item.url, snippet: item.snippet, rank: nextRank, collectedAt: item.collectedAt, identityScore: resultIdentityScore(item, searchedName: name)))
                nextRank += 1
                if all.count >= limit { break }
            }
            if all.count >= limit { break }
        }
        return Array(dedupeResults(all).prefix(limit))
    }

    private func searchQueryVariants(name: String) -> [String] {
        [
            "\"\(name)\" professional profile portfolio",
            "\"\(name)\" site:linkedin.com/in OR site:github.com OR site:gitlab.com OR site:stackoverflow.com/users",
            "\"\(name)\" site:orcid.org OR site:openalex.org OR site:semanticscholar.org OR site:researchgate.net OR site:scholar.google.com",
            "\"\(name)\" site:medium.com OR site:dev.to OR site:kaggle.com OR site:substack.com OR site:youtube.com"
        ]
    }

    private func profileFromPage(result: SearchResult, searchedName: String) async throws -> PublicProfile? {
        guard let url = URL(string: result.url), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        let data = try await fetch(req)
        guard data.count <= 3_000_000, let html = String(data: data, encoding: .utf8) else { return nil }

        let jsonLD = matches(html, pattern: #"(?is)<script[^>]+type=[\"']application/ld\+json[\"'][^>]*>(.*?)</script>"#, group: 1).prefix(20)
        var bestName = ""
        var role = ""
        var org = ""
        var skills: [String] = []
        for block in jsonLD {
            guard let d = block.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: d) else { continue }
            let persons = findPersonObjects(object, depth: 0)
            for person in persons {
                let candidate = clean(person["name"] as? String) ?? ""
                guard !candidate.isEmpty, namesLikelyMatch(search: searchedName, candidate: candidate) else { continue }
                bestName = candidate
                role = scrubProfessionalText(stringValue(person["jobTitle"]))
                org = scrubProfessionalText(namedValue(person["worksFor"]))
                skills = stringArray(person["knowsAbout"]).map(scrubProfessionalText).filter { !$0.isEmpty }
                break
            }
            if !bestName.isEmpty { break }
        }

        if bestName.isEmpty {
            let title = decodeEntities(firstMatch(html, pattern: #"(?is)<title[^>]*>(.*?)</title>"#) ?? result.title)
            guard namesLikelyMatch(search: searchedName, candidate: title) else { return nil }
            bestName = searchedName
            role = scrubProfessionalText(metaContent(html, property: "og:description") ?? result.snippet)
        }

        guard !bestName.isEmpty else { return nil }
        return PublicProfile(source: result.source.rawValue + " result", sourceURL: result.url, name: bestName, role: role, organization: org, skills: Array(Set(skills)).sorted(), evidence: ["Search result", "Public page metadata"], note: "Automatically extracted from accessible public metadata; verify against the source page.")
    }

    private func fetch(_ request: URLRequest) async throws -> Data {
        if Task.isCancelled { throw CancellationError() }
        var (data, response) = try await session.data(for: request)
        if Task.isCancelled { throw CancellationError() }
        // Rate limited: honour a short Retry-After once, then report it.
        if let first = response as? HTTPURLResponse, [429, 503].contains(first.statusCode) {
            let wait = Double(first.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 2
            if wait <= 8 {
                try await Task.sleep(for: .seconds(max(wait, 1)))
                (data, response) = try await session.data(for: request)
                if Task.isCancelled { throw CancellationError() }
            }
        }
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200...299).contains(http.statusCode) else {
            if [401, 403, 429].contains(http.statusCode) { throw SearchNetworkError.blocked(http.statusCode) }
            throw SearchNetworkError.http(http.statusCode)
        }
        return data
    }

    private func parseGoogle(_ html: String) -> [SearchResult] {
        let hrefs = matches(html, pattern: #"(?i)<a[^>]+href=[\"'](?:/url\?q=|https://www\.google\.com/url\?q=)(https?[^&\"']+)"#, group: 1)
        var rank = 0
        return hrefs.compactMap { raw in
            guard let decoded = raw.removingPercentEncoding, safeResultURL(decoded) else { return nil }
            rank += 1
            return SearchResult(source: .google, title: hostTitle(decoded), url: decoded, snippet: "Google search result", rank: rank)
        }
    }

    private func parseBing(_ html: String) -> [SearchResult] {
        let blocks = matches(html, pattern: #"(?is)<li[^>]*class=[\"'][^\"']*b_algo[^\"']*[\"'][^>]*>(.*?)</li>"#, group: 1)
        var results: [SearchResult] = []
        for block in blocks {
            guard let rawURL = firstMatch(block, pattern: #"(?is)<h2[^>]*>\s*<a[^>]+href=[\"'](https?[^\"']+)"#) else { continue }
            let titleHTML = firstMatch(block, pattern: #"(?is)<h2[^>]*>\s*<a[^>]*>(.*?)</a>"#) ?? hostTitle(rawURL)
            let snippetHTML = firstMatch(block, pattern: #"(?is)<p>(.*?)</p>"#) ?? ""
            let title = stripTags(decodeEntities(titleHTML))
            let snippet = scrubProfessionalText(stripTags(decodeEntities(snippetHTML)))
            guard safeResultURL(rawURL) else { continue }
            results.append(SearchResult(source: .bing, title: title, url: rawURL, snippet: snippet, rank: results.count + 1))
        }
        return results
    }

    private func parseDuckDuckGo(_ html: String) -> [SearchResult] {
        let anchors = matches(html, pattern: #"(?is)<a[^>]+class=[\"'][^\"']*result__a[^\"']*[\"'][^>]+href=[\"']([^\"']+)[\"'][^>]*>(.*?)</a>"#, groups: [1, 2])
        var results: [SearchResult] = []
        for parts in anchors {
            guard parts.count >= 2 else { continue }
            var rawURL = decodeEntities(parts[0])
            if rawURL.hasPrefix("//") { rawURL = "https:" + rawURL }
            if let components = URLComponents(string: rawURL), components.host?.contains("duckduckgo.com") == true,
               let value = components.queryItems?.first(where: { $0.name == "uddg" })?.value {
                rawURL = value
            }
            guard safeResultURL(rawURL) else { continue }
            let title = stripTags(decodeEntities(parts[1]))
            results.append(SearchResult(source: .duckduckgo, title: title, url: rawURL, snippet: "DuckDuckGo search result", rank: results.count + 1))
        }
        return results
    }

    private func parseGenericSearch(_ html: String, source: SourceKind) -> [SearchResult] {
        let anchors = matches(html, pattern: #"(?is)<a[^>]+href=[\"'](https?://[^\"']+)[\"'][^>]*>(.*?)</a>"#, groups: [1, 2])
        var results: [SearchResult] = []
        let ownHosts = ["google.", "bing.com", "duckduckgo.com", "brave.com", "search.yahoo.com", "r.search.yahoo.com", "mojeek.com"]
        for parts in anchors {
            guard parts.count >= 2 else { continue }
            var rawURL = decodeEntities(parts[0])
            let title = stripTags(decodeEntities(parts[1]))
            if let yahoo = unwrapYahoo(rawURL) { rawURL = yahoo }
            guard title.count >= 3, safeResultURL(rawURL), let host = URL(string: rawURL)?.host?.lowercased() else { continue }
            if ownHosts.contains(where: { host.contains($0) }) { continue }
            results.append(SearchResult(source: source, title: title, url: rawURL, snippet: source.rawValue + " search result", rank: results.count + 1))
            if results.count >= 20 { break }
        }
        return results
    }

    private func unwrapYahoo(_ raw: String) -> String? {
        guard raw.contains("r.search.yahoo.com") else { return nil }
        if let range = raw.range(of: "/RU=") {
            let rest = raw[range.upperBound...]
            let encoded = rest.split(separator: "/").first.map(String.init) ?? ""
            return encoded.removingPercentEncoding
        }
        return nil
    }

    private func dedupeResults(_ input: [SearchResult]) -> [SearchResult] {
        var seen = Set<String>()
        return input.filter { item in
            let key = canonicalURL(item.url)
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private func dedupeProfiles(_ input: [PublicProfile]) -> [PublicProfile] {
        var seen = Set<String>()
        return input.filter { profile in
            let key = profile.source.lowercased() + "|" + canonicalURL(profile.sourceURL) + "|" + profile.name.lowercased()
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private func buildAnalysis(query: String, profiles: [PublicProfile], results: [SearchResult], stopped: Bool) -> AnalysisSummary {
        let roles = topValues(profiles.map(\.role), max: 5)
        let orgs = topValues(profiles.map(\.organization), max: 5)
        let skills = topValues(profiles.flatMap(\.skills), max: 8)
        let sources = SourceKind.allCases.compactMap { source -> String? in
            let resultCount = results.filter { $0.source == source }.count
            let profileCount = profiles.filter { $0.source.localizedCaseInsensitiveContains(source.rawValue) }.count
            let count = resultCount + profileCount
            return count > 0 ? "\(source.rawValue): \(count) items" : nil
        }

        let engineBreakdown = SourceKind.allCases.filter(\.isWebEngine).compactMap { engine -> String? in
            let items = results.filter { $0.source == engine }
            guard !items.isEmpty else { return nil }
            let domains = Set(items.compactMap { URL(string: $0.url)?.host?.replacingOccurrences(of: "www.", with: "") })
            let highConfidence = items.filter { $0.identityScore >= 70 }.count
            return "\(engine.rawValue): \(items.count) results across \(domains.count) domains; \(highConfidence) strong name matches"
        }

        func repeated(_ values: [String], label: String, minimum: Int = 2) -> [String] {
            var counts: [String: Int] = [:]
            var display: [String: String] = [:]
            for raw in values {
                let value = scrubProfessionalText(raw)
                guard !value.isEmpty, value != "[contact omitted]" else { continue }
                let key = value.lowercased()
                counts[key, default: 0] += 1
                display[key] = value
            }
            return counts.filter { $0.value >= minimum }.sorted { $0.value > $1.value }.prefix(5).compactMap { key, count in
                guard let value = display[key] else { return nil }
                return "\(label) corroborated by \(count) records: \(value)"
            }
        }

        var corroborated = repeated(profiles.map(\.role), label: "Role / description")
        corroborated += repeated(profiles.map(\.organization), label: "Organization")
        corroborated += repeated(profiles.flatMap(\.skills), label: "Skill")

        let domainEngines: [String: Set<SourceKind>] = results.reduce(into: [:]) { partial, result in
            guard let host = URL(string: result.url)?.host?.replacingOccurrences(of: "www.", with: "") else { return }
            partial[host, default: []].insert(result.source)
        }
        corroborated += domainEngines.filter { $0.value.count >= 2 }.sorted { $0.value.count > $1.value.count }.prefix(5).map { domain, engines in
            "Domain appears across \(engines.count) search engines: \(domain)"
        }

        var contradictions: [String] = []
        let nonEmptyRoles = Set(profiles.map { scrubProfessionalText($0.role).lowercased() }.filter { !$0.isEmpty })
        let nonEmptyOrgs = Set(profiles.map { scrubProfessionalText($0.organization).lowercased() }.filter { !$0.isEmpty })
        if nonEmptyRoles.count > 1 { contradictions.append("Different role/descriptions were published across matched records; this may reflect career changes or same-name people.") }
        if nonEmptyOrgs.count > 1 { contradictions.append("Different organizations were published across matched records; verify dates and identity before combining them.") }
        if results.contains(where: { $0.identityScore < 50 }) { contradictions.append("Some search results have weak name-context matching and should be treated as leads, not identity evidence.") }

        let distinctNames = Set(profiles.map { normalizeName($0.name) }).filter { !$0.isEmpty }
        let ambiguity: String
        if distinctNames.count > 1 {
            ambiguity = "Multiple published name variants were found. Treat every profile as a possible match, not a confirmed identity."
        } else if profiles.count > 1 {
            ambiguity = "Several source records match the name. Same-name people may be mixed; verify each source manually."
        } else {
            ambiguity = "A matching name does not prove identity. Verify source pages before relying on the report."
        }
        let headline: String
        if stopped { headline = "Stopped with \(profiles.count) structured records and \(results.count) search results." }
        else if profiles.isEmpty && results.isEmpty { headline = "No supported public professional matches were collected." }
        else { headline = "Collected \(profiles.count) structured records and \(results.count) deduplicated search results for “\(query)”." }
        return AnalysisSummary(
            headline: headline,
            ambiguity: ambiguity,
            commonRoles: roles,
            commonOrganizations: orgs,
            commonSkills: skills,
            sourceCoverage: sources,
            corroboratedFindings: Array(corroborated.prefix(10)),
            contradictions: contradictions,
            engineBreakdown: engineBreakdown,
            caveats: [
                "Public-data coverage is not exhaustive and may be outdated.",
                "Search engines and public APIs may rate-limit, block automation or change response formats.",
                "Search-result confidence is a name/context heuristic, not identity verification.",
                "No CAPTCHA, login, paywall or anti-bot controls are bypassed.",
                "Contact details, precise location, family data and sensitive attributes are intentionally excluded."
            ]
        )
    }

    private func resultIdentityScore(_ result: SearchResult, searchedName: String) -> Int {
        let normalizedFull = normalizeName(searchedName)
        let tokens = normalizedFull.split(separator: " ").map(String.init).filter { $0.count > 1 }
        let title = normalizeName(result.title)
        let snippet = normalizeName(result.snippet)
        let urlText = normalizeName(result.url.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " "))
        var score = 0
        if !normalizedFull.isEmpty && title.contains(normalizedFull) { score += 60 }
        if !normalizedFull.isEmpty && snippet.contains(normalizedFull) { score += 25 }
        let titleHits = tokens.filter { title.contains($0) }.count
        let snippetHits = tokens.filter { snippet.contains($0) }.count
        let urlHits = tokens.filter { urlText.contains($0) }.count
        if !tokens.isEmpty {
            score += Int((Double(titleHits) / Double(tokens.count)) * 25)
            score += Int((Double(snippetHits) / Double(tokens.count)) * 15)
            score += Int((Double(urlHits) / Double(tokens.count)) * 10)
        }
        return min(score, 100)
    }

    func exportTextURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-\(safeFilename(personName))-report.txt")
        try? textReport().write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func exportJSONURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-\(safeFilename(personName))-report.json")
        let snapshot = SearchSnapshot(id: UUID(), createdAt: Date(), query: personName, depth: depth, searchResults: searchResults, profiles: profiles, analysis: analysis)
        let bundle = ReportExport(report: snapshot, authorizedImports: imports)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(bundle) { try? data.write(to: url) }
        return url
    }

    func exportHTMLURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-\(safeFilename(personName))-report.html")
        try? htmlReport().write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func exportMarkdownURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-\(safeFilename(personName))-report.md")
        try? markdownReport().write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func exportCSVURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-\(safeFilename(personName))-search-results.csv")
        var rows = ["source,rank,match_score,title,url,snippet,collected_at"]
        for r in searchResults {
            rows.append([r.source.rawValue, String(r.rank), String(r.identityScore), r.title, r.url, r.snippet, ISO8601DateFormatter().string(from: r.collectedAt)].map(csvEscape).joined(separator: ","))
        }
        try? rows.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func markdownReport() -> String {
        var out = "# ReyScrape 3.1 report: \(personName)\n\n"
        out += "**Generated:** \(Date().formatted())  \n**Depth:** \(depth.rawValue)\n\n"
        out += "## Analysis\n\n\(analysis.headline)\n\n\(analysis.ambiguity)\n\n"
        if !analysis.corroboratedFindings.isEmpty { out += "### Corroborated findings\n" + analysis.corroboratedFindings.map { "- \($0)" }.joined(separator: "\n") + "\n\n" }
        if !analysis.contradictions.isEmpty { out += "### Conflicts / uncertainty\n" + analysis.contradictions.map { "- \($0)" }.joined(separator: "\n") + "\n\n" }
        out += "## Web-search evidence\n\n"
        for r in searchResults { out += "- **[\(r.source.rawValue) #\(r.rank)]** [\(r.title.isEmpty ? r.url : r.title)](\(r.url)) — match \(r.identityScore)%\n  - \(r.snippet)\n" }
        out += "\n## Structured public records\n\n"
        for p in profiles { out += "### \(p.name) — \(p.source)\n- Source: \(p.sourceURL)\n- Role: \(p.role)\n- Organization: \(p.organization)\n- Published work: \(p.publishedWork.joined(separator: ", "))\n- Note: \(p.note)\n\n" }
        if !imports.isEmpty {
            out += "## Authorized private imports\n\n"
            for item in imports { out += "### \(item.filename)\nImported \(item.importedAt.formatted()) · \(item.byteCount) bytes\n\n```text\n\(item.text)\n```\n\n" }
        }
        return out
    }

    private func textReport() -> String {
        var out = "REYSCRAPE 3.1 — UNIFIED PUBLIC RESEARCH REPORT\n"
        out += "Query: \(personName)\nGenerated: \(Date().formatted())\n\n"
        out += "CROSS-SOURCE ANALYSIS\n"
        out += analysis.headline + "\n" + analysis.ambiguity + "\n"
        if !analysis.engineBreakdown.isEmpty { out += "Search coverage:\n" + analysis.engineBreakdown.map { "- \($0)" }.joined(separator: "\n") + "\n" }
        if !analysis.corroboratedFindings.isEmpty { out += "Corroborated findings:\n" + analysis.corroboratedFindings.map { "- \($0)" }.joined(separator: "\n") + "\n" }
        if !analysis.contradictions.isEmpty { out += "Conflicts / uncertainty:\n" + analysis.contradictions.map { "- \($0)" }.joined(separator: "\n") + "\n" }
        if !analysis.commonRoles.isEmpty { out += "Common roles/descriptions: \(analysis.commonRoles.joined(separator: ", "))\n" }
        if !analysis.commonOrganizations.isEmpty { out += "Common organizations: \(analysis.commonOrganizations.joined(separator: ", "))\n" }
        if !analysis.commonSkills.isEmpty { out += "Common reported skills: \(analysis.commonSkills.joined(separator: ", "))\n" }
        out += "\n"

        if includeSearchResultURLs {
            out += "WEB-SEARCH EVIDENCE\n"
            if searchResults.isEmpty { out += "No search-engine results were retained.\n\n" }
            for result in searchResults {
                out += "[\(result.source.rawValue) #\(result.rank)] \(result.title)\n"
                out += "Match heuristic: \(result.identityScore)%\n"
                out += "Collected: \(result.collectedAt.formatted())\n"
                out += "URL: \(result.url)\n"
                if !result.snippet.isEmpty { out += "Snippet: \(result.snippet)\n" }
                out += "\n"
            }
        }

        out += "STRUCTURED PUBLIC RECORDS\n"
        for profile in profiles {
            out += "[\(profile.source)] \(profile.name)\n"
            if !profile.role.isEmpty { out += "Role/description: \(profile.role)\n" }
            if !profile.organization.isEmpty { out += "Organization: \(profile.organization)\n" }
            if !profile.skills.isEmpty { out += "Reported skills: \(profile.skills.joined(separator: ", "))\n" }
            if !profile.publishedWork.isEmpty { out += "Published work: \(profile.publishedWork.joined(separator: ", "))\n" }
            out += "Source: \(profile.sourceURL)\nNote: \(profile.note)\n\n"
        }
        if !imports.isEmpty {
            out += "AUTHORIZED PRIVATE IMPORTS\n"
            out += "User-supplied evidence imported locally; ReyScrape does not fetch private accounts.\n"
            for item in imports {
                out += "[\(item.filename)] imported \(item.importedAt.formatted()) · \(item.byteCount) bytes\n"
                out += item.text + "\n\n"
            }
        }
        out += "LIMITS\n" + analysis.caveats.map { "- \($0)" }.joined(separator: "\n")
        return out
    }

    private func htmlReport() -> String {
        let profileHTML = profiles.map { profile in
            "<section><small>\(esc(profile.source))</small><h2>\(esc(profile.name))</h2>" +
            (profile.role.isEmpty ? "" : "<p><b>Role / description</b><br>\(esc(profile.role))</p>") +
            (profile.organization.isEmpty ? "" : "<p><b>Organization</b><br>\(esc(profile.organization))</p>") +
            (profile.skills.isEmpty ? "" : "<p><b>Reported skills</b><br>\(esc(profile.skills.joined(separator: ", ")))</p>") +
            (profile.publishedWork.isEmpty ? "" : "<p><b>Published work</b><br>\(esc(profile.publishedWork.joined(separator: ", ")))</p>") +
            "<p><a href=\"\(esc(profile.sourceURL))\">Source</a></p><p class=\"muted\">\(esc(profile.note))</p></section>"
        }.joined()
        let resultsHTML = includeSearchResultURLs ? searchResults.map { r in
            "<li><b>\(esc(r.source.rawValue)) #\(r.rank)</b> · match \(r.identityScore)%<br><a href=\"\(esc(r.url))\">\(esc(r.title.isEmpty ? r.url : r.title))</a><br><span class=\"muted\">\(esc(r.snippet))</span><br><small>Collected \(esc(r.collectedAt.formatted()))</small></li>"
        }.joined() : ""
        let importsHTML = imports.map { item in
            "<section><small>AUTHORIZED PRIVATE IMPORT</small><h2>\(esc(item.filename))</h2><p class=\"muted\">Imported \(esc(item.importedAt.formatted())) · \(item.byteCount) bytes</p><pre style=\"white-space:pre-wrap;overflow-wrap:anywhere\">\(esc(item.text))</pre></section>"
        }.joined()
        let caveats = analysis.caveats.map { "<li>\(esc($0))</li>" }.joined()
        let corroborated = analysis.corroboratedFindings.map { "<li>\(esc($0))</li>" }.joined()
        let conflicts = analysis.contradictions.map { "<li>\(esc($0))</li>" }.joined()
        let engines = analysis.engineBreakdown.map { "<li>\(esc($0))</li>" }.joined()
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ReyScrape report</title>
        <style>body{font:16px/1.6 -apple-system,system-ui,sans-serif;max-width:900px;margin:auto;padding:28px;background:#f6f5fb;color:#282238}h1{font-size:34px;line-height:1.15}section,.card{background:#fff;border:1px solid #e7e2f4;border-radius:18px;padding:22px;margin:18px 0}small{color:#6550d9;letter-spacing:.4px}.muted{color:#6c667a}a{color:#5840ce;overflow-wrap:anywhere}li{margin:12px 0}.warn{color:#9a5b00}@media(prefers-color-scheme:dark){body{background:#121118;color:#eee}section,.card{background:#1d1b26;border-color:#3a3448}.muted{color:#aaa2b8}.warn{color:#ffbf69}}</style></head><body>
        <small>REYSCRAPE 3.1 / UNIFIED PUBLIC RESEARCH</small><h1>\(esc(personName))</h1>
        <div class="card"><h2>Cross-source analysis</h2><p><b>\(esc(analysis.headline))</b></p><p class="warn">\(esc(analysis.ambiguity))</p>\(engines.isEmpty ? "" : "<h3>Search coverage</h3><ul>\(engines)</ul>")\(corroborated.isEmpty ? "" : "<h3>Corroborated findings</h3><ul>\(corroborated)</ul>")\(conflicts.isEmpty ? "" : "<h3>Conflicts / uncertainty</h3><ul>\(conflicts)</ul>")</div>
        \(includeSearchResultURLs ? "<div class=\"card\"><h2>Web-search evidence</h2><p class=\"muted\">Results remain in the report even when destination pages cannot be automatically read.</p><ol>\(resultsHTML)</ol></div>" : "")
        <div class="card"><h2>Structured public records</h2><p class="muted">Structured data from accessible public pages and supported public APIs.</p></div>
        \(profileHTML)
        \(importsHTML)
        <div class="card"><h2>Limits</h2><ul>\(caveats)</ul></div>
        <footer class="muted">Generated on-device. ReyScrape does not confirm identity and does not bypass access controls.</footer></body></html>
        """
    }

    private func saveSnapshot(query: String) {
        let snapshot = SearchSnapshot(id: UUID(), createdAt: Date(), query: query, depth: depth, searchResults: searchResults, profiles: profiles, analysis: analysis)
        history.insert(snapshot, at: 0)
        history = Array(history.prefix(20))
        if let data = try? JSONEncoder().encode(history) { UserDefaults.standard.set(data, forKey: historyKey) }
    }

    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: historyKey), let decoded = try? JSONDecoder().decode([SearchSnapshot].self, from: data) else { return }
        history = decoded
    }

    func restore(_ snapshot: SearchSnapshot) {
        personName = snapshot.query
        depth = snapshot.depth
        searchResults = snapshot.searchResults
        profiles = snapshot.profiles
        analysis = snapshot.analysis
        progress = 1
    }

    func clearHistory() {
        history = []
        UserDefaults.standard.removeObject(forKey: historyKey)
    }

    func importAuthorizedFile(_ url: URL) {
        guard authorizedImportConfirmed else {
            errorMessage = "Confirm that you own or are authorized to use the private file before importing it."
            return
        }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url, options: [.mappedIfSafe])
            guard data.count <= 2_000_000 else {
                errorMessage = "Import is limited to 2 MB per text/JSON/CSV file."
                return
            }
            guard let text = String(data: data, encoding: .utf8) else {
                errorMessage = "ReyScrape currently imports UTF-8 text, JSON and CSV files."
                return
            }
            imports.insert(ImportedEvidence(filename: url.lastPathComponent, byteCount: data.count, text: text), at: 0)
            imports = Array(imports.prefix(20))
            saveImports()
        } catch {
            errorMessage = "Could not import file: \(error.localizedDescription)"
        }
    }

    func removeImport(_ id: UUID) {
        imports.removeAll { $0.id == id }
        saveImports()
    }

    private func saveImports() {
        if let data = try? JSONEncoder().encode(imports) { UserDefaults.standard.set(data, forKey: importsKey) }
    }

    private func loadImports() {
        guard let data = UserDefaults.standard.data(forKey: importsKey), let decoded = try? JSONDecoder().decode([ImportedEvidence].self, from: data) else { return }
        imports = decoded
    }

    private func updateStatus(_ source: SourceKind, state: String, count: Int, detail: String) {
        if let index = statuses.firstIndex(where: { $0.source == source }) {
            statuses[index] = SourceStatus(source: source, state: state, count: count, detail: detail)
        }
    }

    private func status(for source: SourceKind) -> SourceStatus? { statuses.first { $0.source == source } }
    private func statusCount(_ source: SourceKind) -> Int { status(for: source)?.count ?? 0 }
}

struct SearchScreen: View {
    @ObservedObject var store: SearchStore
    let onScrape: (String) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    hero
                    searchCard
                    sourceCard
                    if store.running || store.progress > 0 { progressCard }
                    analysisCard
                    profilesCard
                    searchResultsCard
                    disclosureCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("ReyScrape")
            .navigationBarTitleDisplayMode(.inline)
            .alert("ReyScrape", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: { Text(store.errorMessage ?? "") }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("UNIFIED RESEARCH STUDIO").font(.caption.bold()).tracking(1.5).foregroundStyle(.indigo)
            Text("One name. Many public sources. One evidence report.").font(.title2.bold())
            Text("3.5 combines public-source intelligence with the original visual WebScraper engine, so discovery and structured extraction live in one app.").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var searchCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Person's name", text: $store.personName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.search)
                    .onSubmit { if !store.running { store.start() } }
                Picker("Depth", selection: $store.depth) {
                    ForEach(SearchDepth.allCases) { depth in Text(depth.rawValue).tag(depth) }
                }
                .pickerStyle(.segmented)
                Text(store.depth.subtitle).font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button {
                        store.start()
                    } label: {
                        Label(store.running ? "Searching…" : "Search all enabled sources", systemImage: "sparkle.magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.running)
                    if store.running {
                        Button(role: .destructive) { store.stop() } label: { Image(systemName: "stop.fill") }
                            .buttonStyle(.bordered)
                    }
                }
            }
        } label: { Label("Search", systemImage: "person.text.rectangle") }
    }

    private var sourceCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button("Enable all") { store.enabledSources = Set(SourceKind.allCases) }
                    Button("Core only") { store.enabledSources = Set(SourceKind.allCases.filter(\.quickEligible)) }
                    Spacer()
                    Text("\(store.enabledSources.count)/\(SourceKind.allCases.count)").font(.caption).foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                ForEach(SourceGroup.allCases) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.rawValue.uppercased()).font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
                        ForEach(SourceKind.allCases.filter { $0.group == group }) { source in
                            Button { store.toggle(source) } label: {
                                HStack {
                                    Image(systemName: source.icon).frame(width: 24)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(source.rawValue)
                                        if store.depth == .quick && !source.quickEligible { Text("Max only in Quick mode").font(.caption2).foregroundStyle(.secondary) }
                                    }
                                    Spacer()
                                    Image(systemName: store.enabledSources.contains(source) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(store.enabledSources.contains(source) ? .indigo : .secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        } label: { Label("Automatic sources", systemImage: "point.3.connected.trianglepath.dotted") }
    }

    private var progressCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                ProgressView(value: store.progress)
                HStack { Text("\(Int(store.progress * 100))%").monospacedDigit(); Spacer(); Text(store.elapsed.formatted(.number.precision(.fractionLength(1))) + "s").monospacedDigit() }
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(store.statuses) { item in
                    HStack(alignment: .top) {
                        Image(systemName: statusIcon(item.state)).foregroundStyle(statusColor(item.state)).frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.source.rawValue).font(.subheadline.bold())
                            Text(item.state + (item.count > 0 ? " · \(item.count)" : "")).font(.caption)
                            if !item.detail.isEmpty { Text(item.detail).font(.caption2).foregroundStyle(.secondary) }
                        }
                        Spacer()
                    }
                }
            }
        } label: { Label("Live extraction", systemImage: "waveform.path.ecg") }
    }

    private var analysisCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text(store.analysis.headline).font(.subheadline.bold())
                if !store.analysis.ambiguity.isEmpty { Text(store.analysis.ambiguity).font(.caption).foregroundStyle(.orange) }
                if !store.analysis.commonRoles.isEmpty { metric("Roles / descriptions", store.analysis.commonRoles) }
                if !store.analysis.commonOrganizations.isEmpty { metric("Organizations", store.analysis.commonOrganizations) }
                if !store.analysis.commonSkills.isEmpty { metric("Reported skills", store.analysis.commonSkills) }
                if !store.analysis.sourceCoverage.isEmpty { metric("Coverage", store.analysis.sourceCoverage) }
                if !store.analysis.engineBreakdown.isEmpty { metric("Search engines", store.analysis.engineBreakdown) }
                if !store.analysis.corroboratedFindings.isEmpty { metric("Corroborated findings", store.analysis.corroboratedFindings) }
                if !store.analysis.contradictions.isEmpty { metric("Conflicts / uncertainty", store.analysis.contradictions) }
            }
        } label: { Label("Local analysis", systemImage: "brain.head.profile") }
    }

    private func metric(_ title: String, _ values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary)
            Text(values.joined(separator: " · ")).font(.caption)
        }
    }

    private var profilesCard: some View {
        GroupBox {
            if store.profiles.isEmpty {
                Text("No structured records yet.").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(store.profiles) { profile in ProfileRow(profile: profile) }
                }
            }
        } label: { Label("Possible profile matches (\(store.profiles.count))", systemImage: "person.2.crop.square.stack") }
    }

    private var searchResultsCard: some View {
        GroupBox {
            if store.displayedSearchResults.isEmpty {
                Text("Web-search evidence will appear here when enabled engines return accessible results. Adjust the confidence filter in Settings if needed.").font(.caption).foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(store.displayedSearchResults) { result in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(result.source.rawValue).font(.caption.bold()).foregroundStyle(.indigo)
                                Text("#\(result.rank)").font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Text("match \(result.identityScore)%").font(.caption2.bold()).foregroundStyle(result.identityScore >= 70 ? .green : (result.identityScore >= 50 ? .orange : .secondary))
                            }
                            Text(result.title.isEmpty ? result.url : result.title).font(.subheadline.bold())
                            Text(result.url).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                            if !result.snippet.isEmpty { Text(result.snippet).font(.caption).lineLimit(3) }
                            HStack(spacing: 14) {
                                if let url = URL(string: result.url) { Link("Open source", destination: url).font(.caption.bold()) }
                                Button("Open in Web Scraper") { onScrape(result.url) }
                                    .font(.caption.bold())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                    }
                }
            }
        } label: { Label("Web-search evidence (\(store.displayedSearchResults.count)/\(store.searchResults.count))", systemImage: "globe") }
    }

    private var disclosureCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Public search + authorized local imports", systemImage: "checkmark.shield").font(.caption.bold())
            Text("Automatic search excludes contact details, precise locations, family information and sensitive attributes. Private evidence can only be imported locally when you confirm authorization. ReyScrape does not bypass sign-ins, CAPTCHAs, paywalls or anti-bot controls.").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func statusIcon(_ state: String) -> String {
        if state == "Done" { return "checkmark.circle.fill" }
        if state == "Paused" { return "exclamationmark.triangle.fill" }
        if state == "Blocked" { return "hand.raised.fill" }
        if state == "Unavailable" { return "nosign" }
        if state == "Stopped" { return "stop.circle.fill" }
        if state == "Off" || state == "Max only" { return "minus.circle" }
        if state == "Searching" || state == "Reading pages" { return "arrow.triangle.2.circlepath" }
        return "circle.dotted"
    }

    private func statusColor(_ state: String) -> Color {
        if state == "Done" { return .green }
        if state == "Paused" { return .orange }
        if state == "Blocked" { return .red.opacity(0.8) }
        if state == "Unavailable" { return .secondary }
        if state == "Stopped" { return .red }
        return .secondary
    }
}

struct ProfileRow: View {
    let profile: PublicProfile
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(profile.source).font(.caption.bold()).foregroundStyle(.indigo); Spacer(); Image(systemName: "questionmark.diamond").foregroundStyle(.orange) }
            Text(profile.name).font(.headline)
            if !profile.role.isEmpty { Text(profile.role).font(.subheadline) }
            if !profile.organization.isEmpty { Label(profile.organization, systemImage: "building.2").font(.caption) }
            if !profile.skills.isEmpty { Text("Skills: " + profile.skills.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary) }
            if !profile.publishedWork.isEmpty { Text("Published work: " + profile.publishedWork.prefix(6).joined(separator: ", ")).font(.caption).foregroundStyle(.secondary) }
            if let url = URL(string: profile.sourceURL) { Link("Open source", destination: url).font(.caption.bold()) }
            Text(profile.note).font(.caption2).foregroundStyle(.secondary)
            Divider()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReportsScreen: View {
    @ObservedObject var store: SearchStore
    @ObservedObject var scraperStore: WebScraperStore
    @State private var showImporter = false
    var body: some View {
        NavigationStack {
            List {
                if !store.profiles.isEmpty || !store.searchResults.isEmpty || !store.imports.isEmpty {
                    Section("Current report") {
                        Text(store.analysis.headline)
                        ShareLink(item: store.exportHTMLURL()) { Label("Export HTML report", systemImage: "safari") }
                        ShareLink(item: store.exportJSONURL()) { Label("Export JSON evidence", systemImage: "curlybraces") }
                        ShareLink(item: store.exportMarkdownURL()) { Label("Export Markdown", systemImage: "text.document") }
                        ShareLink(item: store.exportCSVURL()) { Label("Export search results CSV", systemImage: "tablecells") }
                        ShareLink(item: store.exportTextURL()) { Label("Export plain text", systemImage: "doc.plaintext") }
                    }
                }
                Section("Authorized private evidence") {
                    Toggle("I own or am authorized to use imported files", isOn: $store.authorizedImportConfirmed)
                    Button { showImporter = true } label: { Label("Import TXT / JSON / CSV", systemImage: "square.and.arrow.down") }
                        .disabled(!store.authorizedImportConfirmed)
                    Text("Imports stay local on this device and are never sent to search providers. They are included only in exports you choose to create.").font(.caption).foregroundStyle(.secondary)
                    ForEach(store.imports) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack { Text(item.filename).font(.headline); Spacer(); Button(role: .destructive) { store.removeImport(item.id) } label: { Image(systemName: "trash") } }
                            Text("\(item.byteCount) bytes · \(item.importedAt.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Web Scraper datasets") {
                    if scraperStore.datasets.isEmpty {
                        Text("Structured web extractions will appear here.").foregroundStyle(.secondary)
                    }
                    ForEach(scraperStore.datasets) { dataset in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(dataset.title).font(.headline)
                            Text("\(dataset.rows.count) rows · \(dataset.columns.count) columns · \(dataset.pageCount) page\(dataset.pageCount == 1 ? "" : "s")")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(dataset.sourceURL).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            HStack {
                                ShareLink(item: scraperStore.exportCSVURL(dataset)) { Label("CSV", systemImage: "tablecells") }
                                ShareLink(item: scraperStore.exportJSONURL(dataset)) { Label("JSON", systemImage: "curlybraces") }
                            }.font(.caption)
                        }
                    }
                    if !scraperStore.datasets.isEmpty {
                        Button("Clear scraper history", role: .destructive) { scraperStore.clearDatasets() }
                    }
                }
                Section("Saved runs") {
                    if store.history.isEmpty { Text("Completed searches are kept locally on this device.").foregroundStyle(.secondary) }
                    ForEach(store.history) { item in
                        Button { store.restore(item) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.query).font(.headline)
                                Text("\(item.depth.rawValue) · \(item.profiles.count) records · \(item.searchResults.count) web results")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(item.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if !store.history.isEmpty { Button("Clear history", role: .destructive) { store.clearHistory() } }
                }
            }
            .navigationTitle("Reports")
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .json, .commaSeparatedText], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls): if let url = urls.first { store.importAuthorizedFile(url) }
                case .failure(let error): store.errorMessage = "Import failed: \(error.localizedDescription)"
                }
            }
        }
    }
}

struct SettingsScreen: View {
    @ObservedObject var store: SearchStore
    @ObservedObject var scraperStore: WebScraperStore
    var body: some View {
        NavigationStack {
            Form {
                Section("Report & display") {
                    Toggle("Include web-result URLs", isOn: $store.includeSearchResultURLs)
                    Toggle("Analyze accessible result pages", isOn: $store.fetchPublicProfilePages)
                    Toggle("Sort high-confidence results first", isOn: $store.sortHighConfidenceFirst)
                    Picker("Minimum match score", selection: $store.minimumDisplayScore) {
                        Text("All").tag(0)
                        Text("25%+").tag(25)
                        Text("50%+").tag(50)
                        Text("70%+").tag(70)
                    }
                }
                Section("Safety") {
                    Toggle("Public professional scope", isOn: $store.safeProfessionalScope).disabled(true)
                    Text("Automatic discovery intentionally omits contact data, precise location, family relationships, sensitive traits and private/restricted content. Private files may be imported only with your authorization and remain local.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Web Scraper") {
                    Toggle("Auto-save scraper recipes", isOn: $scraperStore.autoSaveRecipes)
                    Stepper("Default max pages: \(scraperStore.defaultMaxPages)", value: $scraperStore.defaultMaxPages, in: 1...10)
                    Text("The browser uses an ephemeral data store. Visual picking and extraction run locally inside the loaded page. Multi-page static extraction uses normal HTTP requests and stops on blocks or challenges.").font(.caption).foregroundStyle(.secondary)
                }

                LocalModelsSection(models: LocalModelManager.shared)
                Section("Network behavior") {
                    LabeledContent("API keys", value: "None required")
                    LabeledContent("Rate limits", value: "Retry once, then report")
                    LabeledContent("Cookies", value: "Ephemeral")
                    LabeledContent("Bypass controls", value: "Never")
                    Text("All provider automation is best-effort. A provider can rate-limit, change its HTML/API, return a challenge or block the request; ReyScrape marks that source paused rather than evading it.").font(.caption).foregroundStyle(.secondary)
                }
                Section("About") {
                    LabeledContent("Version", value: "3.5 Unified Web · AI")
                    LabeledContent("Sources", value: "\(SourceKind.allCases.count)")
                    Text("ReyScrape is a local research and evidence-compilation tool. Public search results and source-provided claims can be incomplete, stale or belong to different people with the same name.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
        }
    }
}



enum ScrapeFieldKind: String, CaseIterable, Codable, Identifiable {
    case text = "Text"
    case link = "Link"
    case image = "Image"
    case attribute = "Attribute"
    var id: String { rawValue }
}

struct ScrapeField: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var selector: String
    var kind: ScrapeFieldKind
    var attribute: String
    var multiple: Bool

    init(name: String, selector: String, kind: ScrapeFieldKind = .text, attribute: String = "", multiple: Bool = false) {
        self.name = name
        self.selector = selector
        self.kind = kind
        self.attribute = attribute
        self.multiple = multiple
    }
}

struct ScrapeRecipe: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var rowSelector: String
    var fields: [ScrapeField]
    var nextSelector: String
    var maxPages: Int
    var createdAt = Date()
}

struct ScrapeDataset: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var sourceURL: String
    var createdAt = Date()
    var columns: [String]
    var rows: [[String]]
    var pageCount: Int
    var truncated: Bool
}

private struct JSScrapeResult: Decodable {
    var columns: [String]
    var rows: [[String]]
    var matchedRows: Int
    var truncated: Bool
    var nextURL: String?
}

private struct JSSuggestion: Decodable {
    struct Field: Decodable {
        var name: String?
        var selector: String?
        var kind: String?
        var attribute: String?
        var multiple: Bool?
    }
    var rowSelector: String
    var fields: [Field]
}

@MainActor
final class WebScraperStore: ObservableObject {
    @Published var address = ""
    @Published var currentTitle = "Web Scraper"
    @Published var rowSelector = "body"
    @Published var fields: [ScrapeField] = [ScrapeField(name: "Text", selector: ":scope")]
    @Published var nextSelector = "a[rel=\"next\"], link[rel=\"next\"]"
    @Published var maxPages = 1
    @Published var loading = false
    @Published var picking = false
    @Published var status = "Ready"
    @Published var lastError: String?
    @Published var datasets: [ScrapeDataset] = []
    @Published var recipes: [ScrapeRecipe] = []
    @Published var recipeName = ""
    @Published var autoSaveRecipes = true
    @Published var defaultMaxPages = 1 {
        didSet { UserDefaults.standard.set(defaultMaxPages, forKey: defaultPagesKey) }
    }
    @Published var fieldInspection: [String: Int] = [:]
    @Published var aiRequest = ""
    @Published var aiWorking = false
    var aiAvailability: (available: Bool, reason: String) { OnDeviceAI.availability }

    weak var webView: WKWebView?
    private var pendingURL: URL?
    private let recipesKey = "ReyScrape.webscraper.recipes.v1"
    private let datasetsKey = "ReyScrape.webscraper.datasets.v1"
    private let defaultPagesKey = "ReyScrape.webscraper.defaultPages.v1"
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 28
        config.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: config)
        let storedPages = UserDefaults.standard.integer(forKey: defaultPagesKey)
        defaultMaxPages = storedPages == 0 ? 1 : min(max(storedPages, 1), 10)
        maxPages = defaultMaxPages
        loadRecipes()
        loadDatasets()
    }

    func attach(_ webView: WKWebView) {
        self.webView = webView
        if let pendingURL {
            webView.load(URLRequest(url: pendingURL))
            self.pendingURL = nil
        } else if webView.url == nil {
            loadSample("catalog")
        }
    }

    func open(urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let candidate = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: candidate), ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            lastError = "Enter a valid public HTTP or HTTPS URL."
            return
        }
        address = url.absoluteString
        status = "Loading…"
        if let webView { webView.load(URLRequest(url: url)) }
        else { pendingURL = url }
    }

    func loadAddress() { open(urlString: address) }

    func loadSample(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "html") else {
            lastError = "Sample page is missing from this build."
            return
        }
        address = "Sample: " + name.capitalized
        status = "Loading sample…"
        if let webView { webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent()) }
        else { pendingURL = url }
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }

    func beginPicking() {
        guard let webView else { return }
        let selector = jsJSONString(rowSelector)
        webView.evaluateJavaScript("ReyScrape.setPicking(true, \(selector));")
        picking = true
        status = "Tap an element in the page"
    }

    func cancelPicking() {
        webView?.evaluateJavaScript("ReyScrape.setPicking(false, '');")
        picking = false
        status = "Picking cancelled"
    }

    func handlePicked(_ body: Any) {
        guard let dict = body as? [String: Any] else { return }
        let pickedRow = dict["rowSelector"] as? String ?? rowSelector
        let selector = dict["selector"] as? String ?? ":scope"
        let text = dict["text"] as? String ?? ""
        let kindText = dict["kind"] as? String ?? "text"
        let inferred = dict["inferred"] as? Bool ?? false
        if inferred || rowSelector == "body" { rowSelector = pickedRow }
        let baseName = inferredFieldName(text: text, fallback: "Column \(fields.count + 1)")
        let kind: ScrapeFieldKind = kindText == "image" ? .image : .text
        fields.append(ScrapeField(name: uniqueFieldName(baseName), selector: selector, kind: kind))
        picking = false
        status = "Added \(baseName)"
        inspect()
    }

    func autoDetect() { applySuggestion(script: "ReyScrape.suggest()", label: "Auto-detected repeated content") }
    func detectTable() { applySuggestion(script: "ReyScrape.table()", label: "Detected HTML table") }

    private func applySuggestion(script: String, label: String) {
        guard let webView else { return }
        Task {
            do {
                let raw = try await evalJSON(webView, expression: script)
                let suggestion = try JSONDecoder().decode(JSSuggestion.self, from: raw)
                rowSelector = suggestion.rowSelector
                fields = suggestion.fields.enumerated().map { index, field in
                    let name = field.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let kind = ScrapeFieldKind(rawValue: (field.kind ?? "text").capitalized) ?? .text
                    return ScrapeField(
                        name: (name?.isEmpty == false ? name! : "Column \(index + 1)"),
                        selector: field.selector ?? ":scope",
                        kind: kind,
                        attribute: field.attribute ?? "",
                        multiple: field.multiple ?? false
                    )
                }
                status = label
                inspect()
            } catch {
                lastError = "Detection failed: \(friendly(error))"
            }
        }
    }

    func inspect() {
        guard let webView else { return }
        Task {
            do {
                let config = try configJSON()
                let script = "JSON.stringify(ReyScrape.inspect(\(config)))"
                let any = try await eval(webView, script: script)
                guard let string = any as? String, let data = string.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let fields = object["fields"] as? [[String: Any]] else { return }
                var map: [String: Int] = [:]
                for item in fields { if let name = item["name"] as? String, let count = item["matched"] as? Int { map[name] = count } }
                fieldInspection = map
                if let count = object["count"] as? Int { status = "\(count) repeated row\(count == 1 ? "" : "s") detected" }
            } catch {
                fieldInspection = [:]
            }
        }
    }

    func extract() {
        guard let webView else { return }
        guard !fields.isEmpty else { lastError = "Add at least one column."; return }
        loading = true
        status = "Extracting…"
        Task {
            defer { loading = false }
            do {
                let htmlAny = try await eval(webView, script: "document.documentElement.outerHTML")
                guard let html = htmlAny as? String else { throw WebScraperError.message("Could not read the current page DOM.") }
                let startURL = webView.url?.absoluteString ?? address
                let title = (try? await eval(webView, script: "document.title")) as? String ?? currentTitle
                let config = try configJSONObject()
                var allRows: [[String]] = []
                var columns: [String] = []
                var nextURL = startURL
                var currentHTML = html
                var pageCount = 0
                var truncated = false
                var seen = Set<String>()

                while pageCount < max(1, min(maxPages, 10)) {
                    if Task.isCancelled { break }
                    if seen.contains(nextURL) { break }
                    seen.insert(nextURL)
                    let result = try await extractHTML(currentHTML, source: nextURL, config: config, webView: webView)
                    if columns.isEmpty { columns = result.columns }
                    allRows.append(contentsOf: result.rows)
                    pageCount += 1
                    truncated = truncated || result.truncated
                    guard pageCount < maxPages,
                          let found = result.nextURL, !found.isEmpty,
                          let url = URL(string: found), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { break }
                    status = "Fetching page \(pageCount + 1)…"
                    let fetched = try await fetchHTML(url)
                    currentHTML = fetched
                    nextURL = url.absoluteString
                }

                let dataset = ScrapeDataset(
                    title: (title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Web extraction" : title.trimmingCharacters(in: .whitespacesAndNewlines)),
                    sourceURL: startURL,
                    columns: columns,
                    rows: allRows,
                    pageCount: max(pageCount, 1),
                    truncated: truncated
                )
                datasets.insert(dataset, at: 0)
                datasets = Array(datasets.prefix(20))
                saveDatasets()
                status = "Extracted \(allRows.count) row\(allRows.count == 1 ? "" : "s") across \(dataset.pageCount) page\(dataset.pageCount == 1 ? "" : "s")"
                if autoSaveRecipes && !fields.isEmpty { saveRecipe(silent: true) }
            } catch {
                lastError = "Extraction failed: \(friendly(error))"
                status = "Extraction stopped"
            }
        }
    }

    /// AI pick columns: the on-device model maps the user's request onto the
    /// candidate columns scraper.js found; the regular engine then extracts
    /// every row and page, so values come from the page, not from the model.
    func aiPickColumns() {
        guard let webView else { return }
        let request = aiRequest.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else { lastError = "Describe what to extract, e.g. “product name, price, rating”."; return }
        aiWorking = true
        status = "On-device AI is choosing columns…"
        Task {
            defer { aiWorking = false }
            do {
                let raw = try await evalJSON(webView, expression: "ReyScrape.aiContext()")
                let context = try JSONDecoder().decode(AIPageContext.self, from: raw)
                guard !context.lists.isEmpty else { throw WebScraperError.message("No repeated content found on this page. Try “AI read page”.") }
                let plan = try await OnDeviceAI.planColumns(request: request, context: context)
                rowSelector = plan.rowSelector
                fields = plan.fields
                status = "AI chose \(plan.fields.count) column\(plan.fields.count == 1 ? "" : "s"); extracting…"
                inspect()
                extract()
            } catch {
                lastError = "AI extraction failed: \(friendly(error))"
                status = "AI extraction stopped"
            }
        }
    }

    /// AI read page: for pages without repeated structure, the on-device model
    /// reads the visible text and returns a small table. Check values against the page.
    func aiReadPage() {
        guard let webView else { return }
        let request = aiRequest.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else { lastError = "Describe what to extract, e.g. “speakers and their talk titles”."; return }
        aiWorking = true
        status = "On-device AI is reading the page…"
        Task {
            defer { aiWorking = false }
            do {
                guard let text = try await eval(webView, script: "ReyScrape.aiPageText(6000)") as? String, !text.isEmpty else {
                    throw WebScraperError.message("Could not read the page text.")
                }
                let table = try await OnDeviceAI.readTable(request: request, pageText: text)
                guard !table.rows.isEmpty else { throw WebScraperError.message("The model found nothing matching that request on this page.") }
                let title = (try? await eval(webView, script: "document.title")) as? String ?? currentTitle
                let dataset = ScrapeDataset(title: "AI · " + (title.isEmpty ? "Web page" : title), sourceURL: webView.url?.absoluteString ?? address, columns: table.columns, rows: table.rows, pageCount: 1, truncated: false)
                datasets.insert(dataset, at: 0)
                datasets = Array(datasets.prefix(20))
                saveDatasets()
                status = "AI read \(table.rows.count) row\(table.rows.count == 1 ? "" : "s") from the page text"
            } catch {
                lastError = "AI reading failed: \(friendly(error))"
                status = "AI reading stopped"
            }
        }
    }

    func addField() { fields.append(ScrapeField(name: uniqueFieldName("Column \(fields.count + 1)"), selector: ":scope")) }
    func removeField(_ id: UUID) { fields.removeAll { $0.id == id } }
    func resetConfiguration() {
        rowSelector = "body"
        fields = [ScrapeField(name: "Text", selector: ":scope")]
        nextSelector = "a[rel=\"next\"], link[rel=\"next\"]"
        maxPages = defaultMaxPages
        fieldInspection = [:]
        status = "Configuration reset"
    }

    func saveRecipe(silent: Bool = false) {
        let name = recipeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = name.isEmpty ? (currentTitle.isEmpty ? "Recipe \(recipes.count + 1)" : currentTitle) : name
        let recipe = ScrapeRecipe(name: resolved, rowSelector: rowSelector, fields: fields, nextSelector: nextSelector, maxPages: maxPages)
        if let index = recipes.firstIndex(where: { $0.name.caseInsensitiveCompare(resolved) == .orderedSame }) { recipes[index] = recipe }
        else { recipes.insert(recipe, at: 0) }
        recipes = Array(recipes.prefix(30))
        recipeName = ""
        saveRecipes()
        if !silent { status = "Saved recipe “\(resolved)”" }
    }

    func applyRecipe(_ recipe: ScrapeRecipe) {
        rowSelector = recipe.rowSelector
        fields = recipe.fields
        nextSelector = recipe.nextSelector
        maxPages = recipe.maxPages
        status = "Loaded recipe “\(recipe.name)”"
        inspect()
    }

    func deleteRecipe(_ id: UUID) { recipes.removeAll { $0.id == id }; saveRecipes() }
    func clearDatasets() { datasets = []; saveDatasets() }

    func exportCSVURL(_ dataset: ScrapeDataset) -> URL {
        func quote(_ value: String) -> String { "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var text = dataset.columns.map(quote).joined(separator: ",") + "\n"
        text += dataset.rows.map { $0.map(quote).joined(separator: ",") }.joined(separator: "\n")
        return writeTemp(text, name: "ReyScrape-Web-\(fileSafe(dataset.title)).csv")
    }

    func exportJSONURL(_ dataset: ScrapeDataset) -> URL {
        let rows: [[String: String]] = dataset.rows.map { row in
            Dictionary(uniqueKeysWithValues: dataset.columns.enumerated().map { index, column in (column, index < row.count ? row[index] : "") })
        }
        let object: [String: Any] = [
            "title": dataset.title,
            "sourceURL": dataset.sourceURL,
            "createdAt": ISO8601DateFormatter().string(from: dataset.createdAt),
            "pageCount": dataset.pageCount,
            "truncated": dataset.truncated,
            "rows": rows
        ]
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])) ?? Data("{}".utf8)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ReyScrape-Web-\(fileSafe(dataset.title)).json")
        try? data.write(to: url, options: .atomic)
        return url
    }

    private func extractHTML(_ html: String, source: String, config: [String: Any], webView: WKWebView) async throws -> JSScrapeResult {
        let htmlJSON = jsJSONString(html)
        let sourceJSON = jsJSONString(source)
        let configData = try JSONSerialization.data(withJSONObject: config, options: [])
        let configJSON = String(decoding: configData, as: UTF8.self)
        let script = "JSON.stringify(ReyScrape.extractHTML(\(htmlJSON), \(sourceJSON), \(configJSON)))"
        let any = try await eval(webView, script: script)
        guard let string = any as? String, let data = string.data(using: .utf8) else { throw WebScraperError.message("The scraper returned no data.") }
        return try JSONDecoder().decode(JSScrapeResult.self, from: data)
    }

    private func fetchHTML(_ url: URL) async throws -> String {
        var request = URLRequest(url: url)
        request.timeoutInterval = 18
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if [401, 403, 429].contains(http.statusCode) { throw WebScraperError.message("Page \(http.statusCode) blocked or challenged the request; ReyScrape will not bypass it.") }
            guard (200...299).contains(http.statusCode) else { throw WebScraperError.message("Page returned HTTP \(http.statusCode).") }
        }
        guard data.count <= 4_000_000 else { throw WebScraperError.message("Page is larger than the 4 MB extraction limit.") }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { throw WebScraperError.message("Page text encoding could not be read.") }
        return text
    }

    private func configJSONObject() throws -> [String: Any] {
        let fieldObjects: [[String: Any]] = fields.map { field in
            ["name": field.name, "selector": field.selector, "kind": field.kind.rawValue.lowercased(), "attribute": field.attribute, "multiple": field.multiple]
        }
        return ["rowSelector": rowSelector, "fields": fieldObjects, "nextSelector": nextSelector]
    }

    private func configJSON() throws -> String {
        let data = try JSONSerialization.data(withJSONObject: configJSONObject(), options: [])
        return String(decoding: data, as: UTF8.self)
    }

    private func evalJSON(_ webView: WKWebView, expression: String) async throws -> Data {
        let any = try await eval(webView, script: "JSON.stringify(\(expression))")
        guard let string = any as? String, let data = string.data(using: .utf8) else { throw WebScraperError.message("No structured result returned.") }
        return data
    }

    private func eval(_ webView: WKWebView, script: String) async throws -> Any? {
        try await withCheckedThrowingContinuation { continuation in
            webView.evaluateJavaScript(script) { result, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: result) }
            }
        }
    }

    private func inferredFieldName(text: String, fallback: String) -> String {
        let cleaned = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return fallback }
        let words = cleaned.split(separator: " ").prefix(4).joined(separator: " ")
        return String(words.prefix(28))
    }

    private func uniqueFieldName(_ base: String) -> String {
        let seed = base.isEmpty ? "Column" : base
        let existing = Set(fields.map { $0.name.lowercased() })
        if !existing.contains(seed.lowercased()) { return seed }
        var index = 2
        while existing.contains("\(seed) \(index)".lowercased()) { index += 1 }
        return "\(seed) \(index)"
    }

    private func saveRecipes() { if let data = try? JSONEncoder().encode(recipes) { UserDefaults.standard.set(data, forKey: recipesKey) } }
    private func loadRecipes() {
        guard let data = UserDefaults.standard.data(forKey: recipesKey), let value = try? JSONDecoder().decode([ScrapeRecipe].self, from: data) else { return }
        recipes = value
    }
    private func saveDatasets() {
        let compact = datasets.prefix(12).map { item in ScrapeDataset(id: item.id, title: item.title, sourceURL: item.sourceURL, createdAt: item.createdAt, columns: item.columns, rows: Array(item.rows.prefix(1000)), pageCount: item.pageCount, truncated: item.truncated || item.rows.count > 1000) }
        if let data = try? JSONEncoder().encode(compact) { UserDefaults.standard.set(data, forKey: datasetsKey) }
    }
    private func loadDatasets() {
        guard let data = UserDefaults.standard.data(forKey: datasetsKey), let value = try? JSONDecoder().decode([ScrapeDataset].self, from: data) else { return }
        datasets = value
    }

    private func writeTemp(_ text: String, name: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? text.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }
    private func fileSafe(_ input: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let result = input.unicodeScalars.map { allowed.contains($0) ? Character(String($0)) : "-" }
        return String(result).replacingOccurrences(of: "--", with: "-").prefix(60).description
    }
    private func friendly(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

private enum WebScraperError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let value) = self { return value }; return nil }
}

struct WebScraperView: UIViewRepresentable {
    @ObservedObject var store: WebScraperStore

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        if let scriptURL = Bundle.main.url(forResource: "scraper", withExtension: "js"),
           let script = try? String(contentsOf: scriptURL, encoding: .utf8) {
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        config.userContentController.add(context.coordinator, name: "picked")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isInspectable = true
        store.attach(webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) { }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "picked")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let store: WebScraperStore
        init(store: WebScraperStore) { self.store = store }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "picked" { Task { @MainActor in store.handlePicked(message.body) } }
        }
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in store.loading = true; store.status = "Loading page…" }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                store.loading = false
                store.currentTitle = webView.title ?? "Web Scraper"
                if let url = webView.url, !url.isFileURL { store.address = url.absoluteString }
                store.status = "Page ready"
                store.inspect()
            }
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }
        private func fail(_ error: Error) {
            Task { @MainActor in store.loading = false; store.lastError = "Browser load failed: \(error.localizedDescription)"; store.status = "Load failed" }
        }
    }
}

/// Filters understood by scraper.js 3.3, appended to a column's selector.
let scraperFilterPresets: [(String, String)] = [
    ("Number (1,240.50 → 1240.5)", "number"),
    ("Date (→ YYYY-MM-DD)", "date"),
    ("Attribute…", "attr:data-id"),
    ("Regex capture…", "regex:(\\d+)"),
    ("Replace…", "replace:pattern=>text"),
    ("Count matches", "count"),
    ("Lowercase", "lower"),
    ("Uppercase", "upper"),
    ("Absolute URL", "url"),
    ("Default if empty…", "default:n/a"),
    ("Max length…", "max:140")
]

struct WebScraperScreen: View {
    @ObservedObject var store: WebScraperStore
    // Re-render the AI card when a model is installed, removed or selected.
    @ObservedObject private var models = LocalModelManager.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    addressBar
                    browserCard
                    quickTools
                    aiCard
                    selectorCard
                    fieldsCard
                    recipesCard
                    resultsCard
                    safetyCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Web Scraper")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Web Scraper", isPresented: Binding(get: { store.lastError != nil }, set: { if !$0 { store.lastError = nil } })) {
                Button("OK", role: .cancel) { store.lastError = nil }
            } message: { Text(store.lastError ?? "") }
        }
    }

    private var addressBar: some View {
        VStack(spacing: 10) {
            HStack {
                TextField("https://example.com", text: $store.address)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .textFieldStyle(.roundedBorder).submitLabel(.go).onSubmit { store.loadAddress() }
                Button("Go") { store.loadAddress() }.buttonStyle(.borderedProminent)
            }
            HStack(spacing: 18) {
                Button { store.goBack() } label: { Image(systemName: "chevron.backward") }
                Button { store.goForward() } label: { Image(systemName: "chevron.forward") }
                Button { store.reload() } label: { Image(systemName: "arrow.clockwise") }
                Spacer()
                if store.loading { ProgressView().controlSize(.small) }
                Text(store.status).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .buttonStyle(.borderless)
        }
    }

    private var browserCard: some View {
        VStack(spacing: 0) {
            WebScraperView(store: store)
                .frame(minHeight: 330, idealHeight: 420, maxHeight: 500)
            Divider()
            HStack {
                Text(store.currentTitle).font(.caption.bold()).lineLimit(1)
                Spacer()
                Menu("Samples") {
                    Button("Catalog") { store.loadSample("catalog") }
                    Button("Table") { store.loadSample("table") }
                    Button("Quotes") { store.loadSample("quotes") }
                }
                .font(.caption.bold())
            }.padding(10)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var quickTools: some View {
        GroupBox {
            VStack(spacing: 10) {
                HStack {
                    Button { store.autoDetect() } label: { Label("Auto detect", systemImage: "wand.and.stars") }
                    Button { store.detectTable() } label: { Label("Table", systemImage: "tablecells") }
                }
                .buttonStyle(.bordered)
                HStack {
                    Button { store.picking ? store.cancelPicking() : store.beginPicking() } label: {
                        Label(store.picking ? "Cancel pick" : "Pick column", systemImage: "cursorarrow.click.2")
                    }
                    .buttonStyle(.bordered)
                    Button { store.extract() } label: { Label(store.loading ? "Working…" : "Extract", systemImage: "tray.and.arrow.down.fill") }
                        .buttonStyle(.borderedProminent).disabled(store.loading)
                }
            }.frame(maxWidth: .infinity)
        } label: { Label("Visual extraction", systemImage: "viewfinder") }
    }

    private var aiCard: some View {
        let availability = store.aiAvailability
        return GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                TextField("What to extract, e.g. name, price, rating", text: $store.aiRequest, axis: .vertical)
                    .lineLimit(1...3).textFieldStyle(.roundedBorder)
                    .disabled(!availability.available || store.aiWorking)
                HStack {
                    Button { store.aiPickColumns() } label: { Label("AI pick columns", systemImage: "sparkles") }
                        .buttonStyle(.borderedProminent)
                    Button { store.aiReadPage() } label: { Label("AI read page", systemImage: "doc.text.magnifyingglass") }
                        .buttonStyle(.bordered)
                    if store.aiWorking { ProgressView().padding(.leading, 4) }
                }
                .font(.caption.bold())
                .disabled(!availability.available || store.aiWorking || store.loading)
                Text(availability.available
                     ? "Runs on this device with \(OnDeviceAI.engineName). No API key, nothing sent to a server. “Pick columns” uses the model only to choose columns; values come from the page. “Read page” values come from the model; check them."
                     : availability.reason)
                    .font(.caption2).foregroundStyle(.secondary)
            }
        } label: { Label("AI scraping", systemImage: "sparkles") }
    }

    private var selectorCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Repeated item selector", text: $store.rowSelector)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                    .onSubmit { store.inspect() }
                Text("Example: article.card, .product, #schedule tr:has(td)").font(.caption2).foregroundStyle(.secondary)
                TextField("Next-page selector", text: $store.nextSelector)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                Stepper("Maximum pages: \(store.maxPages)", value: $store.maxPages, in: 1...10)
                HStack { Button("Inspect") { store.inspect() }; Spacer(); Button("Reset", role: .destructive) { store.resetConfiguration() } }.font(.caption.bold())
            }
        } label: { Label("Rows & pagination", systemImage: "rectangle.stack") }
    }

    private var fieldsCard: some View {
        GroupBox {
            VStack(spacing: 12) {
                ForEach($store.fields) { $field in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 9) {
                            TextField("Column name", text: $field.name).textFieldStyle(.roundedBorder)
                            HStack {
                                TextField("CSS selector", text: $field.selector)
                                    .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                                Menu {
                                    ForEach(scraperFilterPresets, id: \.0) { preset in
                                        Button(preset.0) { field.selector += " | " + preset.1 }
                                    }
                                } label: { Image(systemName: "line.3.horizontal.decrease.circle") }
                                .accessibilityLabel("Add filter")
                            }
                            Picker("Value", selection: $field.kind) {
                                ForEach(ScrapeFieldKind.allCases) { kind in Text(kind.rawValue).tag(kind) }
                            }
                            if field.kind == .attribute {
                                TextField("Attribute, e.g. data-id", text: $field.attribute).textFieldStyle(.roundedBorder)
                            }
                            Toggle("Join all matches", isOn: $field.multiple)
                            HStack {
                                if let matched = store.fieldInspection[field.name] { Text("Matched in \(matched) inspected rows").foregroundStyle(.secondary) }
                                Spacer()
                                Button(role: .destructive) { store.removeField(field.id) } label: { Label("Delete", systemImage: "trash") }
                            }.font(.caption)
                        }.padding(.top, 8)
                    } label: {
                        HStack {
                            Text(field.name.isEmpty ? "Unnamed column" : field.name).font(.subheadline.bold())
                            Spacer()
                            Text(field.kind.rawValue).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if field.id != store.fields.last?.id { Divider() }
                }
                Button { store.addField() } label: { Label("Add column", systemImage: "plus.circle") }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } label: { Label("Columns (\(store.fields.count))", systemImage: "square.grid.3x3") }
    }

    private var recipesCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("Recipe name", text: $store.recipeName).textFieldStyle(.roundedBorder)
                    Button("Save") { store.saveRecipe() }.buttonStyle(.bordered)
                }
                if store.recipes.isEmpty {
                    Text("Save a selector setup and reuse it on similar pages.").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(store.recipes) { recipe in
                        HStack {
                            Button { store.applyRecipe(recipe) } label: {
                                VStack(alignment: .leading) {
                                    Text(recipe.name).font(.subheadline.bold())
                                    Text("\(recipe.fields.count) columns · max \(recipe.maxPages) pages").font(.caption2).foregroundStyle(.secondary)
                                }
                            }.buttonStyle(.plain)
                            Spacer()
                            Button(role: .destructive) { store.deleteRecipe(recipe.id) } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
        } label: { Label("Reusable recipes", systemImage: "bookmark") }
    }

    private var resultsCard: some View {
        GroupBox {
            if let dataset = store.datasets.first {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(dataset.title).font(.headline).lineLimit(1)
                            Text("\(dataset.rows.count) rows · \(dataset.columns.count) columns · \(dataset.pageCount) page\(dataset.pageCount == 1 ? "" : "s")").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    if dataset.truncated { Label("Result was truncated by extraction or history limits.", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
                    ScrollView(.horizontal) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(dataset.columns.joined(separator: "  |  ")).font(.caption.bold()).monospaced()
                            Divider().frame(width: max(500, CGFloat(dataset.columns.count) * 150))
                            ForEach(Array(dataset.rows.prefix(8).enumerated()), id: \.offset) { _, row in
                                Text(row.joined(separator: "  |  ")).font(.caption2).monospaced().lineLimit(2)
                            }
                        }
                    }
                    HStack {
                        ShareLink(item: store.exportCSVURL(dataset)) { Label("Export CSV", systemImage: "tablecells") }
                        ShareLink(item: store.exportJSONURL(dataset)) { Label("Export JSON", systemImage: "curlybraces") }
                    }.font(.caption.bold())
                }
            } else {
                Text("Extracted rows will preview here. Use a sample page to test Auto detect, Table, and Pick column.").font(.caption).foregroundStyle(.secondary)
            }
        } label: { Label("Latest dataset", systemImage: "list.bullet.rectangle") }
    }

    private var safetyCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("Public pages + authorized data", systemImage: "checkmark.shield").font(.caption.bold())
            Text("The scraper does not bypass authentication, CAPTCHA, paywalls, robots challenges, or anti-bot controls. Use private pages only when you are authorized to access them; importing your own private files remains available in Reports.").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

private func jsJSONString(_ value: String) -> String {
    let data = try? JSONSerialization.data(withJSONObject: [value], options: [])
    guard let data, var text = String(data: data, encoding: .utf8), text.count >= 2 else { return "\"\"" }
    text.removeFirst(); text.removeLast(); return text
}

enum SearchNetworkError: LocalizedError {
    case http(Int)
    case blocked(Int)
    case challenged(String)
    case unavailable(String)
    var errorDescription: String? {
        switch self {
        case .http(let code): return "HTTP \(code)"
        case .blocked(429): return "Rate-limited by the provider (HTTP 429). Try again later."
        case .blocked(let code): return "Provider refused the request (HTTP \(code))."
        case .challenged(let name): return "\(name) answered with a bot check. ReyScrape does not bypass it."
        case .unavailable(let message): return message
        }
    }
}

/// Identifies ReyScrape to public APIs, with a contact link as Wikimedia and others ask.
let apiUserAgent = "ReyScrape/3.3 (+https://github.com/rvmendillo/skyler-ios; public-research)"

private func looksLikeChallenge(_ html: String) -> Bool {
    let sample = String(html.prefix(200_000)).lowercased()
    let markers = ["unusual traffic", "are you a robot", "verify you are human", "checking your browser", "challenge-form", "cf-turnstile", "g-recaptcha", "h-captcha", "/captcha/", "sliderchallenge", "captcha_id", "having trouble accessing google", "anomaly-modal", "enablejs"]
    return markers.contains { sample.contains($0) }
}



private func clean(_ value: String?) -> String? {
    guard let value else { return nil }
    let result = value.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    return result
}

private func scrubProfessionalText(_ input: String) -> String {
    var text = stripTags(decodeEntities(input))
    text = text.replacingOccurrences(of: #"[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}"#, with: "[contact omitted]", options: .regularExpression)
    text = text.replacingOccurrences(of: #"(?:\+?\d[\s().-]*){8,}"#, with: "[contact omitted]", options: .regularExpression)
    return String(text.prefix(500)).trimmingCharacters(in: .whitespacesAndNewlines)
}

private func namesLikelyMatch(search: String, candidate: String) -> Bool {
    let s = normalizeName(search)
    let c = normalizeName(candidate)
    guard !s.isEmpty, !c.isEmpty else { return false }
    if c == s || c.contains(s) || s.contains(c) { return true }
    let st = Set(s.split(separator: " ").map(String.init).filter { $0.count > 1 })
    let ct = Set(c.split(separator: " ").map(String.init).filter { $0.count > 1 })
    return !st.isEmpty && Double(st.intersection(ct).count) / Double(st.count) >= 0.75
}

private func normalizeName(_ value: String) -> String {
    value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        .lowercased()
        .replacingOccurrences(of: #"[^a-z0-9 ]"#, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

private func safeResultURL(_ value: String) -> Bool {
    guard let url = URL(string: value), let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme), let host = url.host?.lowercased() else { return false }
    let blocked = ["accounts.google.com", "consent.google.com", "login.live.com", "duckduckgo.com"]
    if blocked.contains(where: { host == $0 }) { return false }
    let lower = value.lowercased()
    if lower.contains("/login") || lower.contains("/signin") || lower.contains("/account") { return false }
    return true
}

private func canonicalURL(_ raw: String) -> String {
    guard var components = URLComponents(string: raw) else { return raw.lowercased() }
    components.fragment = nil
    components.queryItems = components.queryItems?.filter { !["utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "gclid", "fbclid"].contains($0.name.lowercased()) }
    return (components.string ?? raw).trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
}

private func hostTitle(_ raw: String) -> String {
    URL(string: raw)?.host?.replacingOccurrences(of: "www.", with: "") ?? raw
}

private func friendly(_ error: Error) -> String {
    if let local = error as? LocalizedError, let description = local.errorDescription { return description }
    if let url = error as? URLError {
        switch url.code {
        case .timedOut: return "Timed out"
        case .notConnectedToInternet: return "No internet connection"
        case .cannotFindHost, .cannotConnectToHost: return "Could not reach provider"
        default: return url.localizedDescription
        }
    }
    return error.localizedDescription
}

private func matches(_ text: String, pattern: String, group: Int) -> [String] {
    matches(text, pattern: pattern, groups: [group]).compactMap { $0.first }
}

private func matches(_ text: String, pattern: String, groups: [Int]) -> [[String]] {
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    let ns = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { result in
        groups.map { index in
            guard index < result.numberOfRanges else { return "" }
            let range = result.range(at: index)
            return range.location == NSNotFound ? "" : ns.substring(with: range)
        }
    }
}

private func firstMatch(_ text: String, pattern: String) -> String? {
    matches(text, pattern: pattern, group: 1).first
}

private func stripTags(_ value: String) -> String {
    value.replacingOccurrences(of: #"(?is)<[^>]+>"#, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

private func decodeEntities(_ value: String) -> String {
    var out = value
    let pairs = ["&amp;": "&", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&lt;": "<", "&gt;": ">", "&nbsp;": " "]
    for (key, replacement) in pairs { out = out.replacingOccurrences(of: key, with: replacement) }
    return out
}

private func metaContent(_ html: String, property: String) -> String? {
    let escaped = NSRegularExpression.escapedPattern(for: property)
    return firstMatch(html, pattern: "(?is)<meta[^>]+(?:property|name)=[\\\"']" + escaped + "[\\\"'][^>]+content=[\\\"'](.*?)[\\\"']")
        ?? firstMatch(html, pattern: "(?is)<meta[^>]+content=[\\\"'](.*?)[\\\"'][^>]+(?:property|name)=[\\\"']" + escaped + "[\\\"']")
}

private func findPersonObjects(_ object: Any, depth: Int) -> [[String: Any]] {
    guard depth <= 8 else { return [] }
    if let array = object as? [Any] { return array.prefix(100).flatMap { findPersonObjects($0, depth: depth + 1) } }
    guard let dict = object as? [String: Any] else { return [] }
    var found: [[String: Any]] = []
    let type = dict["@type"]
    let types: [String]
    if let t = type as? String { types = [t] }
    else if let a = type as? [String] { types = a }
    else { types = [] }
    if types.contains(where: { $0 == "Person" || $0.hasSuffix("/Person") }) { found.append(dict) }
    for key in ["@graph", "mainEntity", "author", "creator"] {
        if let nested = dict[key] { found.append(contentsOf: findPersonObjects(nested, depth: depth + 1)) }
    }
    return found
}

private func stringValue(_ value: Any?) -> String {
    if let value = value as? String { return value }
    if let values = value as? [String] { return values.joined(separator: " · ") }
    if let dict = value as? [String: Any] { return dict["name"] as? String ?? "" }
    return ""
}

private func namedValue(_ value: Any?) -> String {
    if let dict = value as? [String: Any] { return dict["name"] as? String ?? "" }
    if let array = value as? [[String: Any]] { return array.compactMap { $0["name"] as? String }.joined(separator: " · ") }
    return stringValue(value)
}

private func stringArray(_ value: Any?) -> [String] {
    if let value = value as? String { return [value] }
    if let values = value as? [String] { return values }
    if let values = value as? [[String: Any]] { return values.compactMap { $0["name"] as? String } }
    return []
}

private func topValues(_ values: [String], max: Int) -> [String] {
    let cleaned = values.map { scrubProfessionalText($0) }.filter { !$0.isEmpty && $0 != "[contact omitted]" }
    var counts: [String: Int] = [:]
    var display: [String: String] = [:]
    for value in cleaned {
        let key = value.lowercased()
        counts[key, default: 0] += 1
        display[key] = value
    }
    return counts.sorted { a, b in a.value == b.value ? a.key < b.key : a.value > b.value }.prefix(max).compactMap { display[$0.key] }
}

private func safeFilename(_ value: String) -> String {
    let out = value.replacingOccurrences(of: #"[^A-Za-z0-9_-]+"#, with: "-", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    return out.isEmpty ? "report" : out
}

private func csvEscape(_ value: String) -> String {
    let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
    return "\"" + escaped + "\""
}

private func esc(_ value: String) -> String {
    value.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}


// MARK: - On-device AI scraping (Apple Foundation Models, no API keys)

struct AIPageContext: Decodable {
    struct Field: Decodable {
        var name: String
        var selector: String
        var kind: String
        var attribute: String?
        var multiple: Bool?
        var samples: [String]
    }
    struct List: Decodable {
        var rowSelector: String
        var count: Int
        var fields: [Field]
    }
    var title: String
    var url: String
    var lists: [List]
}

struct AIColumnPlanResult {
    var rowSelector: String
    var fields: [ScrapeField]
}

struct AITableResult {
    var columns: [String]
    var rows: [[String]]
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct AIColumnChoice {
    @Guide(description: "Column name for the value the user asked for, short, in Title Case")
    var name: String
    @Guide(description: "Number of the candidate column (as listed) that holds this value")
    var candidate: Int
    @Guide(description: "Cleanup for the value: none, number, date, lower or upper")
    var filter: String
}

@available(iOS 26.0, *)
@Generable
struct AIScrapePlan {
    @Guide(description: "Number of the list (as listed) whose items the user wants")
    var list: Int
    @Guide(description: "The columns the user asked for, in the order they asked, at most 12")
    var columns: [AIColumnChoice]
}

@available(iOS 26.0, *)
@Generable
struct AIRowValues {
    @Guide(description: "One value per column, in column order, copied from the page text; empty if absent")
    var values: [String]
}

@available(iOS 26.0, *)
@Generable
struct AIPageTable {
    @Guide(description: "Column names for what the user asked for, at most 8")
    var columns: [String]
    @Guide(description: "One row per item found in the page text, at most 40")
    var rows: [AIRowValues]
}
#endif

@MainActor
enum OnDeviceAI {
    /// Engine in use: an installed local model when one is selected, else Apple Intelligence.
    static var engineName: String { LocalModelManager.shared.activeModel?.name ?? "Apple Intelligence" }

    static var availability: (available: Bool, reason: String) {
        let local = LocalModelManager.shared
        if !local.activeModelID.isEmpty {
            return local.installed.contains(local.activeModelID) ? (true, "") : (false, LocalModelError.notInstalled.localizedDescription)
        }
        return appleAvailability
    }

    static var appleAvailability: (available: Bool, reason: String) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return (true, "")
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible: return (false, "This device does not support Apple Intelligence. Install an on-device model in Settings to use AI scraping.")
                case .appleIntelligenceNotEnabled: return (false, "Turn on Apple Intelligence, or install an on-device model in Settings, to use AI scraping.")
                case .modelNotReady: return (false, "Apple Intelligence is still downloading its model. Try again later, or install an on-device model in Settings.")
                @unknown default: return (false, "Apple Intelligence is not available right now. Install an on-device model in Settings to use AI scraping.")
                }
            }
        }
        #endif
        return (false, "Install an on-device model in Settings to use AI scraping (Apple Intelligence needs iOS 26).")
    }

    static let filters: Set<String> = ["number", "date", "lower", "upper"]

    private struct Choice: Decodable { var name: String; var candidate: Int; var filter: String? }
    private struct Plan: Decodable { var list: Int; var columns: [Choice] }
    private struct Table: Decodable { var columns: [String]; var rows: [[String]] }

    private static let planInstructions = "You map a user's data request onto columns that a web scraper already found on a page. Choose the one list whose items the user wants, then for each thing the user asked for choose the candidate column whose sample values match it. Use only candidates that exist. Skip anything with no matching candidate."
    private static let readInstructions = "You extract a table from web page text. Copy values exactly as written in the text. Never invent values; leave a cell empty when the text does not say. Do not include email addresses, phone numbers or home addresses."

    static func planColumns(request: String, context: AIPageContext) async throws -> AIColumnPlanResult {
        var outline = "Page: \(context.title)\n"
        for (listIndex, list) in context.lists.prefix(4).enumerated() {
            outline += "List \(listIndex) (\(list.count) items):\n"
            for (fieldIndex, field) in list.fields.prefix(16).enumerated() {
                let samples = field.samples.prefix(3).map { "\"\($0)\"" }.joined(separator: ", ")
                outline += "  \(fieldIndex). \(field.name) [\(field.kind)]: \(samples)\n"
            }
        }
        let prompt = "User wants: \(request)\n\n\(outline)"
        let plan: Plan
        if !LocalModelManager.shared.activeModelID.isEmpty {
            let answer = try await LocalModelManager.shared.generate(
                instructions: planInstructions,
                prompt: prompt + "\nAnswer with JSON only, in this shape: {\"list\": 0, \"columns\": [{\"name\": \"Price\", \"candidate\": 2, \"filter\": \"none\"}]}. filter is one of none, number, date, lower, upper.")
            plan = try decodeJSON(Plan.self, from: answer)
        } else {
            plan = try await applePlan(prompt: prompt)
        }
        guard context.lists.indices.contains(plan.list) else { throw WebScraperAIError.noMatch }
        let list = context.lists[plan.list]
        var used = Set<String>()
        var fields: [ScrapeField] = []
        for choice in plan.columns.prefix(12) where list.fields.indices.contains(choice.candidate) {
            let candidate = list.fields[choice.candidate]
            var name = choice.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty { name = candidate.name }
            var unique = name
            var n = 2
            while used.contains(unique) { unique = "\(name) \(n)"; n += 1 }
            used.insert(unique)
            let filter = (choice.filter ?? "").lowercased().trimmingCharacters(in: .whitespaces)
            let selector = filters.contains(filter) && candidate.kind == "text" ? candidate.selector + " | " + filter : candidate.selector
            let kind = ScrapeFieldKind(rawValue: candidate.kind.capitalized) ?? .text
            fields.append(ScrapeField(name: unique, selector: selector, kind: kind, attribute: candidate.attribute ?? "", multiple: candidate.multiple ?? false))
        }
        guard !fields.isEmpty else { throw WebScraperAIError.noMatch }
        return AIColumnPlanResult(rowSelector: list.rowSelector, fields: fields)
    }

    static func readTable(request: String, pageText: String) async throws -> AITableResult {
        let prompt = "Extract: \(request)\n\nPage text:\n\(pageText)"
        let table: Table
        if !LocalModelManager.shared.activeModelID.isEmpty {
            // Small local models have short context windows: keep the text shorter.
            let short = "Extract: \(request)\n\nPage text:\n\(pageText.prefix(3500))"
            let answer = try await LocalModelManager.shared.generate(
                instructions: readInstructions,
                prompt: short + "\nAnswer with JSON only, in this shape: {\"columns\": [\"Name\", \"Price\"], \"rows\": [[\"…\", \"…\"]]}. At most 40 rows.")
            table = try decodeJSON(Table.self, from: answer)
        } else {
            table = try await appleTable(prompt: prompt)
        }
        let columns = table.columns.prefix(8).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !columns.isEmpty else { throw WebScraperAIError.noMatch }
        let rows: [[String]] = table.rows.prefix(40).compactMap { row in
            var values = row.prefix(columns.count).map { scrubAIValue($0) }
            while values.count < columns.count { values.append("") }
            return values.contains { !$0.isEmpty } ? values : nil
        }
        return AITableResult(columns: columns, rows: rows)
    }

    private static func applePlan(prompt: String) async throws -> Plan {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let session = LanguageModelSession(instructions: planInstructions)
            let content = try await session.respond(to: prompt, generating: AIScrapePlan.self).content
            return Plan(list: content.list, columns: content.columns.map { Choice(name: $0.name, candidate: $0.candidate, filter: $0.filter) })
        }
        #endif
        throw WebScraperAIError.unavailable(appleAvailability.reason)
    }

    private static func appleTable(prompt: String) async throws -> Table {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let session = LanguageModelSession(instructions: readInstructions)
            let content = try await session.respond(to: prompt, generating: AIPageTable.self).content
            return Table(columns: content.columns, rows: content.rows.map(\.values))
        }
        #endif
        throw WebScraperAIError.unavailable(appleAvailability.reason)
    }

    /// Local models answer in text: take the outermost JSON object.
    private static func decodeJSON<T: Decodable>(_ type: T.Type, from answer: String) throws -> T {
        guard let start = answer.firstIndex(of: "{"), let end = answer.lastIndex(of: "}"), start < end,
              let data = String(answer[start...end]).data(using: .utf8) else { throw WebScraperAIError.badAnswer }
        do { return try JSONDecoder().decode(T.self, from: data) } catch { throw WebScraperAIError.badAnswer }
    }

    /// Same contact redaction as the search reports.
    private static func scrubAIValue(_ value: String) -> String {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: #"[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}"#, with: "[contact omitted]", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?:\+?\d[\s().-]*){8,}"#, with: "[contact omitted]", options: .regularExpression)
        return String(text.prefix(1000))
    }
}

enum WebScraperAIError: LocalizedError {
    case unavailable(String)
    case noMatch
    case badAnswer
    var errorDescription: String? {
        switch self {
        case .unavailable(let reason): return reason
        case .badAnswer: return "The on-device model's answer could not be read. Try again, rephrase, or use a larger model."
        case .noMatch: return "The model found no column on this page that matches the request. Rephrase it or use Pick column."
        }
    }
}


// MARK: - Settings: on-device models

struct LocalModelsSection: View {
    @ObservedObject var models: LocalModelManager

    var body: some View {
        Section {
            Picker("AI scraping engine", selection: $models.activeModelID) {
                Text("Apple Intelligence").tag("")
                ForEach(LocalModelManager.catalog.filter { models.installed.contains($0.id) }) { model in
                    Text(model.name).tag(model.id)
                }
            }
            ForEach(LocalModelManager.catalog) { model in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.name).font(.subheadline.bold())
                            Text(models.installed.contains(model.id)
                                 ? "Installed · " + ByteCountFormatter.string(fromByteCount: models.sizes[model.id] ?? 0, countStyle: .file)
                                 : "Download " + model.download)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if models.isInstalling(model.id) {
                            Button("Cancel", role: .cancel) { models.cancel(model.id) }.font(.caption.bold())
                        } else if models.installed.contains(model.id) {
                            Button("Remove", role: .destructive) { models.remove(model.id) }.font(.caption.bold())
                        } else {
                            Button("Install") { models.install(model.id) }.font(.caption.bold())
                        }
                    }
                    if let value = models.progress[model.id] {
                        ProgressView(value: value) { Text("Downloading \(Int(value * 100))%").font(.caption2) }
                    }
                    Text(model.note).font(.caption2).foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
            }
            if let error = models.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        } header: {
            Text("On-device models")
        } footer: {
            Text("Optional. Models download from Hugging Face only when you tap Install, run fully on this device with no API key, and are excluded from backups. Remove one to free its space\(models.totalSize > 0 ? " (" + ByteCountFormatter.string(fromByteCount: models.totalSize, countStyle: .file) + " used now)" : "").")
        }
    }
}
