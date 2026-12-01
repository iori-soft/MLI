import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Data Models

struct ScanReport: Codable, Sendable {
    let meta: ScanMeta
    let items: [LegacyItem]
    let packages: [InstalledPackage]
    let system_profiler_comparison: SystemProfilerComparison?
    let errors: [String]
}

struct SystemProfilerComparison: Codable, Sendable {
    let available: Bool
    let summary: ComparisonSummary
    let entries: [ComparisonEntry]
}

struct ComparisonSummary: Codable, Sendable {
    let sysprof_total_apps: Int
    let sysprof_intel_count: Int
    let sysprof_i64_count: Int
    let sysprof_i32_count: Int
    let mli_intel_app_count: Int
    let both_count: Int
    let sysprof_only_count: Int
    let sysprof_only_covered_by_other: Int
    let mli_only_app_count: Int
    let mli_non_app_count: Int
}

struct ComparisonEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let source: String // "both" | "sysprof_only" | "mli_only"
    let name: String
    let path: String
    let version: String
    let arch: String
    let modified: String
    let obtained_from: String
    let mli_category: String
    let mli_covered_by: String
    let diff_reason: String

    var sourceLabel: String {
        switch source {
        case "both": return "両方で一致"
        case "sysprof_only": return mli_covered_by.isEmpty ? "システムレポートのみ" : "MLI他分類でカバー済"
        case "mli_only": return "MLIのみ"
        default: return source
        }
    }

    var sourceColor: Color {
        switch source {
        case "both": return .green
        case "sysprof_only": return mli_covered_by.isEmpty ? .orange : .teal
        case "mli_only": return .purple
        default: return .secondary
        }
    }
}

struct ScanMeta: Codable, Sendable {
    let generated_at: String
    let arch: String
    let macos_version: String
    let elapsed_sec: Double
    let version: String
}

struct LegacyItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let recommendation: String
    let category: String
    let name: String
    let path: String
    let arch: String
    let arch_raw: String?
    let created: String?
    let modified: String?
    let age_days: Int
    let size_bytes: Int64
    let size_truncated: Bool?
    let vendor: String?
    let signature: String?
    let package: String?
    let status: String?
    let dependencies: String?
    let reason: String?

    var isIntelOnly: Bool {
        arch.hasPrefix("Intel専用") || arch.hasPrefix("旧世代")
    }

    var formattedSize: String {
        let base = ByteCountFormatter.string(fromByteCount: size_bytes, countStyle: .file)
        return (size_truncated == true) ? "\(base)+" : base
    }

    var ageSummary: String {
        if age_days >= 365 {
            let years = Double(age_days) / 365.0
            return String(format: "約%.1f年前", years)
        } else if age_days > 0 {
            return "\(age_days)日前"
        }
        return "最近"
    }
}

struct InstalledPackage: Codable, Identifiable, Hashable, Sendable {
    var id: String { pkg_id }
    let pkg_id: String
    let version: String
    let location: String
    let install_date: String
    let age_days: Int
}

struct UserDecision: Codable, Equatable, Sendable {
    var decision: String // "", "OK", "NG"
    var memo: String
}

enum SidebarSelection: Hashable {
    case home
    case unifiedAll
    case all
    case sysprofAll
    case both
    case mliOnly
    case sysprofOnly
    case recommendation(String)
    case decision(String)
    case category(String)
    case packages
}

enum ComparisonFilter: String, CaseIterable, Identifiable {
    case allApps = "合計（MLI＋システムレポート）"
    case mliResidual = "MLI調査結果"
    case sysprofAll = "システムレポート（Intel+32bit）"
    case sysprofOnly = "システムレポートのみ"
    case both = "両方で一致"
    case mliOnly = "MLIのみ（アプリ）"

    var id: String { rawValue }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case ja = "ja"
    case en = "en"

    var id: String { rawValue }

    static var systemDefault: AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: "MLI.AppLanguage"),
           let lang = AppLanguage(rawValue: saved) {
            return lang
        }
        let first = Locale.preferredLanguages.first ?? "en"
        return first.hasPrefix("ja") ? .ja : .en
    }
}

enum SortOrder: String, CaseIterable, Identifiable {
    case recommended = "推奨度順"
    case sizeDesc = "容量が大きい順"
    case oldestFirst = "古い順"
    case nameAsc = "名前順"

    var id: String { rawValue }

    func label(_ lang: AppLanguage) -> String {
        if lang == .ja { return rawValue }
        switch self {
        case .recommended: return "Recommended"
        case .sizeDesc: return "Largest First"
        case .oldestFirst: return "Oldest First"
        case .nameAsc: return "Name (A–Z)"
        }
    }
}

enum UnifiedDashboardRow: Identifiable, Hashable {
    case mli(LegacyItem)
    case sysprofOnly(ComparisonEntry)

    var id: String {
        switch self {
        case .mli(let item): return "mli:\(item.id)"
        case .sysprofOnly(let entry): return "sys:\(entry.id)"
        }
    }
}

// MARK: - ViewModel

@MainActor
final class InspectorViewModel: ObservableObject {
    @Published var report: ScanReport?
    @Published var isScanning: Bool = false
    @Published var progressMessage: String = "準備完了"
    @Published var scanElapsedSec: Int = 0
    @Published var scanHeartbeatNote: String = ""
    @Published var errorMessage: String?

    @Published var sidebarSelection: SidebarSelection = .home
    @Published var searchText: String = ""
    @Published var intelOnlyFilter: Bool = false
    @Published var sortOrder: SortOrder = .recommended
    @Published var selectedItemID: String?
    @Published var selectedComparisonID: String?
    @Published var selectedUnifiedRowID: String?
    @Published var decisions: [String: UserDecision] = [:]
    @Published var hasUnexportedDeletes: Bool = false
    @Published var showHelpSheet: Bool = false
    @Published var language: AppLanguage = .systemDefault {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "MLI.AppLanguage")
        }
    }

    func t(_ ja: String, _ en: String) -> String {
        language == .ja ? ja : en
    }

    func localizedRecommendation(_ rec: String) -> String {
        if language == .ja { return rec }
        switch rec {
        case "削除候補": return "Delete"
        case "要確認": return "Review"
        case "削除注意": return "Caution"
        case "対象外": return "Excluded"
        default: return rec
        }
    }

    func localizedCategory(_ cat: String) -> String {
        if language == .ja { return cat }
        switch cat {
        case "アプリ": return "Applications"
        case "アプリ (ユーザー)": return "Applications (User)"
        case "カーネル拡張 (KEXT)": return "Kernel Extensions (KEXT)"
        case "システム拡張": return "System Extensions"
        case "環境設定パネル": return "Preference Panes"
        case "LaunchDaemons (システム)": return "LaunchDaemons (System)"
        case "LaunchAgents (システム)": return "LaunchAgents (System)"
        case "LaunchAgents (ユーザー)": return "LaunchAgents (User)"
        case "Application Support (システム)": return "Application Support (System)"
        case "Application Support (ユーザー)": return "Application Support (User)"
        default: return cat
        }
    }

    func localizedArch(_ arch: String) -> String {
        if language == .ja { return arch }
        switch arch {
        case "Intel専用 (x86_64)": return "Intel Only (x86_64)"
        case "Intel 32bit (i386)": return "Intel 32-bit (i386)"
        case "Intel専用 (x86_64/i386)": return "Intel Only (x86_64/i386)"
        case "非バイナリ": return "Non-binary"
        case "設定ファイル": return "Config File"
        case "起動先欠損": return "Missing Target"
        case "不明": return "Unknown"
        default: return arch
        }
    }

    func localizedStatus(_ status: String) -> String {
        if language == .ja { return status }
        switch status {
        case "稼働中": return "Running"
        case "登録中": return "Registered"
        case "停止": return "Stopped"
        case "起動先欠損": return "Missing Target"
        case "未ロード": return "Unloaded"
        case "ロード中": return "Loaded"
        case "不明": return "Unknown"
        case "確認不能": return "Unverified"
        default: return status
        }
    }

    func localizedSourceLabel(_ source: String) -> String {
        if language == .ja {
            switch source {
            case "both": return "両方で一致"
            case "sysprof_only": return "システムレポートのみ"
            case "mli_only": return "MLIのみ"
            default: return source
            }
        } else {
            switch source {
            case "both": return "Matched Both"
            case "sysprof_only": return "System Report Only"
            case "mli_only": return "MLI Only"
            default: return source
            }
        }
    }

    func localizedAge(_ ageDays: Int) -> String {
        if language == .ja {
            if ageDays >= 365 {
                return String(format: "約%.1f年前", Double(ageDays) / 365.0)
            }
            return "\(ageDays)日前"
        } else {
            if ageDays >= 365 {
                return String(format: "~%.1f yrs ago", Double(ageDays) / 365.0)
            }
            return "\(ageDays)d ago"
        }
    }

    func localizedReason(_ raw: String) -> String {
        if language == .ja || raw.isEmpty { return raw }
        var s = raw
        let pairs: [(String, String)] = [
            ("MLI とシステムレポートの両方で一致。", "Matched in both MLI and macOS System Report."),
            ("深いサブフォルダまたは通常構造外のアプリ（MLI は /Applications 直下〜1階層を走査）。", "App inside a deep subfolder or non-standard structure (MLI scans /Applications top 2 levels)."),
            ("通常外のフォルダにあるアプリ（システムレポートは Spotlight 経由で Mac 全体を検出）。", "App in a non-standard folder (System Report detects apps system-wide via Spotlight)."),
            ("プリンタドライバ (/Library/Printers) 配下のアプリ（MLI のアプリ走査対象外）。", "App under printer drivers (/Library/Printers), outside MLI's standard app scan."),
            ("起動先ファイルが存在しません", "Launch target file does not exist"),
            ("Intel 専用 (x86_64) コマンド。", "Intel-only (x86_64) command."),
            ("Intel 専用 (x86_64) アプリ。", "Intel-only (x86_64) app."),
            ("Intel 専用バイナリ。", "Intel-only binary."),
            ("最終更新から ", "Last modified "),
            (" 年以上経過。", "+ years ago."),
            ("へのリンク。", " symlink."),
            ("現在稼働中。", "Currently running."),
            ("現在稼働中のため停止・確認が必要。", "Currently running; stop and verify before removal."),
            ("launchctl に登録中。", "Registered in launchctl."),
            ("未ロードのカーネル拡張 (KEXT)。", "Unloaded kernel extension (KEXT)."),
            ("ロード中のカーネル拡張 (KEXT)。", "Loaded kernel extension (KEXT)."),
            ("対応するインストール済みアプリが見つかりません。", "No matching installed application found."),
            ("plist 上で Disabled=true に設定。", "Marked Disabled=true in plist."),
            ("実体: ", "Target: "),
        ]
        for (jp, en) in pairs {
            s = s.replacingOccurrences(of: jp, with: en)
        }
        return s
    }

    let appSupportDir: URL
    private let cacheJSONURL: URL
    private let decisionsURL: URL
    let scanLogURL: URL

    private var scanCancelFlag = ScanCancelFlag()
    private var activeScanRunID = UUID()
    private var scanTimerTask: Task<Void, Never>?
    private var scanWasCancelled: Bool = false
    private var scanTimedOut: Bool = false
    private let scanTimeoutSeconds: Int = 300

    init() {
        let baseSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        self.appSupportDir = baseSupport.appendingPathComponent("Mac Legacy Inspector", isDirectory: true)
        self.cacheJSONURL = appSupportDir.appendingPathComponent("last_scan.json")
        self.decisionsURL = appSupportDir.appendingPathComponent("decisions.json")
        self.scanLogURL = appSupportDir.appendingPathComponent("scan.log")

        do {
            try FileManager.default.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
        } catch {
            self.errorMessage = "データ保存フォルダを作成できませんでした: \(error.localizedDescription)"
        }
        loadDecisions()
        loadCachedReport()
    }

    var allItems: [LegacyItem] {
        report?.items ?? []
    }

    var scopedItems: [LegacyItem] {
        intelOnlyFilter ? allItems.filter { $0.isIntelOnly } : allItems
    }

    var allPackages: [InstalledPackage] {
        report?.packages ?? []
    }

    var categories: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for it in scopedItems {
            counts[it.category, default: 0] += 1
        }
        return counts.map { ($0.key, $0.value) }.sorted { $0.1 > $1.1 }
    }

    func countForRecommendation(_ rec: String) -> Int {
        scopedItems.filter { $0.recommendation == rec }.count
    }

    func sizeForRecommendation(_ rec: String) -> String {
        let total = scopedItems.filter { $0.recommendation == rec }.reduce(Int64(0)) { $0 + $1.size_bytes }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    /// 現在のスキャン結果に存在する全パス（前回スキャンの古い仕分けを誤って書き出さないため）
    var currentScanPaths: Set<String> {
        var set = Set(allItems.map { $0.path })
        if let entries = comparison?.entries {
            for e in entries { set.insert(e.path) }
        }
        return set
    }

    var okCount: Int {
        let valid = currentScanPaths
        return decisions.filter { valid.contains($0.key) && $0.value.decision == "OK" }.count
    }

    var ngCount: Int {
        let valid = currentScanPaths
        return decisions.filter { valid.contains($0.key) && $0.value.decision == "NG" }.count
    }

    var filteredItems: [LegacyItem] {
        var list = allItems

        switch sidebarSelection {
        case .unifiedAll, .all:
            break
        case .recommendation(let rec):
            list = list.filter { $0.recommendation == rec }
        case .decision(let dec):
            list = list.filter { (decisions[$0.path]?.decision ?? "") == dec }
        case .category(let cat):
            list = list.filter { $0.category == cat }
        case .home, .sysprofAll, .both, .mliOnly, .sysprofOnly, .packages:
            return []
        }

        if intelOnlyFilter {
            list = list.filter { $0.isIntelOnly }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter { item in
                item.name.lowercased().contains(q)
                    || item.path.lowercased().contains(q)
                    || item.category.lowercased().contains(q)
                    || item.arch.lowercased().contains(q)
                    || (item.reason?.lowercased().contains(q) ?? false)
                    || (item.vendor?.lowercased().contains(q) ?? false)
                    || (item.package?.lowercased().contains(q) ?? false)
            }
        }

        let recOrder = ["削除候補": 0, "要確認": 1, "削除注意": 2, "対象外": 3]
        switch sortOrder {
        case .recommended:
            list.sort {
                let r0 = recOrder[$0.recommendation] ?? 9
                let r1 = recOrder[$1.recommendation] ?? 9
                if r0 != r1 { return r0 < r1 }
                if $0.age_days != $1.age_days { return $0.age_days > $1.age_days }
                return $0.size_bytes > $1.size_bytes
            }
        case .sizeDesc:
            list.sort { $0.size_bytes > $1.size_bytes }
        case .oldestFirst:
            list.sort { $0.age_days > $1.age_days }
        case .nameAsc:
            list.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }

        return list
    }

    var filteredPackages: [InstalledPackage] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return allPackages }
        return allPackages.filter {
            $0.pkg_id.lowercased().contains(q)
                || $0.version.lowercased().contains(q)
                || $0.location.lowercased().contains(q)
        }
    }

    var selectedItem: LegacyItem? {
        guard let id = selectedItemID else { return nil }
        return filteredItems.first(where: { $0.id == id })
    }

    var comparison: SystemProfilerComparison? {
        report?.system_profiler_comparison
    }

    var filteredComparisonEntries: [ComparisonEntry] {
        guard let entries = comparison?.entries else { return [] }
        var list = entries
        switch sidebarSelection {
        case .sysprofAll:
            list = list.filter { $0.source == "both" || $0.source == "sysprof_only" }
        case .sysprofOnly:
            list = list.filter { $0.source == "sysprof_only" }
        case .both:
            list = list.filter { $0.source == "both" }
        case .mliOnly:
            list = list.filter { $0.source == "mli_only" }
        default:
            return []
        }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.name.lowercased().contains(q)
                    || $0.path.lowercased().contains(q)
                    || $0.diff_reason.lowercased().contains(q)
                    || $0.arch.lowercased().contains(q)
            }
        }
        return list
    }

    var selectedComparisonEntry: ComparisonEntry? {
        guard let id = selectedComparisonID else { return nil }
        return filteredComparisonEntries.first(where: { $0.id == id })
    }

    /// 合計（MLI＋システムレポート）＝ MLI検出全件 + システムレポートのみ（重複なし和集合）
    var unifiedTotalCount: Int {
        scopedItems.count + (comparison?.summary.sysprof_only_count ?? 0)
    }

    var filteredUnifiedRows: [UnifiedDashboardRow] {
        var rows: [UnifiedDashboardRow] = filteredItems.map { .mli($0) }
        if let entries = comparison?.entries {
            var sysOnly = entries.filter { $0.source == "sysprof_only" }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !q.isEmpty {
                sysOnly = sysOnly.filter {
                    $0.name.lowercased().contains(q)
                        || $0.path.lowercased().contains(q)
                        || $0.diff_reason.lowercased().contains(q)
                        || $0.arch.lowercased().contains(q)
                }
            }
            rows.append(contentsOf: sysOnly.map { .sysprofOnly($0) })
        }
        return rows
    }

    var selectedUnifiedRow: UnifiedDashboardRow? {
        guard let id = selectedUnifiedRowID else { return nil }
        return filteredUnifiedRows.first(where: { $0.id == id })
    }

    var filteredTotalSize: String {
        let total = filteredItems.reduce(Int64(0)) { $0 + $1.size_bytes }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    func setDecision(_ value: String, for path: String) {
        var cur = decisions[path] ?? UserDecision(decision: "", memo: "")
        cur.decision = (cur.decision == value) ? "" : value
        decisions[path] = cur
        hasUnexportedDeletes = okCount > 0
        saveDecisions()
    }

    func bulkSetDecision(_ value: String, for paths: [String]) {
        guard !paths.isEmpty else { return }
        for path in paths {
            var cur = decisions[path] ?? UserDecision(decision: "", memo: "")
            // 「全選択(削除)」時は明示的に「残す」を付けた保護項目を上書きしない
            if value == "OK" && cur.decision == "NG" {
                continue
            }
            cur.decision = value
            decisions[path] = cur
        }
        hasUnexportedDeletes = okCount > 0
        saveDecisions()
    }

    func cycleDecision(for path: String) {
        var cur = decisions[path] ?? UserDecision(decision: "", memo: "")
        switch cur.decision {
        case "": cur.decision = "OK"
        case "OK": cur.decision = "NG"
        default: cur.decision = ""
        }
        decisions[path] = cur
        hasUnexportedDeletes = okCount > 0
        saveDecisions()
    }

    func setMemo(_ memo: String, for path: String) {
        var cur = decisions[path] ?? UserDecision(decision: "", memo: "")
        cur.memo = memo
        decisions[path] = cur
        saveDecisions()
    }

    private func loadDecisions() {
        guard let data = try? Data(contentsOf: decisionsURL),
              let decoded = try? JSONDecoder().decode([String: UserDecision].self, from: data)
        else { return }
        decisions = decoded
    }

    private func saveDecisions() {
        do {
            try FileManager.default.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(decisions)
            try data.write(to: decisionsURL, options: .atomic)
        } catch {
            errorMessage = t(
                "仕分け結果の保存に失敗しました (\(decisionsURL.path)): \(error.localizedDescription)",
                "Failed to save triage decisions (\(decisionsURL.path)): \(error.localizedDescription)"
            )
        }
    }

    private func loadCachedReport() {
        guard let data = try? Data(contentsOf: cacheJSONURL),
              let decoded = try? JSONDecoder().decode(ScanReport.self, from: data)
        else { return }
        report = decoded
        selectedItemID = decoded.items.first?.id
    }

    nonisolated static func appendScanLog(_ message: String, to logURL: URL) {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let line = "[\(fmt.string(from: Date()))] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: logURL.path) {
            if let fh = try? FileHandle(forWritingTo: logURL) {
                defer { try? fh.close() }
                _ = try? fh.seekToEnd()
                try? fh.write(contentsOf: data)
            }
        } else {
            try? data.write(to: logURL, options: .atomic)
        }
    }

    func cancelScan() {
        guard isScanning else { return }
        scanWasCancelled = true
        scanCancelFlag.cancel()
        scanTimerTask?.cancel()
        scanTimerTask = nil
        Self.appendScanLog(
            t(
                "ユーザー操作によりスキャンを中止しました（経過 \(scanElapsedSec)秒）",
                "Scan cancelled by user (elapsed \(scanElapsedSec)s)"
            ),
            to: scanLogURL
        )
        progressMessage = t("スキャンを中止しました", "Scan cancelled")
        scanHeartbeatNote = ""
        isScanning = false
    }

    func startScan() {
        guard !isScanning else { return }

        isScanning = true
        errorMessage = nil
        scanWasCancelled = false
        scanTimedOut = false
        let cancelFlag = ScanCancelFlag()
        scanCancelFlag = cancelFlag
        let runID = UUID()
        activeScanRunID = runID
        scanElapsedSec = 0
        scanHeartbeatNote = ""
        progressMessage = t("スキャンを開始しています...", "Starting scan...")

        let outURL = cacheJSONURL
        let logURL = scanLogURL
        let timeoutSec = scanTimeoutSeconds
        let isEnglish = (language == .en)

        Self.appendScanLog(
            isEnglish
                ? "===== Native Swift scan started (v\(appVersionString)) ====="
                : "===== ネイティブ Swift スキャン開始 (v\(appVersionString)) =====",
            to: logURL
        )

        // 経過タイマー・長時間ハートビート・全体タイムアウト監視
        scanTimerTask?.cancel()
        scanTimerTask = Task { @MainActor [weak self] in
            while let self = self, self.isScanning {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, self.isScanning else { break }
                self.scanElapsedSec += 1
                if self.scanElapsedSec == 30 {
                    self.scanHeartbeatNote = self.t(
                        "スキャン継続中です（ファイル数が多い環境では1〜2分かかることがあります）",
                        "Still scanning (environments with many files may take 1–2 minutes)..."
                    )
                    Self.appendScanLog(
                        self.t(
                            "経過 30秒: スキャン継続中 (\(self.progressMessage))",
                            "Elapsed 30s: Still scanning (\(self.progressMessage))"
                        ),
                        to: logURL
                    )
                } else if self.scanElapsedSec == 90 {
                    self.scanHeartbeatNote = self.t(
                        "スキャン継続中です（時間がかかっています。必要に応じて「中止」できます）",
                        "Still scanning (taking longer than usual; you can click Stop anytime)."
                    )
                    Self.appendScanLog(
                        self.t(
                            "経過 90秒: スキャン継続中 (\(self.progressMessage))",
                            "Elapsed 90s: Still scanning (\(self.progressMessage))"
                        ),
                        to: logURL
                    )
                } else if self.scanElapsedSec >= timeoutSec {
                    self.scanTimedOut = true
                    cancelFlag.cancel()
                    Self.appendScanLog(
                        self.t(
                            "全体タイムアウト (\(timeoutSec)秒) のためスキャンを自動停止しました",
                            "Scan stopped automatically due to timeout (\(timeoutSec)s)"
                        ),
                        to: logURL
                    )
                    break
                }
            }
        }

        Task.detached(priority: .userInitiated) {
            let scanner = NativeLegacyScanner(
                oldYears: 3,
                version: appVersionString,
                isEnglish: isEnglish,
                isCancelled: { cancelFlag.isCancelled },
                onProgress: { msg in
                    Self.appendScanLog(msg, to: logURL)
                    Task { @MainActor in
                        guard self.activeScanRunID == runID else { return }
                        self.progressMessage = msg
                    }
                }
            )

            let result = scanner.runScan()

            let (isStale, cancelled, timedOut): (Bool, Bool, Bool) = await MainActor.run {
                guard self.activeScanRunID == runID else {
                    return (true, true, false)
                }
                self.scanTimerTask?.cancel()
                self.scanTimerTask = nil
                return (false, self.scanWasCancelled, self.scanTimedOut)
            }

            if isStale || cancelled { return }
            if timedOut {
                await MainActor.run {
                    self.isScanning = false
                    self.scanHeartbeatNote = ""
                    self.progressMessage = self.t("タイムアウトで停止しました", "Stopped due to timeout")
                    self.errorMessage = self.t(
                        "スキャンが \(timeoutSec) 秒を超えたため安全のため自動停止しました。詳細ログ: \(logURL.path)",
                        "Scan exceeded \(timeoutSec)s and was stopped safely. Log: \(logURL.path)"
                    )
                }
                return
            }

            guard let decoded = result else {
                await MainActor.run {
                    self.isScanning = false
                    self.scanHeartbeatNote = ""
                }
                return
            }

            // キャッシュ JSON 保存
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted]
            if let data = try? enc.encode(decoded) {
                try? data.write(to: outURL, options: .atomic)
            }

            Self.appendScanLog(
                isEnglish
                    ? String(format: "===== Scan completed: %.1fs / %d items found =====", decoded.meta.elapsed_sec, decoded.items.count)
                    : String(format: "===== スキャン完了: %.1f秒 / 検出 %d件 =====", decoded.meta.elapsed_sec, decoded.items.count),
                to: logURL
            )

            await MainActor.run {
                self.report = decoded
                self.isScanning = false
                self.scanHeartbeatNote = ""
                self.progressMessage = self.language == .ja
                    ? String(format: "完了 (%.1f秒)", decoded.meta.elapsed_sec)
                    : String(format: "Done (%.1fs)", decoded.meta.elapsed_sec)
                if self.selectedItemID == nil {
                    self.selectedItemID = decoded.items.first?.id
                }
            }
        }
    }

    @discardableResult
    func exportApprovedJSON() -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "mac_legacy_approved.json"
        panel.title = t("削除リスト (JSON) を書き出す", "Export Delete List (JSON)")

        guard panel.runModal() == .OK, let url = panel.url else { return false }

        struct ApprovedEntry: Codable {
            let path: String
            let name: String
            let category: String
            let recommendation: String
            let memo: String
        }
        struct ExportPayload: Codable {
            let exported_at: String
            let tool: String
            let approved_for_quarantine: [ApprovedEntry]
        }

        let validPaths = currentScanPaths
        let itemMap = Dictionary(uniqueKeysWithValues: allItems.map { ($0.path, $0) })
        let approved = decisions
            .filter { validPaths.contains($0.key) && $0.value.decision == "OK" }
            .sorted { $0.key < $1.key }
            .map { path, dec in
                let it = itemMap[path]
                return ApprovedEntry(
                    path: path,
                    name: it?.name ?? URL(fileURLWithPath: path).lastPathComponent,
                    category: it?.category ?? "",
                    recommendation: it?.recommendation ?? "",
                    memo: dec.memo
                )
            }

        let payload = ExportPayload(
            exported_at: ISO8601DateFormatter().string(from: Date()),
            tool: "Mac Legacy Inspector",
            approved_for_quarantine: approved
        )

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(payload) {
            do {
                try data.write(to: url, options: .atomic)
                hasUnexportedDeletes = false
                return true
            } catch {
                errorMessage = "ファイルの書き出しに失敗しました: \(error.localizedDescription)"
                return false
            }
        }
        return false
    }

    private func shellSingleQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// コメント行への改行・制御文字インジェクションを完全に防止
    private func sanitizeComment(_ s: String) -> String {
        String(s.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) ? Character(" ") : Character($0) })
            .trimmingCharacters(in: .whitespaces)
    }

    @discardableResult
    func exportDeleteScriptTXT() -> Bool {
        let isEN = (language == .en)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "mac_legacy_delete_script.txt"
        panel.title = isEN ? "Export Trash-Move Script (.txt)" : "削除スクリプト (.txt) を書き出す"

        guard panel.runModal() == .OK, let url = panel.url else { return false }

        let validPaths = currentScanPaths
        let itemMap = Dictionary(uniqueKeysWithValues: allItems.map { ($0.path, $0) })
        let cmpMap = Dictionary(uniqueKeysWithValues: (comparison?.entries ?? []).map { ($0.path, $0) })

        let rawTargets = decisions
            .filter { validPaths.contains($0.key) && $0.value.decision == "OK" }
            .sorted { $0.key < $1.key }

        // パスは1文字も改変せず、制御文字・ルート・空パスのみ安全除外
        let targets = rawTargets.filter { pair in
            let p = pair.key
            let hasControl = p.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
            return !p.isEmpty && p != "/" && p.hasPrefix("/") && !hasControl
        }
        let skippedInvalidCount = rawTargets.count - targets.count

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let nowStr = fmt.string(from: Date())

        var lines: [String]
        if isEN {
            lines = [
                "#!/usr/bin/env bash",
                "# ==============================================================================",
                "# Mac Legacy Inspector (MLI) Batch Move-to-Trash Script",
                "# Generated: \(nowStr)",
                "# Items: \(targets.count)" + (skippedInvalidCount > 0 ? " (skipped unsafe paths: \(skippedInvalidCount))" : ""),
                "#",
                "# [How to Use]",
                "# 1. Review the target list below (add # at the start of any line to skip it).",
                "# 2. Running this file as-is will stop immediately due to the safety lock.",
                "# 3. When ready, comment out (add # to) or remove the single safety-lock line",
                "#    below, then run in Terminal:",
                "#      sudo bash mac_legacy_delete_script.txt",
                "# 4. Items on the same volume are moved to ~/.Trash/MLI_Trash_<date>_XXXXXX/",
                "#    with original ownership and permissions preserved, plus manifest.txt.",
                "#    Note: To restore, move items back manually (sudo mv) using manifest.txt.",
                "#    Terminal may need Full Disk Access in System Settings to write to ~/.Trash.",
                "# ==============================================================================",
                "set -u",
                "",
                "# * SAFETY LOCK (comment out this single line with # when ready to execute)",
                "echo \"[SAFETY LOCK] Nothing was moved yet. Review this script, comment out this line, and re-run.\"; exit 1",
                "",
                "REAL_USER=\"${SUDO_USER:-$USER}\"",
                "REAL_HOME=\"$(dscl . -read \"/Users/${REAL_USER}\" NFSHomeDirectory 2>/dev/null | awk '{print $2}')\"",
                "if [[ -z \"${REAL_HOME}\" ]]; then REAL_HOME=\"$HOME\"; fi",
                "TRASH_ROOT=\"${REAL_HOME}/.Trash\"",
                "TRASH_BATCH=\"$(mktemp -d \"${TRASH_ROOT}/MLI_Trash_$(date +%Y%m%d_%H%M%S)_XXXXXX\" 2>/dev/null || true)\"",
                "if [[ -z \"${TRASH_BATCH}\" || ! -d \"${TRASH_BATCH}\" ]]; then",
                "    echo \"[ERROR] Cannot create Trash folder under: ${TRASH_ROOT}\" >&2",
                "    echo \"Grant Full Disk Access to Terminal in System Settings > Privacy & Security, then re-run.\" >&2",
                "    exit 1",
                "fi",
                "MANIFEST=\"${TRASH_BATCH}/manifest.txt\"",
                "if ! echo \"# MLI Trash Manifest ($(date '+%Y-%m-%d %H:%M:%S')) | format: OWNER:GROUP MODE | SRC -> DST\" > \"${MANIFEST}\"; then",
                "    echo \"[ERROR] Cannot write manifest file: ${MANIFEST}\" >&2",
                "    exit 1",
                "fi",
                "TRASH_DEV=\"$(stat -f '%d' \"${TRASH_BATCH}\" 2>/dev/null || echo '')\"",
                "",
                "OK_COUNT=0",
                "SKIP_COUNT=0",
                "FAIL_COUNT=0",
                "",
                "move_to_trash() {",
                "    local src=\"$1\"",
                "    if [[ ! -e \"$src\" && ! -L \"$src\" ]]; then",
                "        echo \"[SKIP] Not found: $src\"",
                "        SKIP_COUNT=$((SKIP_COUNT + 1))",
                "        return 0",
                "    fi",
                "    local src_dev",
                "    src_dev=\"$(stat -f '%d' \"$src\" 2>/dev/null || echo '')\"",
                "    if [[ -n \"${TRASH_DEV}\" && -n \"${src_dev}\" && \"${src_dev}\" != \"${TRASH_DEV}\" ]]; then",
                "        echo \"[SKIP] Different volume (move manually to preserve permissions): $src\" >&2",
                "        SKIP_COUNT=$((SKIP_COUNT + 1))",
                "        return 0",
                "    fi",
                "    local meta",
                "    meta=\"$(stat -f '%Su:%Sg %Lp' \"$src\" 2>/dev/null || echo 'unknown')\"",
                "    local base=\"$(basename \"$src\")\"",
                "    local dst=\"${TRASH_BATCH}/${base}\"",
                "    local n=1",
                "    while [[ -e \"$dst\" || -L \"$dst\" ]]; do",
                "        dst=\"${TRASH_BATCH}/${base}_${n}\"",
                "        n=$((n + 1))",
                "    done",
                "    if ! echo \"${meta} | ${src} -> ${dst}\" >> \"${MANIFEST}\"; then",
                "        echo \"[ERROR] Cannot write to manifest; aborting before moving: $src\" >&2",
                "        exit 1",
                "    fi",
                "    if mv \"$src\" \"$dst\"; then",
                "        OK_COUNT=$((OK_COUNT + 1))",
                "    else",
                "        echo \"# [MOVE FAILED ABOVE] ${src}\" >> \"${MANIFEST}\" 2>/dev/null || true",
                "        echo \"[FAIL] Could not move: $src\" >&2",
                "        FAIL_COUNT=$((FAIL_COUNT + 1))",
                "    fi",
                "}",
                "",
                "# --- Items to Move to Trash (\(targets.count)) ---",
                "",
            ]
        } else {
            lines = [
                "#!/usr/bin/env bash",
                "# ==============================================================================",
                "# Mac Legacy Inspector (MLI) 一括ゴミ箱移動スクリプト",
                "# 生成日時: \(nowStr)",
                "# 対象件数: \(targets.count) 件" + (skippedInvalidCount > 0 ? "（安全除外: \(skippedInvalidCount) 件）" : ""),
                "#",
                "# 【使い方】",
                "# 1. 下の対象リストを目視で確認してください（残したい行は先頭に # を付けて除外）。",
                "# 2. そのまま誤実行しても安全ロックで止まります。",
                "# 3. 実行準備ができたら、下の「安全ロック」の1行に # を付けてコメントアウト（または削除）し、",
                "#    ターミナルで実行してください:",
                "#      sudo bash mac_legacy_delete_script.txt",
                "# 4. 同一ボリューム上の対象は元の所有者・権限を保ったまま ~/.Trash/MLI_Trash_日時_XXXXXX/ へ移動され、",
                "#    元パス・元権限の対応表 (manifest.txt) が記録されます。",
                "#    ※元に戻す場合は manifest.txt を参照して手動 (sudo mv) で戻してください。",
                "#    ※~/.Trash への書き込みにはターミナルの「フルディスクアクセス」が必要な場合があります。",
                "# ==============================================================================",
                "set -u",
                "",
                "# ★ 安全ロック（実行するときはこの1行の先頭に # を付けてコメントアウトしてください）",
                "echo \"[安全ロック] まだ移動は実行されていません。中身を確認のうえ、この行をコメントアウトして再実行してください。\"; exit 1",
                "",
                "REAL_USER=\"${SUDO_USER:-$USER}\"",
                "REAL_HOME=\"$(dscl . -read \"/Users/${REAL_USER}\" NFSHomeDirectory 2>/dev/null | awk '{print $2}')\"",
                "if [[ -z \"${REAL_HOME}\" ]]; then REAL_HOME=\"$HOME\"; fi",
                "TRASH_ROOT=\"${REAL_HOME}/.Trash\"",
                "TRASH_BATCH=\"$(mktemp -d \"${TRASH_ROOT}/MLI_Trash_$(date +%Y%m%d_%H%M%S)_XXXXXX\" 2>/dev/null || true)\"",
                "if [[ -z \"${TRASH_BATCH}\" || ! -d \"${TRASH_BATCH}\" ]]; then",
                "    echo \"[エラー] ゴミ箱フォルダを作成できません: ${TRASH_ROOT}\" >&2",
                "    echo \"システム設定 > プライバシーとセキュリティ > フルディスクアクセス でターミナルを許可してから再実行してください。\" >&2",
                "    exit 1",
                "fi",
                "MANIFEST=\"${TRASH_BATCH}/manifest.txt\"",
                "if ! echo \"# MLI Trash Manifest ($(date '+%Y-%m-%d %H:%M:%S')) | OWNER:GROUP MODE | SRC -> DST\" > \"${MANIFEST}\"; then",
                "    echo \"[エラー] manifest.txt に書き込めません: ${MANIFEST}\" >&2",
                "    exit 1",
                "fi",
                "TRASH_DEV=\"$(stat -f '%d' \"${TRASH_BATCH}\" 2>/dev/null || echo '')\"",
                "",
                "OK_COUNT=0",
                "SKIP_COUNT=0",
                "FAIL_COUNT=0",
                "",
                "move_to_trash() {",
                "    local src=\"$1\"",
                "    if [[ ! -e \"$src\" && ! -L \"$src\" ]]; then",
                "        echo \"[スキップ] 存在しません: $src\"",
                "        SKIP_COUNT=$((SKIP_COUNT + 1))",
                "        return 0",
                "    fi",
                "    local src_dev",
                "    src_dev=\"$(stat -f '%d' \"$src\" 2>/dev/null || echo '')\"",
                "    if [[ -n \"${TRASH_DEV}\" && -n \"${src_dev}\" && \"${src_dev}\" != \"${TRASH_DEV}\" ]]; then",
                "        echo \"[スキップ] 別ボリューム上のため安全のためスキップしました: $src\" >&2",
                "        SKIP_COUNT=$((SKIP_COUNT + 1))",
                "        return 0",
                "    fi",
                "    local meta",
                "    meta=\"$(stat -f '%Su:%Sg %Lp' \"$src\" 2>/dev/null || echo 'unknown')\"",
                "    local base=\"$(basename \"$src\")\"",
                "    local dst=\"${TRASH_BATCH}/${base}\"",
                "    local n=1",
                "    while [[ -e \"$dst\" || -L \"$dst\" ]]; do",
                "        dst=\"${TRASH_BATCH}/${base}_${n}\"",
                "        n=$((n + 1))",
                "    done",
                "    if ! echo \"${meta} | ${src} -> ${dst}\" >> \"${MANIFEST}\"; then",
                "        echo \"[エラー] manifest.txt に追記できないため移動を中止します: $src\" >&2",
                "        exit 1",
                "    fi",
                "    if mv \"$src\" \"$dst\"; then",
                "        OK_COUNT=$((OK_COUNT + 1))",
                "    else",
                "        echo \"# [移動失敗] ${src}\" >> \"${MANIFEST}\" 2>/dev/null || true",
                "        echo \"[失敗] 移動できませんでした: $src\" >&2",
                "        FAIL_COUNT=$((FAIL_COUNT + 1))",
                "    fi",
                "}",
                "",
                "# --- ゴミ箱移動対象リスト (\(targets.count) 件) ---",
                "",
            ]
        }

        for (idx, pair) in targets.enumerated() {
            let path = pair.key
            let dec = pair.value

            let it = itemMap[path]
            let cmp = cmpMap[path]
            let rawName = it?.name ?? cmp?.name ?? URL(fileURLWithPath: path).lastPathComponent
            let name = sanitizeComment(rawName)
            let cat = sanitizeComment(it.map { localizedCategory($0.category) } ?? (cmp != nil ? t("システムレポート", "System Report") : ""))
            let rec = sanitizeComment(it.map { localizedRecommendation($0.recommendation) } ?? (cmp.map { localizedSourceLabel($0.source) } ?? ""))
            let metaParts = [cat, rec].filter { !$0.isEmpty }.joined(separator: " / ")

            lines.append("# [\(idx + 1)/\(targets.count)] \(name)" + (metaParts.isEmpty ? "" : " (\(metaParts))"))
            let cleanMemo = sanitizeComment(dec.memo)
            if !cleanMemo.isEmpty {
                let memoLabel = isEN ? "Note" : "メモ"
                lines.append("# \(memoLabel): \(cleanMemo)")
            }
            lines.append("move_to_trash \(shellSingleQuote(path))")
            lines.append("")
        }

        // 移動した本体ファイルの所有者は変更せず、退避親フォルダと manifest.txt のみユーザー所有にする
        lines.append("if [[ \"${EUID:-$(id -u)}\" -eq 0 && -n \"${REAL_USER}\" && \"${REAL_USER}\" != \"root\" ]]; then")
        lines.append("    chown \"${REAL_USER}\" \"${TRASH_BATCH}\" \"${MANIFEST}\" 2>/dev/null || true")
        lines.append("fi")
        if isEN {
            lines.append("echo \"Done: Moved ${OK_COUNT} / Skipped ${SKIP_COUNT} / Failed ${FAIL_COUNT}\"")
            lines.append("echo \"Trash folder: ${TRASH_BATCH}\"")
        } else {
            lines.append("echo \"完了: 移動成功 ${OK_COUNT} 件 / スキップ ${SKIP_COUNT} 件 / 失敗 ${FAIL_COUNT} 件\"")
            lines.append("echo \"ゴミ箱フォルダ: ${TRASH_BATCH}\"")
        }

        let content = lines.joined(separator: "\n")
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            hasUnexportedDeletes = false
            return true
        } catch {
            errorMessage = isEN
                ? "Failed to export Trash script: \(error.localizedDescription)"
                : "削除スクリプトの書き出しに失敗しました: \(error.localizedDescription)"
            return false
        }
    }
}

// MARK: - Toolbar Compatibility Helper (macOS 14+ / macOS 26 Liquid Glass)

extension ToolbarContent {
    @ToolbarContentBuilder
    func hideSharedBackgroundIfAvailable() -> some ToolbarContent {
        if #available(macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

// MARK: - UI Helpers

let appVersionString: String = {
    (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.6.2"
}()

func recommendationColor(_ rec: String) -> Color {
    switch rec {
    case "削除候補": return Color(red: 0.76, green: 0.26, blue: 0.26)
    case "要確認": return Color(red: 0.76, green: 0.46, blue: 0.12)
    case "削除注意": return Color(red: 0.18, green: 0.46, blue: 0.76)
    default: return Color(red: 0.18, green: 0.56, blue: 0.34)
    }
}

struct BadgeView: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.10))
            .foregroundColor(color)
            .clipShape(Capsule())
    }
}

struct RowDecisionToggleButton: View {
    let decision: String
    let language: AppLanguage
    let action: () -> Void

    private var label: String {
        switch decision {
        case "OK": return language == .ja ? "削除" : "Del"
        case "NG": return language == .ja ? "残す" : "Keep"
        default: return "−"
        }
    }

    private var bgColor: Color {
        switch decision {
        case "OK": return .red
        case "NG": return .green
        default: return Color.secondary.opacity(0.12)
        }
    }

    private var fgColor: Color {
        decision.isEmpty ? .secondary : .white
    }

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption2.weight(.bold))
                .frame(width: 40, height: 19)
                .background(bgColor)
                .foregroundColor(fgColor)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .help(language == .ja
            ? "クリックで切替: 未設定 → 削除 → 残す → 未設定"
            : "Click to cycle: Unset → Delete → Keep → Unset")
    }
}

func buildAIPrompt(
    language: AppLanguage = .ja,
    name: String,
    path: String,
    category: String,
    arch: String,
    modified: String,
    size: String,
    status: String,
    vendor: String,
    pkg: String,
    reason: String
) -> String {
    if language == .en {
        var lines: [String] = [
            "Please tell me about the following file/app on my Apple Silicon Mac:",
            "1. What software or system component is this?",
            "2. Is it safe to remove on Apple Silicon macOS? (Please explain any side effects or reasons to keep it.)",
            "",
            "- Name: \(name)",
            "- Path: \(path)",
        ]
        if !category.isEmpty { lines.append("- Category: \(category)") }
        if !arch.isEmpty { lines.append("- Architecture: \(arch)") }
        if !modified.isEmpty { lines.append("- Last Modified: \(modified)") }
        if !size.isEmpty { lines.append("- Size: \(size)") }
        if !status.isEmpty { lines.append("- Status: \(status)") }
        if !vendor.isEmpty { lines.append("- Vendor / Source: \(vendor)") }
        if !pkg.isEmpty { lines.append("- Package: \(pkg)") }
        if !reason.isEmpty { lines.append("- Reason / Notes: \(reason)") }
        return lines.joined(separator: "\n")
    }
    var lines: [String] = [
        "以下の Mac 上のファイル／アプリについて教えてください。",
        "1. これは何のソフト・ファイルですか？",
        "2. Apple Silicon 環境で削除しても安全ですか？（残すべき理由や影響があれば教えてください）",
        "",
        "- 名前: \(name)",
        "- パス: \(path)",
    ]
    if !category.isEmpty { lines.append("- 分類: \(category)") }
    if !arch.isEmpty { lines.append("- アーキテクチャ: \(arch)") }
    if !modified.isEmpty { lines.append("- 最終更新日時: \(modified)") }
    if !size.isEmpty { lines.append("- 容量: \(size)") }
    if !status.isEmpty { lines.append("- 稼働状況: \(status)") }
    if !vendor.isEmpty { lines.append("- 開発元 / 取得元: \(vendor)") }
    if !pkg.isEmpty { lines.append("- パッケージ: \(pkg)") }
    if !reason.isEmpty { lines.append("- 判定根拠 / 備考: \(reason)") }
    return lines.joined(separator: "\n")
}

// MARK: - Main Content View

struct ContentView: View {
    @StateObject private var vm = InspectorViewModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(vm: vm)
                .navigationSplitViewColumnWidth(min: 210, ideal: 245, max: 300)
        } detail: {
            if vm.sidebarSelection == .home {
                TopMenuView(vm: vm)
            } else {
                HSplitView {
                    Group {
                        switch vm.sidebarSelection {
                        case .packages:
                            PackageListView(vm: vm)
                        case .unifiedAll, .sysprofAll, .both, .mliOnly, .sysprofOnly:
                            ComparisonListView(vm: vm)
                        case .all, .recommendation, .decision, .category, .home:
                            ItemListView(vm: vm)
                        }
                    }
                    .frame(minWidth: 395, idealWidth: 470, maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)

                    Group {
                        switch vm.sidebarSelection {
                        case .packages:
                            VStack(spacing: 12) {
                                Image(systemName: "shippingbox")
                                    .font(.system(size: 40))
                                    .foregroundStyle(.secondary)
                                Text(vm.t("インストール済みパッケージ履歴", "Installed Package History"))
                                    .font(.headline)
                                Text(vm.t(
                                    "pkgutil --pkgs で記録されている Apple 純正以外のパッケージ一覧です。",
                                    "Non-Apple installer packages recorded by pkgutil --pkgs."
                                ))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(32)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        case .unifiedAll:
                            if let row = vm.selectedUnifiedRow {
                                switch row {
                                case .mli(let item):
                                    DetailInspectorView(vm: vm, item: item)
                                case .sysprofOnly(let entry):
                                    ComparisonDetailView(vm: vm, entry: entry)
                                }
                            } else {
                                detailPlaceholderView(
                                    icon: "doc.text.magnifyingglass",
                                    title: vm.t("項目を選択すると詳細が表示されます", "Select an item to view details")
                                )
                            }
                        case .sysprofAll, .both, .mliOnly, .sysprofOnly:
                            if let entry = vm.selectedComparisonEntry {
                                ComparisonDetailView(vm: vm, entry: entry)
                            } else {
                                detailPlaceholderView(
                                    icon: "doc.text.magnifyingglass",
                                    title: vm.t("項目を選択すると詳細が表示されます", "Select an item to view details")
                                )
                            }
                        case .all, .recommendation, .decision, .category, .home:
                            if let item = vm.selectedItem {
                                DetailInspectorView(vm: vm, item: item)
                            } else {
                                detailPlaceholderView(
                                    icon: "doc.text.magnifyingglass",
                                    title: vm.t("項目を選択すると詳細が表示されます", "Select an item to view details")
                                )
                            }
                        }
                    }
                    .frame(minWidth: 320, idealWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 18) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("Mac Legacy Inspector (MLI)")
                            .font(.system(size: 14, weight: .semibold))
                        Text("v\(appVersionString)")
                            .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    HStack(alignment: .center, spacing: 5) {
                        Text(vm.t("Intel専用のみ表示", "Intel Only"))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Toggle("", isOn: $vm.intelOnlyFilter)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                    .offset(y: 1.5)
                    .help(vm.t("一覧を Intel 専用バイナリのみに絞り込みます", "Filter list to Intel-only binaries"))
                }
                .padding(.leading, 10)
                .fixedSize()
            }
            .hideSharedBackgroundIfAvailable()

            ToolbarItem(placement: .automatic) {
                if vm.isScanning {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.small)
                        Text(vm.t("スキャン中 (\(vm.scanElapsedSec)秒)", "Scanning (\(vm.scanElapsedSec)s)"))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .offset(y: 1.5)
                } else if let meta = vm.report?.meta {
                    let shortTime = meta.generated_at.count >= 16 ? String(meta.generated_at.dropFirst(5).prefix(11)) : meta.generated_at
                    let secUnit = vm.t("秒", "s")
                    Text("\(shortTime) (\(String(format: "%.1f", meta.elapsed_sec))\(secUnit))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .offset(y: 1.5)
                        .help(vm.t(
                            "最終調査: \(meta.generated_at) (\(String(format: "%.1f秒", meta.elapsed_sec)))",
                            "Last Scan: \(meta.generated_at) (\(String(format: "%.1fs", meta.elapsed_sec)))"
                        ))
                }
            }
            .hideSharedBackgroundIfAvailable()

            ToolbarItemGroup(placement: .primaryAction) {
                if vm.isScanning {
                    Button {
                        vm.cancelScan()
                    } label: {
                        Label(vm.t("中止", "Stop"), systemImage: "stop.circle")
                    }
                    .help(vm.t("スキャンを中止", "Stop Scan"))
                } else {
                    Button {
                        vm.startScan()
                    } label: {
                        Label(vm.t("再スキャン", "Rescan"), systemImage: "arrow.clockwise")
                    }
                    .help(vm.t("スキャンを実行", "Run Scan"))
                }

                Menu {
                    Button {
                        vm.exportDeleteScriptTXT()
                    } label: {
                        Label(vm.t("削除スクリプトを書き出す (.txt)", "Export Trash Script (.txt)"), systemImage: "terminal")
                    }

                    Button {
                        vm.exportApprovedJSON()
                    } label: {
                        Label(vm.t("削除リストを書き出す (.json)", "Export Delete List (.json)"), systemImage: "doc.text")
                    }
                } label: {
                    Label(vm.t("書き出し (\(vm.okCount))", "Export (\(vm.okCount))"), systemImage: "square.and.arrow.up")
                }
                .help(vm.t("「削除」を付けた項目をスクリプト(.txt)またはJSONで書き出し", "Export items marked for deletion as Trash script (.txt) or JSON"))
                .disabled(vm.okCount == 0)
            }
        }
        .alert(vm.t("エラー", "Error"), isPresented: Binding(get: { vm.errorMessage != nil }, set: { if !$0 { vm.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .sheet(isPresented: $vm.showHelpSheet) {
            DetailedHelpSheetView(vm: vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openMLIHelp)) { _ in
            vm.showHelpSheet = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .setMLILanguage)) { note in
            if let lang = note.object as? AppLanguage {
                vm.language = lang
            }
        }
        .background(WindowCloseInterceptor(vm: vm))
    }

    private func detailPlaceholderView(icon: String, title: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Top Menu View (5カテゴリ・12メニューガイド)

struct TopMenuView: View {
    @ObservedObject var vm: InspectorViewModel

    private let columns = [
        GridItem(.flexible(minimum: 260), spacing: 12),
        GridItem(.flexible(minimum: 260), spacing: 12),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // ツール概要 + スキャンボタン & 詳細ヘルプリンク（上下配置）
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            FlowLayout(spacing: 0) {
                                Text(vm.t(
                                    "Apple Silicon Mac に残っている古いIntel専用アプリや常駐設定、残骸ファイルを、",
                                    "Audit and triage legacy Intel-only apps, launch agents/daemons, and leftovers "
                                ))
                                Text(vm.t(
                                    "棚卸し・仕分けするツールです。",
                                    "remaining on your Apple Silicon Mac."
                                ))
                            }
                            .font(.callout)
                            .foregroundStyle(.primary)
                            if vm.isScanning {
                                Text(vm.t(
                                    "\(vm.progressMessage)（経過 \(vm.scanElapsedSec)秒）",
                                    "Scanning... (\(vm.scanElapsedSec)s elapsed)"
                                ))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !vm.scanHeartbeatNote.isEmpty {
                                    Text(vm.scanHeartbeatNote)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.orange)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            } else if let meta = vm.report?.meta {
                                Text(vm.t(
                                    "最新の調査結果を表示しています（最終調査: \(meta.generated_at) / \(String(format: "%.1f秒", meta.elapsed_sec))）。",
                                    "Showing latest scan results (Last scan: \(meta.generated_at) / \(String(format: "%.1fs", meta.elapsed_sec)))."
                                ))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(vm.t(
                                    "初回起動時は「スキャン開始」を押してください。",
                                    "Click \"Start Scan\" to inspect this Mac."
                                ))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.orange)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        VStack(alignment: .center, spacing: 5) {
                            if vm.isScanning {
                                Button {
                                    vm.cancelScan()
                                } label: {
                                    Label(vm.t("スキャン中止", "Stop Scan"), systemImage: "stop.fill")
                                        .font(.callout.weight(.semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .controlSize(.large)
                                .fixedSize()
                            } else {
                                Button {
                                    vm.startScan()
                                } label: {
                                    Label(
                                        vm.report == nil ? vm.t("スキャン開始", "Start Scan") : vm.t("再スキャン", "Rescan"),
                                        systemImage: "magnifyingglass"
                                    )
                                    .font(.callout.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .fixedSize()
                            }

                            HStack(spacing: 10) {
                                Button {
                                    vm.showHelpSheet = true
                                } label: {
                                    Label(vm.t("詳細ヘルプを見る", "Help"), systemImage: "questionmark.circle")
                                        .font(.caption.weight(.medium))
                                }
                                .buttonStyle(.link)

                                Button {
                                    vm.language = (vm.language == .ja) ? .en : .ja
                                } label: {
                                    Label(vm.language == .ja ? "English" : "Japanese", systemImage: "globe")
                                        .font(.caption.weight(.medium))
                                }
                                .buttonStyle(.link)
                                .help(vm.t("英語表示に切り替え", "Switch to Japanese"))
                            }
                        }

                        Spacer(minLength: 0)
                    }

                    if vm.report != nil {
                        Text(vm.t(
                            "各カードをクリックすると該当メニューへ移動します。一覧右端の「− / 削除 / 残す」で仕分け後、右上共有メニューや「削除」画面から一括ゴミ箱移動スクリプト（.txt）を書き出せます。",
                            "Click any card to open its list. Use the \"− / Del / Keep\" button on each row to triage, then export a safe Trash-move script (.txt) from the top-right Share menu or the Delete list."
                        ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08))
                .cornerRadius(9)

                // 1. 調査結果（6メニュー）
                topSection(
                    number: "1",
                    title: vm.t("調査結果", "Scan Results"),
                    subtitle: vm.t("MLI 直接スキャンと macOS システムレポートの全体・比較結果", "Combined MLI direct scan and macOS System Report comparison")
                ) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        menuCard(
                            icon: "square.grid.2x2.fill", color: .indigo,
                            title: vm.t("合計（MLI＋システムレポート）", "Total (MLI + System Report)"),
                            count: vm.unifiedTotalCount,
                            description: vm.t(
                                "MLI調査結果とシステムレポートのみを重複なしで合わせた全件一覧です。",
                                "Deduplicated union of all MLI items and System Report-only Intel/32-bit apps."
                            )
                        ) { vm.sidebarSelection = .unifiedAll }

                        menuCard(
                            icon: "tray.full", color: .blue,
                            title: vm.t("MLI調査結果", "MLI Scan Results"),
                            count: vm.scopedItems.count,
                            description: vm.t(
                                "アプリ・/usr/local・KEXT・常駐設定・Application Support等のMLI直接スキャン全件です。",
                                "All items found by MLI direct scan: apps, /usr/local, KEXTs, launchd items, and leftovers."
                            )
                        ) { vm.sidebarSelection = .all }

                        menuCard(
                            icon: "desktopcomputer", color: .cyan,
                            title: vm.t("システムレポート（Intel+32bit）", "System Report (Intel+32-bit)"),
                            count: vm.comparison?.summary.sysprof_intel_count ?? 0,
                            description: vm.t(
                                "macOS標準のシステムレポート（system_profiler）が検出したIntel/32bitアプリ全件です。",
                                "All Intel and 32-bit applications reported by macOS System Report (system_profiler)."
                            )
                        ) { vm.sidebarSelection = .sysprofAll }

                        menuCard(
                            icon: "checkmark.seal", color: .green,
                            title: vm.t("両方で一致", "Matched Both"),
                            count: vm.comparison?.summary.both_count ?? 0,
                            description: vm.t(
                                "MLIとシステムレポートの両方で検出されたIntel専用アプリの一覧です。",
                                "Intel-only apps detected by both MLI and macOS System Report."
                            )
                        ) { vm.sidebarSelection = .both }

                        menuCard(
                            icon: "sparkles", color: .purple,
                            title: vm.t("MLIのみ（アプリ）", "MLI Only (Apps)"),
                            count: vm.comparison?.summary.mli_only_app_count ?? 0,
                            description: vm.t(
                                "システムレポートに出ず、MLIの直接バイナリ解析のみで検出したアプリです。",
                                "Apps detected only by MLI's direct Mach-O binary inspection."
                            )
                        ) { vm.sidebarSelection = .mliOnly }

                        menuCard(
                            icon: "doc.text.magnifyingglass", color: .orange,
                            title: vm.t("システムレポートのみ", "System Report Only"),
                            count: vm.comparison?.summary.sysprof_only_count ?? 0,
                            description: vm.t(
                                "深いサブフォルダやプリンタドライバ配下など、システムレポート側のみで検出されたアプリです。",
                                "Apps found only by System Report (e.g., deep subfolders or /Library/Printers)."
                            )
                        ) { vm.sidebarSelection = .sysprofOnly }
                    }
                }

                // 2. 判定で絞り込み（3メニュー）
                topSection(
                    number: "2",
                    title: vm.t("判定で絞り込み", "Filter by Assessment"),
                    subtitle: vm.t("安全性と古さ・稼働状況に基づく自動分類", "Automatic classification based on safety, age, and runtime status")
                ) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        menuCard(
                            icon: "trash", color: .red,
                            title: vm.t("削除候補", "Delete Candidates"),
                            count: vm.countForRecommendation("削除候補"),
                            description: vm.t(
                                "停止中かつIntel専用＋3年以上未更新、リンク切れ常駐設定、未ロードKEXTなど不要度が高い項目です。",
                                "Stopped Intel-only items older than 3 years, broken launchd plists, or unloaded KEXTs."
                            )
                        ) { vm.sidebarSelection = .recommendation("削除候補") }

                        menuCard(
                            icon: "exclamationmark.triangle", color: .orange,
                            title: vm.t("要確認", "Needs Review"),
                            count: vm.countForRecommendation("要確認"),
                            description: vm.t(
                                "Intel専用だが3年以内に更新あり、または3年以上未更新のデータなど人間の判断が必要な項目です。",
                                "Recently updated Intel-only items or older non-binary leftovers requiring manual review."
                            )
                        ) { vm.sidebarSelection = .recommendation("要確認") }

                        menuCard(
                            icon: "shield.lefthalf.filled", color: .blue,
                            title: vm.t("削除注意（稼働/登録）", "Caution (Active/Registered)"),
                            count: vm.countForRecommendation("削除注意"),
                            description: vm.t(
                                "現在プロセス稼働中・launchd登録中・KEXTロード中など、いきなり消すと影響が出る項目です。",
                                "Currently running processes, registered launchd jobs, or loaded KEXTs."
                            )
                        ) { vm.sidebarSelection = .recommendation("削除注意") }
                    }
                }

                // 3. あなたの仕分け（2メニュー）
                topSection(
                    number: "3",
                    title: vm.t("あなたの仕分け", "Your Triage"),
                    subtitle: vm.t("「削除 / 残す」を付けた確認済みリスト", "Items you marked as Delete or Keep")
                ) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        menuCard(
                            icon: "trash.circle.fill", color: .red,
                            title: vm.t("削除", "Delete"),
                            count: vm.okCount,
                            description: vm.t(
                                "削除対象に仕分けした項目です。一括ゴミ箱移動スクリプト（.txt）や削除リスト（.json）を書き出せます。",
                                "Items marked for deletion. Export as a safe Trash-move script (.txt) or JSON list."
                            )
                        ) { vm.sidebarSelection = .decision("OK") }

                        menuCard(
                            icon: "hand.raised.fill", color: .green,
                            title: vm.t("残す", "Keep"),
                            count: vm.ngCount,
                            description: vm.t(
                                "まだ使う・残すべきと判断した保護対象です。「全選択(削除)」でも上書きされません。",
                                "Protected items you chose to keep. Preserved even when using \"Select All (Delete)\"."
                            )
                        ) { vm.sidebarSelection = .decision("NG") }
                    }
                }

                // 4. 分類（場所・種別ごと）
                topSection(
                    number: "4",
                    title: vm.t("分類", "Categories"),
                    subtitle: vm.t("ファイルの場所・種類ごとの一覧（クリックで直接開きます）", "Browse by file location and type (click to open)")
                ) {
                    if vm.categories.isEmpty {
                        Text(vm.t("スキャン結果がありません", "No scan results yet"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        FlowLayout(spacing: 8) {
                            ForEach(vm.categories, id: \.name) { cat in
                                Button {
                                    vm.sidebarSelection = .category(cat.name)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "folder")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(vm.localizedCategory(cat.name))
                                            .font(.callout.weight(.medium))
                                        Text("\(cat.count)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1)
                                            .background(Color.secondary.opacity(0.14))
                                            .clipShape(Capsule())
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(nsColor: .controlBackgroundColor))
                                    .cornerRadius(8)
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // 5. その他（1メニュー）
                topSection(
                    number: "5",
                    title: vm.t("その他", "Other"),
                    subtitle: vm.t("インストーラ履歴などの補助情報", "Additional reference information")
                ) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        menuCard(
                            icon: "shippingbox", color: .purple,
                            title: vm.t("パッケージ履歴", "Package History"),
                            count: vm.allPackages.count,
                            description: vm.t(
                                "pkgutil --pkgs に記録されている Apple 純正以外のインストール済みパッケージ履歴一覧です。",
                                "Non-Apple installer packages recorded by pkgutil --pkgs."
                            )
                        ) { vm.sidebarSelection = .packages }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func topSection<Content: View>(
        number: String,
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(number)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(Color.indigo)
                    .clipShape(Circle())
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            content()
        }
    }

    private func menuCard(
        icon: String,
        color: Color,
        title: String,
        count: Int,
        description: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(color)
                        .frame(width: 20)
                    Text(title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(vm.language == .ja ? "\(count) 件" : "\(count)")
                        .font(.callout.weight(.bold).monospacedDigit())
                        .foregroundStyle(color)
                }
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(9)
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Detailed Help Sheet

struct DetailedHelpSheetView: View {
    @ObservedObject var vm: InspectorViewModel
    @Environment(\.dismiss) private var dismiss

    private var readmeURL: URL? {
        let dir = Bundle.main.bundleURL.deletingLastPathComponent()
        let url = dir.appendingPathComponent("README.md")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var scanLogURL: URL? {
        FileManager.default.fileExists(atPath: vm.scanLogURL.path) ? vm.scanLogURL : nil
    }

    @State private var copiedResetCmd = false
    private let resetCommand = "rm -rf \"$HOME/Library/Application Support/Mac Legacy Inspector\" && defaults delete com.iorisoft.mac-legacy-inspector 2>/dev/null; rm -rf \"$HOME/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState\""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(vm.t("Mac Legacy Inspector (MLI) 詳細ヘルプ", "Mac Legacy Inspector (MLI) Help"), systemImage: "questionmark.circle.fill")
                    .font(.headline)
                Spacer()
                if let logURL = scanLogURL {
                    Button {
                        NSWorkspace.shared.open(logURL)
                    } label: {
                        Label(vm.t("scan.log を開く", "Open scan.log"), systemImage: "doc.plaintext")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                if let url = readmeURL {
                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Label(vm.t("README.md を開く", "Open README.md"), systemImage: "doc.text")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                Button(vm.t("閉じる", "Close")) {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(14)
            .background(.bar)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if vm.language == .ja {
                        helpSection("1. このツールの目的", items: [
                            "Apple Silicon Mac に残っている古いIntel専用アプリや常駐設定、残骸ファイルを横断的に調査し、棚卸し・仕分けするためのツールです。",
                            "スキャンや仕分けの操作だけではファイルは変更されず、内容を確認したうえで安全に整理を進められます。",
                        ])

                        helpSection("2. 基本的な使い方（仕分け操作）", items: [
                            "一覧の各行右端にある「− / 削除 / 残す」ボタンをクリックすると、1回目: 削除 → 2回目: 残す → 3回目: 未設定 の順で切り替わります。",
                            "一覧上部の「全選択(削除)」「全解除」ボタンで、現在表示中（検索・フィルタ後）の項目をまとめて選択・解除できます（「残す」を付けた項目は全選択でも保護されます）。",
                            "行本体をクリックすると右ペインに詳細・判定根拠が表示され、「Finderで表示」「パスをコピー」「AIに相談コピー」が使えます。",
                            "仕分け結果とメモは ~/Library/Application Support/Mac Legacy Inspector/decisions.json に自動保存されます。",
                        ])

                        helpSection("3. 判定（削除候補・要確認・削除注意）の基準", items: [
                            "削除注意（稼働/登録）: 現在プロセス稼働中、launchd 登録中、または KEXT ロード中の項目。いきなり消すと動作中の機能に影響が出るため最優先で保護されます。",
                            "削除候補: 停止中かつ「Intel 専用バイナリ＋最終更新から3年以上経過」、またはリンク切れ常駐設定・未ロード KEXT など不要度が高い項目。",
                            "要確認: Intel 専用だが3年以内に更新があるもの、または ARM/Universal・データ類で3年以上未更新のものなど人間の確認が必要な項目。",
                        ])

                        helpSection("4. システムレポートとの比較メニューについて", items: [
                            "合計（MLI＋システムレポート）: MLI 調査結果と、システムレポート側のみで検出されたアプリを重複なしで合わせた全件です。",
                            "システムレポートのみ: /Library/Printers 配下や深いサブフォルダなど、Spotlight 経由のシステムレポートだけで見つかる Intel/32bit アプリです。",
                            "ツールバーの「Intel専用のみ表示」スイッチを ON にすると、MLI 側の一覧と件数バッジが Intel 専用バイナリのみに絞り込まれます。",
                        ])

                        helpSection("5. 一括ゴミ箱移動スクリプト（.txt）の使い方", items: [
                            "「削除」を付けた項目は、右上ツールバーの共有メニュー（↑）または「削除」一覧の「スクリプト出力(.txt)」からシェルスクリプトとして書き出せます。",
                            "誤実行を防ぐため先頭に1行の安全ロック（exit 1）が入っています。中身を確認のうえ、その1行の先頭に # を付けてコメントアウトしてからターミナルで `sudo bash mac_legacy_delete_script.txt` を実行してください。",
                            "対象は直接消去されず、Finder のゴミ箱内 `~/.Trash/MLI_Trash_日時/` フォルダへまとまって移動されます（元パス対応表 manifest.txt 付き）。問題なければ「ゴミ箱を空にする」で完全削除できます。",
                        ])

                        helpSection("6. データ保存場所と初期化・アンインストール", items: [
                            "仕分け結果・キャッシュ・ログ: ~/Library/Application Support/Mac Legacy Inspector/（decisions.json / scan_result.json / scan.log）",
                            "アプリ設定（言語設定など）: ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist（ウィンドウ復元状態: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState）",
                            "設定・データを初期化する場合はアプリ終了後に下のコマンドをターミナルで実行してください。",
                            "完全アンインストールする場合は、上記に加えて /Applications/Mac Legacy Inspector.app を削除（ゴミ箱へ移動）してください。",
                        ])
                    } else {
                        helpSection("1. Purpose", items: [
                            "Mac Legacy Inspector (MLI) audits and triages legacy Intel-only apps, launch agents/daemons, KEXTs, /usr/local tools, and leftover files on Apple Silicon Macs.",
                            "Scanning and triaging inside MLI never modifies or deletes your files directly.",
                        ])

                        helpSection("2. How to Triage Items", items: [
                            "Click the \"− / Del / Keep\" button on the right edge of any row to cycle: 1st click = Delete, 2nd click = Keep, 3rd click = Unset.",
                            "Use \"Select All (Del)\" and \"Clear All\" above the list to bulk-update currently visible items. Items marked \"Keep\" are protected from \"Select All (Del)\".",
                            "Click any row to inspect full details, paths, signatures, and reasons on the right pane, with quick actions to Reveal in Finder, Copy Path, or Copy AI Prompt.",
                            "Your decisions and notes are automatically saved in ~/Library/Application Support/Mac Legacy Inspector/decisions.json.",
                        ])

                        helpSection("3. Assessment Categories", items: [
                            "Caution (Active/Registered): Currently running processes, registered launchd jobs, or loaded KEXTs. Review carefully before removing.",
                            "Delete Candidates: Stopped Intel-only binaries older than 3 years, broken launchd plists with missing targets, or unloaded KEXTs.",
                            "Needs Review: Intel-only items updated within 3 years, or non-binary/Universal leftovers older than 3 years that need human judgment.",
                        ])

                        helpSection("4. System Report Comparison", items: [
                            "Total (MLI + System Report): Deduplicated union of all MLI items and System Report-only Intel/32-bit apps.",
                            "System Report Only: Intel/32-bit apps found via Spotlight/System Report outside standard /Applications depth (e.g., /Library/Printers).",
                            "Toggle \"Intel Only\" in the toolbar to filter MLI lists and sidebar counts to Intel-only binaries.",
                        ])

                        helpSection("5. Exporting a Safe Trash-Move Script (.txt)", items: [
                            "Export items marked \"Delete\" from the top-right Share menu or the \"Export Script (.txt)\" button in the Delete list.",
                            "A 1-line safety lock (exit 1) at the top prevents accidental execution. Review the file, comment out that single lock line with #, and run `sudo bash mac_legacy_delete_script.txt` in Terminal.",
                            "Files are moved safely into `~/.Trash/MLI_Trash_<timestamp>/` along with a `manifest.txt` mapping original paths, so you can restore anything or empty Trash in Finder when ready.",
                        ])

                        helpSection("6. Data Storage, Reset & Uninstall", items: [
                            "Triage decisions, scan cache & logs: ~/Library/Application Support/Mac Legacy Inspector/ (decisions.json, scan_result.json, scan.log).",
                            "App preferences (language, window state): ~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist (saved state: ~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState).",
                            "To reset all settings and data, quit MLI and run the command below in Terminal.",
                            "To completely uninstall MLI, also move /Applications/Mac Legacy Inspector.app to the Trash.",
                        ])
                    }

                    // 初期化コマンドボックス（コピーボタン付き）
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(vm.t("設定・データ初期化コマンド（終了後にターミナルで実行）", "Reset Command (Quit MLI, then run in Terminal)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(resetCommand, forType: .string)
                                copiedResetCmd = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copiedResetCmd = false
                                }
                            } label: {
                                Label(
                                    copiedResetCmd ? vm.t("コピーしました", "Copied") : vm.t("コマンドをコピー", "Copy Command"),
                                    systemImage: copiedResetCmd ? "checkmark" : "doc.on.doc"
                                )
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        Text(resetCommand)
                            .font(.system(.caption, design: .monospaced))
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
                .textSelection(.enabled)
                .padding(20)
            }
        }
        .frame(width: 640, height: 540)
    }

    private func helpSection(_ title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            ForEach(items, id: \.self) { line in
                HStack(alignment: .top, spacing: 6) {
                    Text("•")
                        .foregroundStyle(.secondary)
                    Text(line)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @ObservedObject var vm: InspectorViewModel

    var body: some View {
        List(selection: $vm.sidebarSelection) {
            Section {
                Label(vm.t("トップ（メニュー一覧）", "Top Menu"), systemImage: "house.fill")
                    .tag(SidebarSelection.home)
            }

            Section(vm.t("調査結果", "Scan Results")) {
                sidebarRow(
                    vm.t("合計（MLI＋システムレポート）", "Total (MLI + SysReport)"),
                    icon: "square.grid.2x2.fill",
                    color: .indigo,
                    count: vm.unifiedTotalCount,
                    tag: .unifiedAll
                )
                sidebarRow(
                    vm.t("MLI調査結果", "MLI Scan Results"),
                    icon: "tray.full",
                    color: .blue,
                    count: vm.scopedItems.count,
                    tag: .all
                )
                sidebarRow(
                    vm.t("システムレポート（Intel+32bit）", "System Report (Intel)"),
                    icon: "desktopcomputer",
                    color: .cyan,
                    count: vm.comparison?.summary.sysprof_intel_count ?? 0,
                    tag: .sysprofAll
                )
                sidebarRow(
                    vm.t("両方で一致", "Matched Both"),
                    icon: "checkmark.seal",
                    color: .green,
                    count: vm.comparison?.summary.both_count ?? 0,
                    tag: .both
                )
                sidebarRow(
                    vm.t("MLIのみ（アプリ）", "MLI Only (Apps)"),
                    icon: "sparkles",
                    color: .purple,
                    count: vm.comparison?.summary.mli_only_app_count ?? 0,
                    tag: .mliOnly
                )
                sidebarRow(
                    vm.t("システムレポートのみ", "System Report Only"),
                    icon: "doc.text.magnifyingglass",
                    color: .orange,
                    count: vm.comparison?.summary.sysprof_only_count ?? 0,
                    tag: .sysprofOnly
                )
            }

            Section(vm.t("判定で絞り込み", "Assessment")) {
                sidebarRow(vm.t("削除候補", "Delete Candidates"), icon: "trash", color: .red, count: vm.countForRecommendation("削除候補"), tag: .recommendation("削除候補"))
                sidebarRow(vm.t("要確認", "Needs Review"), icon: "exclamationmark.triangle", color: .orange, count: vm.countForRecommendation("要確認"), tag: .recommendation("要確認"))
                sidebarRow(vm.t("削除注意 (稼働/登録)", "Caution (Active)"), icon: "shield.lefthalf.filled", color: .blue, count: vm.countForRecommendation("削除注意"), tag: .recommendation("削除注意"))
            }

            Section(vm.t("あなたの仕分け", "Your Triage")) {
                sidebarRow(vm.t("削除", "Delete"), icon: "trash.circle.fill", color: .red, count: vm.okCount, tag: .decision("OK"))
                sidebarRow(vm.t("残す", "Keep"), icon: "hand.raised.fill", color: .green, count: vm.ngCount, tag: .decision("NG"))
            }

            Section(vm.t("分類", "Categories")) {
                ForEach(vm.categories, id: \.name) { cat in
                    sidebarRow(vm.localizedCategory(cat.name), icon: "folder", color: .secondary, count: cat.count, tag: .category(cat.name))
                }
            }

            Section(vm.t("その他", "Other")) {
                sidebarRow(vm.t("パッケージ履歴", "Package History"), icon: "shippingbox", color: .purple, count: vm.allPackages.count, tag: .packages)
            }
        }
        .listStyle(.sidebar)
    }

    private func sidebarRow(_ title: String, icon: String, color: Color, count: Int, tag: SidebarSelection) -> some View {
        HStack {
            Label {
                Text(title)
                    .lineLimit(1)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(color)
            }
            Spacer()
            Text("\(count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color.secondary.opacity(0.12))
                .clipShape(Capsule())
        }
        .tag(tag)
    }
}

// MARK: - Center List View

struct ItemListView: View {
    @ObservedObject var vm: InspectorViewModel

    var body: some View {
        VStack(spacing: 0) {
            // 検索 & ソートバー
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(vm.t("名前・パス・根拠・署名で検索...", "Search by name, path, reason, vendor..."), text: $vm.searchText)
                        .textFieldStyle(.plain)
                    if !vm.searchText.isEmpty {
                        Button {
                            vm.searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(nsColor: .textBackgroundColor))
                .cornerRadius(7)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

                Picker(vm.t("並び順", "Sort"), selection: $vm.sortOrder) {
                    ForEach(SortOrder.allCases) { order in
                        Text(order.label(vm.language)).tag(order)
                    }
                }
                .labelsHidden()
                .frame(width: 135)
            }
            .padding(10)
            .background(.bar)

            // サマリー行 + 一括選択/解除
            HStack(spacing: 8) {
                Text(vm.t("表示: \(vm.filteredItems.count) 件", "Showing: \(vm.filteredItems.count)"))
                    .font(.caption.weight(.medium))
                Text(vm.t("・合計 \(vm.filteredTotalSize)", "• Total \(vm.filteredTotalSize)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !vm.filteredItems.isEmpty {
                    let paths = vm.filteredItems.map { $0.path }
                    let hasAnyDecision = paths.contains { !(vm.decisions[$0]?.decision ?? "").isEmpty }
                    if vm.sidebarSelection == .decision("OK") {
                        Button(vm.t("スクリプト出力(.txt)", "Export Script (.txt)")) {
                            vm.exportDeleteScriptTXT()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .help(vm.t("「削除」を付けた項目を一括削除用スクリプト(.txt)として書き出し", "Export items marked Delete as a Trash-move script (.txt)"))
                    }

                    Button(vm.t("全選択(削除)", "Select All (Del)")) {
                        vm.bulkSetDecision("OK", for: paths)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(vm.t("現在表示中の項目をまとめて「削除」に設定（「残す」の項目は保護）", "Mark all visible items as Delete (preserves Keep items)"))

                    Button(vm.t("全解除", "Clear All")) {
                        vm.bulkSetDecision("", for: paths)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!hasAnyDecision)
                    .help(vm.t("現在表示中の項目の仕分け（削除/残す）をすべて解除", "Clear Delete/Keep decisions for all visible items"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(0.06))

            Divider()

            if vm.isScanning && vm.allItems.isEmpty {
                VStack(spacing: 14) {
                    ProgressView()
                        .controlSize(.large)
                    Text(vm.t("Mac 内のレガシーソフトを調査しています...", "Inspecting legacy software on this Mac..."))
                        .font(.headline)
                    Text(vm.progressMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.filteredItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 36))
                        .foregroundStyle(.secondary)
                    Text(vm.t("該当する項目はありません", "No matching items"))
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let items = vm.filteredItems
                List(selection: $vm.selectedItemID) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        ItemRowView(
                            vm: vm,
                            rowNumber: idx + 1,
                            item: item,
                            decision: vm.decisions[item.path]?.decision ?? "",
                            onToggleDecision: { vm.cycleDecision(for: item.path) }
                        )
                        .tag(item.id)
                        .padding(.vertical, 3)
                    }
                }
                .listStyle(.inset)
            }
        }
    }
}

struct ItemRowView: View {
    @ObservedObject var vm: InspectorViewModel
    let rowNumber: Int
    let item: LegacyItem
    let decision: String
    let onToggleDecision: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(rowNumber)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    BadgeView(text: vm.localizedRecommendation(item.recommendation), color: recommendationColor(item.recommendation))

                    Text(item.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 8)

                    Text(item.formattedSize)
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Text(vm.localizedCategory(item.category))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    Text(vm.localizedArch(item.arch))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    Text(vm.localizedAge(item.age_days))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                if let st = item.status, st != "停止" {
                    Text("• \(vm.localizedStatus(st))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(st == "稼働中" ? .blue : .orange)
                }

                Spacer()

                RowDecisionToggleButton(decision: decision, language: vm.language, action: onToggleDecision)
                }
            }
        }
    }
}

// MARK: - Detail Inspector View

struct DetailInspectorView: View {
    @ObservedObject var vm: InspectorViewModel
    let item: LegacyItem
    @State private var copiedPath = false
    @State private var copiedAI = false

    private var currentDecision: String {
        vm.decisions[item.path]?.decision ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // ヘッダー
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        BadgeView(text: vm.localizedRecommendation(item.recommendation), color: recommendationColor(item.recommendation))
                        BadgeView(text: vm.localizedArch(item.arch), color: .secondary)
                        if let status = item.status, !status.isEmpty {
                            BadgeView(text: vm.localizedStatus(status), color: status == "稼働中" ? .blue : .secondary)
                        }
                    }

                    Text(item.name)
                        .font(.title2.weight(.bold))
                        .textSelection(.enabled)

                    Text(vm.localizedCategory(item.category))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // 仕分け操作カード
                VStack(alignment: .leading, spacing: 10) {
                    Text(vm.t("仕分け（削除承認）", "Triage"))
                        .font(.headline)

                    HStack(spacing: 8) {
                        Button {
                            vm.setDecision("OK", for: item.path)
                        } label: {
                            Label(vm.t("削除", "Delete"), systemImage: currentDecision == "OK" ? "trash.circle.fill" : "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(currentDecision == "OK" ? .red : Color(nsColor: .controlColor))
                        .foregroundColor(currentDecision == "OK" ? .white : .primary)

                        Button {
                            vm.setDecision("NG", for: item.path)
                        } label: {
                            Label(vm.t("残す", "Keep"), systemImage: currentDecision == "NG" ? "hand.raised.fill" : "hand.raised")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(currentDecision == "NG" ? .green : Color(nsColor: .controlColor))
                        .foregroundColor(currentDecision == "NG" ? .white : .primary)
                    }

                    TextField(
                        vm.t("確認メモ（例: 使っていないので隔離対象）", "Notes (e.g., unused legacy tool)"),
                        text: Binding(
                            get: { vm.decisions[item.path]?.memo ?? "" },
                            set: { vm.setMemo($0, for: item.path) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.07))
                .cornerRadius(10)

                // 判定根拠
                if let reason = item.reason, !reason.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(vm.t("判定根拠", "Assessment Reason"), systemImage: "info.circle.fill")
                            .font(.headline)
                            .foregroundStyle(recommendationColor(item.recommendation))
                        Text(vm.localizedReason(reason))
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(recommendationColor(item.recommendation).opacity(0.08))
                    .cornerRadius(10)
                }

                // クイックアクション（色バランス統一＆自動折り返し）
                FlowLayout(spacing: 8) {
                    if FileManager.default.fileExists(atPath: item.path) {
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
                        } label: {
                            Label(vm.t("Finderで表示", "Reveal in Finder"), systemImage: "folder")
                        }
                        .buttonStyle(.bordered)
                    }

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(item.path, forType: .string)
                        copiedPath = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedPath = false
                        }
                    } label: {
                        Label(
                            copiedPath ? vm.t("コピー済", "Copied") : vm.t("パスをコピー", "Copy Path"),
                            systemImage: copiedPath ? "checkmark" : "doc.on.doc"
                        )
                    }
                    .buttonStyle(.bordered)

                    Button {
                        let prompt = buildAIPrompt(
                            language: vm.language,
                            name: item.name,
                            path: item.path,
                            category: vm.localizedCategory(item.category),
                            arch: vm.localizedArch(item.arch),
                            modified: "\(item.modified ?? vm.t("不明", "Unknown")) (\(vm.localizedAge(item.age_days)))",
                            size: item.formattedSize,
                            status: vm.localizedStatus(item.status ?? ""),
                            vendor: item.vendor ?? "",
                            pkg: item.package ?? "",
                            reason: vm.localizedReason(item.reason ?? "")
                        )
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(prompt, forType: .string)
                        copiedAI = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            copiedAI = false
                        }
                    } label: {
                        Label(
                            copiedAI ? vm.t("相談文をコピー済", "Prompt Copied") : vm.t("AIに相談コピー", "Copy AI Prompt"),
                            systemImage: copiedAI ? "checkmark" : "sparkles"
                        )
                    }
                    .buttonStyle(.bordered)
                }

                Divider()

                // 詳細プロパティ
                VStack(alignment: .leading, spacing: 12) {
                    Text(vm.t("詳細情報", "Details"))
                        .font(.headline)

                    DetailField(label: vm.t("フルパス", "Full Path"), value: item.path, isMonospace: true)
                    DetailField(label: vm.t("容量", "Size"), value: "\(item.formattedSize) (\(item.size_bytes) bytes)")
                    DetailField(
                        label: vm.t("最終更新日時", "Last Modified"),
                        value: "\(item.modified ?? vm.t("不明", "Unknown")) (\(vm.localizedAge(item.age_days)))"
                    )
                    if let created = item.created, !created.isEmpty {
                        DetailField(label: vm.t("作成日時", "Created"), value: created)
                    }
                    if let vendor = item.vendor, !vendor.isEmpty {
                        DetailField(label: vm.t("開発元", "Vendor"), value: vendor)
                    }
                    if let sig = item.signature, !sig.isEmpty, sig != item.vendor {
                        DetailField(label: "コード署名", value: sig, isMonospace: true)
                    }
                    if let pkg = item.package, !pkg.isEmpty {
                        DetailField(label: "インストール元パッケージ", value: pkg, isMonospace: true)
                    }
                    if let deps = item.dependencies, !deps.isEmpty {
                        DetailField(label: "関連する常駐設定 (依存)", value: deps, isMonospace: true)
                    }
                }
            }
            .padding(20)
        }
    }
}

struct DetailField: View {
    let label: String
    let value: String
    var isMonospace: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(isMonospace ? .system(.callout, design: .monospaced) : .callout)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Package List View

struct PackageListView: View {
    @ObservedObject var vm: InspectorViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(vm.t("パッケージID・インストール先で検索...", "Search by package ID or location..."), text: $vm.searchText)
                    .textFieldStyle(.plain)
            }
            .padding(10)
            .background(.bar)

            Divider()

            let pkgs = vm.filteredPackages
            List {
                ForEach(Array(pkgs.enumerated()), id: \.element.id) { idx, pkg in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(idx + 1)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(pkg.pkg_id)
                                    .font(.body.weight(.semibold))
                                    .textSelection(.enabled)
                                Spacer()
                                Text(pkg.version)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            HStack {
                                Text(vm.t("インストール日: \(pkg.install_date) (\(pkg.age_days)日前)", "Installed: \(pkg.install_date) (\(pkg.age_days)d ago)"))
                                Spacer()
                                Text(vm.t("場所: \(pkg.location)", "Location: \(pkg.location)"))
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
            .listStyle(.inset)
        }
    }
}

// MARK: - Comparison Views (MLI vs System Profiler)

// 自動折り返しレイアウト（タブ用）
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct FilterPillButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12))
                .foregroundColor(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct ComparisonListView: View {
    @ObservedObject var vm: InspectorViewModel

    private var displayedCount: Int {
        vm.sidebarSelection == .unifiedAll ? vm.filteredUnifiedRows.count : vm.filteredComparisonEntries.count
    }

    var body: some View {
        VStack(spacing: 0) {
            if let cmp = vm.comparison, cmp.available {
                // 検索 & ソートバー
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField(vm.t("名前・パス・根拠で検索...", "Search by name, path, reason..."), text: $vm.searchText)
                            .textFieldStyle(.plain)
                        if !vm.searchText.isEmpty {
                            Button { vm.searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .cornerRadius(7)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

                    if vm.sidebarSelection == .unifiedAll {
                        Picker(vm.t("並び順", "Sort"), selection: $vm.sortOrder) {
                            ForEach(SortOrder.allCases) { order in
                                Text(order.label(vm.language)).tag(order)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 135)
                    }
                }
                .padding(10)
                .background(.bar)

                // サマリー行 + 一括選択/解除（ItemListView と完全統一）
                HStack(spacing: 8) {
                    Text(vm.t("表示: \(displayedCount) 件", "Showing: \(displayedCount)"))
                        .font(.caption.weight(.medium))
                    if vm.sidebarSelection == .unifiedAll {
                        Text(vm.t("・MLI合計 \(vm.filteredTotalSize)", "• MLI Total \(vm.filteredTotalSize)"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    let paths: [String] = {
                        if vm.sidebarSelection == .unifiedAll {
                            return vm.filteredUnifiedRows.map {
                                switch $0 {
                                case .mli(let item): return item.path
                                case .sysprofOnly(let entry): return entry.path
                                }
                            }
                        } else {
                            return vm.filteredComparisonEntries.map { $0.path }
                        }
                    }()
                    if !paths.isEmpty {
                        let hasAnyDecision = paths.contains { !(vm.decisions[$0]?.decision ?? "").isEmpty }
                        Button(vm.t("全選択(削除)", "Select All (Del)")) {
                            vm.bulkSetDecision("OK", for: paths)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(vm.t("現在表示中の項目をまとめて「削除」に設定（「残す」の項目は保護）", "Mark all visible items as Delete (preserves Keep items)"))

                        Button(vm.t("全解除", "Clear All")) {
                            vm.bulkSetDecision("", for: paths)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!hasAnyDecision)
                        .help(vm.t("現在表示中の項目の仕分け（削除/残す）をすべて解除", "Clear Delete/Keep decisions for all visible items"))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.06))

                Divider()

                if vm.sidebarSelection == .unifiedAll {
                    let rows = vm.filteredUnifiedRows
                    if rows.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.seal")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text(vm.t("該当する項目はありません", "No matching items"))
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List(selection: $vm.selectedUnifiedRowID) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                                switch row {
                                case .mli(let item):
                                    ItemRowView(
                                        vm: vm,
                                        rowNumber: idx + 1,
                                        item: item,
                                        decision: vm.decisions[item.path]?.decision ?? "",
                                        onToggleDecision: { vm.cycleDecision(for: item.path) }
                                    )
                                    .tag(row.id)
                                    .padding(.vertical, 3)
                                case .sysprofOnly(let entry):
                                    ComparisonRowView(
                                        vm: vm,
                                        rowNumber: idx + 1,
                                        entry: entry,
                                        decision: vm.decisions[entry.path]?.decision ?? "",
                                        onToggleDecision: { vm.cycleDecision(for: entry.path) }
                                    )
                                    .tag(row.id)
                                    .padding(.vertical, 3)
                                }
                            }
                        }
                        .listStyle(.inset)
                    }
                } else {
                    let entries = vm.filteredComparisonEntries
                    if entries.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.seal")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text(vm.t("該当する項目はありません", "No matching items"))
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List(selection: $vm.selectedComparisonID) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                                ComparisonRowView(
                                    vm: vm,
                                    rowNumber: idx + 1,
                                    entry: entry,
                                    decision: vm.decisions[entry.path]?.decision ?? "",
                                    onToggleDecision: { vm.cycleDecision(for: entry.path) }
                                )
                                .tag(entry.id)
                                .padding(.vertical, 3)
                            }
                        }
                        .listStyle(.inset)
                    }
                }
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "arrow.left.arrow.right.square")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text(vm.t("比較データがまだありません", "No comparison data yet"))
                        .font(.headline)
                    Text(vm.t(
                        "右上の「再スキャン」を押すと、macOS システムレポートとの比較結果を生成します。",
                        "Click \"Rescan\" to compare MLI results with macOS System Report."
                    ))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button(vm.t("今すぐスキャン", "Scan Now")) {
                        vm.startScan()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isScanning)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct SummaryStatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    var isSelected: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            Text("\(value) 件")
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? color.opacity(0.09) : Color(nsColor: .controlBackgroundColor))
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(isSelected ? color : Color.secondary.opacity(0.18), lineWidth: isSelected ? 1.5 : 1)
        )
        .help(subtitle)
    }
}

struct ComparisonRowView: View {
    @ObservedObject var vm: InspectorViewModel
    let rowNumber: Int
    let entry: ComparisonEntry
    let decision: String
    let onToggleDecision: () -> Void

    private var parentFolder: String {
        let dir = URL(fileURLWithPath: entry.path).deletingLastPathComponent().path
        return dir.isEmpty ? vm.t("アプリ", "Applications") : dir
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(rowNumber)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    BadgeView(text: vm.localizedSourceLabel(entry.source), color: entry.sourceColor)

                    Text(entry.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 8)

                    if !entry.version.isEmpty {
                        Text(entry.version)
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 8) {
                    Text(parentFolder)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    Text(vm.localizedArch(entry.arch))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    RowDecisionToggleButton(decision: decision, language: vm.language, action: onToggleDecision)
                }
            }
        }
    }
}

struct ComparisonDetailView: View {
    @ObservedObject var vm: InspectorViewModel
    let entry: ComparisonEntry
    @State private var copiedPath = false
    @State private var copiedAI = false
    @State private var showObtainedHelp = false

    private var currentDecision: String {
        vm.decisions[entry.path]?.decision ?? ""
    }

    private func localizedObtainedFrom(_ raw: String) -> String {
        if vm.language == .en {
            switch raw {
            case "apple": return "Apple (apple)"
            case "mac_app_store": return "Mac App Store (mac_app_store)"
            case "identified_developer": return "Identified Developer (identified_developer)"
            case "unknown": return "Unknown (unknown)"
            default: return raw
            }
        }
        switch raw {
        case "apple": return "Apple (apple)"
        case "mac_app_store": return "App Store (mac_app_store)"
        case "identified_developer": return "確認済みの開発元 (identified_developer)"
        case "unknown": return "不明 (unknown)"
        default: return raw
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // ヘッダー（DetailInspectorView と統一）
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        BadgeView(text: vm.localizedSourceLabel(entry.source), color: entry.sourceColor)
                        BadgeView(text: vm.localizedArch(entry.arch), color: .secondary)
                    }
                    Text(entry.name)
                        .font(.title2.weight(.bold))
                        .textSelection(.enabled)
                    Text(URL(fileURLWithPath: entry.path).deletingLastPathComponent().path)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // 仕分け操作（DetailInspectorView と同じ位置・見た目）
                VStack(alignment: .leading, spacing: 10) {
                    Text(vm.t("仕分け（削除承認）", "Triage"))
                        .font(.headline)
                    HStack(spacing: 8) {
                        Button {
                            vm.setDecision("OK", for: entry.path)
                        } label: {
                            Label(vm.t("削除", "Delete"), systemImage: currentDecision == "OK" ? "trash.circle.fill" : "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(currentDecision == "OK" ? .red : Color(nsColor: .controlColor))
                        .foregroundColor(currentDecision == "OK" ? .white : .primary)

                        Button {
                            vm.setDecision("NG", for: entry.path)
                        } label: {
                            Label(vm.t("残す", "Keep"), systemImage: currentDecision == "NG" ? "hand.raised.fill" : "hand.raised")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(currentDecision == "NG" ? .green : Color(nsColor: .controlColor))
                        .foregroundColor(currentDecision == "NG" ? .white : .primary)
                    }
                    TextField(
                        vm.t("確認メモ (例: 使っていないので隔離対象)", "Notes (e.g., unused legacy app)"),
                        text: Binding(
                            get: { vm.decisions[entry.path]?.memo ?? "" },
                            set: { vm.setMemo($0, for: entry.path) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                }
                .padding(14)
                .background(Color.secondary.opacity(0.07))
                .cornerRadius(10)

                // 比較・差分の理由ハイライト（DetailInspectorView の判定根拠と同じ位置・見た目）
                VStack(alignment: .leading, spacing: 6) {
                    Label(vm.t("比較・差分の理由", "Comparison Notes"), systemImage: "info.circle.fill")
                        .font(.headline)
                        .foregroundStyle(entry.sourceColor)
                    Text(vm.localizedReason(entry.diff_reason))
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if !entry.mli_covered_by.isEmpty {
                        Text(vm.t("MLI での集約対象: \(entry.mli_covered_by)", "Covered by MLI item: \(entry.mli_covered_by)"))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(entry.sourceColor.opacity(0.08))
                .cornerRadius(10)

                // クイックアクション（色バランス統一＆自動折り返し）
                FlowLayout(spacing: 8) {
                    if FileManager.default.fileExists(atPath: entry.path) {
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
                        } label: {
                            Label(vm.t("Finderで表示", "Reveal in Finder"), systemImage: "folder")
                        }
                        .buttonStyle(.bordered)
                    }
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(entry.path, forType: .string)
                        copiedPath = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedPath = false }
                    } label: {
                        Label(
                            copiedPath ? vm.t("コピー済", "Copied") : vm.t("パスをコピー", "Copy Path"),
                            systemImage: copiedPath ? "checkmark" : "doc.on.doc"
                        )
                    }
                    .buttonStyle(.bordered)

                    Button {
                        let prompt = buildAIPrompt(
                            language: vm.language,
                            name: entry.name,
                            path: entry.path,
                            category: entry.mli_category.isEmpty ? vm.t("アプリケーション (システムレポート検出)", "Application (System Report)") : vm.localizedCategory(entry.mli_category),
                            arch: vm.localizedArch(entry.arch),
                            modified: entry.modified,
                            size: "",
                            status: "",
                            vendor: localizedObtainedFrom(entry.obtained_from),
                            pkg: "",
                            reason: vm.localizedReason(entry.diff_reason)
                        )
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(prompt, forType: .string)
                        copiedAI = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { copiedAI = false }
                    } label: {
                        Label(
                            copiedAI ? vm.t("相談文をコピー済", "Prompt Copied") : vm.t("AIに相談コピー", "Copy AI Prompt"),
                            systemImage: copiedAI ? "checkmark" : "sparkles"
                        )
                    }
                    .buttonStyle(.bordered)
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text(vm.t("詳細情報", "Details")).font(.headline)
                    DetailField(label: vm.t("フルパス", "Full Path"), value: entry.path, isMonospace: true)
                    if !entry.version.isEmpty {
                        DetailField(label: vm.t("バージョン", "Version"), value: entry.version)
                    }
                    if !entry.modified.isEmpty {
                        DetailField(label: vm.t("最終更新日時", "Last Modified"), value: entry.modified)
                    }
                    if !entry.obtained_from.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Text(vm.t("取得元 (システムレポート)", "Obtained From (System Report)"))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Button {
                                    showObtainedHelp.toggle()
                                } label: {
                                    Image(systemName: "questionmark.circle")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(vm.t("取得元の意味を表示", "Explain Obtained From"))
                                .popover(isPresented: $showObtainedHelp, arrowEdge: .trailing) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(vm.t("取得元（システムレポート）とは", "About \"Obtained From\""))
                                            .font(.headline)
                                        Text(vm.t(
                                            "macOS のシステムレポートが判定するアプリの入手元・署名状態です。",
                                            "App origin and code-signing status reported by macOS System Report."
                                        ))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Divider()
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(vm.t("• Apple: Apple 純正アプリ", "• Apple: Built-in Apple software"))
                                            Text(vm.t("• App Store: Mac App Store から入手", "• Mac App Store: Installed via Mac App Store"))
                                            Text(vm.t("• 確認済みの開発元: Apple 登録済みの開発者による署名あり", "• Identified Developer: Signed by an Apple-registered developer"))
                                            Text(vm.t("• 不明 (unknown): 開発者署名がない、または古い署名で検証できない状態（古いソフトやオープンソース・Homebrew 由来でよく出ます。必ずしも危険という意味ではありません）", "• Unknown: Unsigned or older signature (common for older/open-source/Homebrew apps; not necessarily unsafe)"))
                                        }
                                        .font(.caption)
                                        .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(14)
                                    .frame(width: 320)
                                }
                            }
                            Text(localizedObtainedFrom(entry.obtained_from))
                                .font(.callout)
                                .textSelection(.enabled)
                        }
                    }
                    if !entry.mli_category.isEmpty {
                        DetailField(label: vm.t("MLI 分類", "MLI Category"), value: vm.localizedCategory(entry.mli_category))
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - Window Close Interceptor (終了確認＆未書き出しガード)

struct WindowCloseInterceptor: NSViewRepresentable {
    let vm: InspectorViewModel

    func makeCoordinator() -> Coordinator {
        Coordinator(vm: vm)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.delegate = context.coordinator
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.vm = vm
        DispatchQueue.main.async {
            if let window = nsView.window, window.delegate !== context.coordinator {
                window.delegate = context.coordinator
            }
        }
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        var vm: InspectorViewModel

        init(vm: InspectorViewModel) {
            self.vm = vm
        }

        @MainActor
        func windowShouldClose(_ sender: NSWindow) -> Bool {
            let alert = NSAlert()
            alert.alertStyle = .informational

            if vm.hasUnexportedDeletes && vm.okCount > 0 {
                alert.messageText = vm.t(
                    "削除スクリプトを書き出して終了しますか？",
                    "Export Trash Script Before Quitting?"
                )
                var info = vm.t(
                    "「削除」に仕分けした \(vm.okCount) 件がまだファイルに書き出されていません。\n（仕分け内容自体は Application Support に自動保存されています）",
                    "\(vm.okCount) item(s) marked for deletion have not been exported yet.\n(Your decisions are auto-saved in Application Support.)"
                )
                if vm.isScanning {
                    info += vm.t(
                        "\n\n※現在スキャン実行中です。終了するとスキャンは中止されます。",
                        "\n\nNote: A scan is currently running and will be stopped."
                    )
                }
                alert.informativeText = info
                alert.addButton(withTitle: vm.t("スクリプト(.txt)を書き出して終了", "Export Script (.txt) & Quit"))
                alert.addButton(withTitle: vm.t("書き出さずに終了", "Quit Without Exporting"))
                alert.addButton(withTitle: vm.t("キャンセル", "Cancel"))

                let res = alert.runModal()
                switch res {
                case .alertFirstButtonReturn:
                    if vm.exportDeleteScriptTXT() {
                        if vm.isScanning { vm.cancelScan() }
                        NSApp.terminate(nil)
                    }
                    return false
                case .alertSecondButtonReturn:
                    if vm.isScanning { vm.cancelScan() }
                    NSApp.terminate(nil)
                    return false
                default:
                    return false
                }
            } else {
                alert.messageText = vm.t(
                    "Mac Legacy Inspector (MLI) を終了しますか？",
                    "Quit Mac Legacy Inspector (MLI)?"
                )
                alert.informativeText = vm.isScanning
                    ? vm.t("現在スキャンを実行中です。中止して終了しますか？", "A scan is currently running. Stop it and quit?")
                    : vm.t("アプリを終了します。", "Are you sure you want to quit?")
                alert.addButton(withTitle: vm.t("終了", "Quit"))
                alert.addButton(withTitle: vm.t("キャンセル", "Cancel"))

                if alert.runModal() == .alertFirstButtonReturn {
                    if vm.isScanning { vm.cancelScan() }
                    NSApp.terminate(nil)
                }
                return false
            }
        }
    }
}

// MARK: - App Entry Point

extension Notification.Name {
    static let openMLIHelp = Notification.Name("local.tools.mac-legacy-inspector.openHelp")
    static let setMLILanguage = Notification.Name("local.tools.mac-legacy-inspector.setLanguage")
}

@main
struct MacLegacyInspectorApp: App {
    @AppStorage("MLI.AppLanguage") private var appLanguageRaw: String = AppLanguage.systemDefault.rawValue

    var body: some Scene {
        WindowGroup("") {
            ContentView()
                .frame(minWidth: 980, minHeight: 620)
        }
        .defaultSize(width: 1280, height: 780)
        .commands {
            CommandMenu("Language") {
                Button("日本語 (Japanese)") {
                    NotificationCenter.default.post(name: .setMLILanguage, object: AppLanguage.ja)
                }
                Button("English") {
                    NotificationCenter.default.post(name: .setMLILanguage, object: AppLanguage.en)
                }
            }
            CommandGroup(replacing: .help) {
                Button(appLanguageRaw == AppLanguage.ja.rawValue ? "Mac Legacy Inspector (MLI) ヘルプ" : "Mac Legacy Inspector (MLI) Help") {
                    NotificationCenter.default.post(name: .openMLIHelp, object: nil)
                }
                .keyboardShortcut("?", modifiers: .command)
            }
        }
    }
}
