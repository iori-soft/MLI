import Foundation

final class ScanCancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var _cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _cancelled
    }

    func cancel() {
        lock.lock()
        _cancelled = true
        lock.unlock()
    }

    func reset() {
        lock.lock()
        _cancelled = false
        lock.unlock()
    }
}

// MARK: - Native Swift Legacy Scanner Engine (Zero Python / Zero Xcode CLT Dependency)

final class NativeLegacyScanner: @unchecked Sendable {
    private let oldDays: Int
    private let version: String
    private let isEnglish: Bool
    private let isCancelled: () -> Bool
    private let onProgress: (String) -> Void

    private var itemCounter: Int = 0
    private var items: [LegacyItem] = []
    private var inspectTargets: [String: String] = [:] // item.id -> binary path for codesign/pkgutil
    private var errors: [String] = []

    // System context
    private let nowTs: TimeInterval = Date().timeIntervalSince1970
    private var runningCommands: [String] = []
    private var runningPaths: Set<String> = []
    private var launchdLabels: [String: String] = [:]
    private var systemLaunchdLabels: Set<String> = []
    private var systemLaunchdChecked: Bool = false
    private var loadedKexts: Set<String> = []
    private var systemExtensions: [[String: String]] = []
    private var installedAppNames: Set<String> = []
    private var installedBundleIDs: Set<String> = []
    private var installedVendors: Set<String> = []
    private var launchdTargets: [String: [String]] = [:]
    private var thirdPartyPkgs: [InstalledPackage] = []

    init(
        oldYears: Int = 3,
        version: String = appVersionString,
        isEnglish: Bool = false,
        isCancelled: @escaping () -> Bool,
        onProgress: @escaping (String) -> Void
    ) {
        self.oldDays = oldYears * 365
        self.version = version
        self.isEnglish = isEnglish
        self.isCancelled = isCancelled
        self.onProgress = onProgress
    }

    private func msg(_ ja: String, _ en: String) -> String {
        isEnglish ? en : ja
    }

    // MARK: - Public Entry Point

    func runScan() -> ScanReport? {
        let startTime = Date()
        onProgress(msg("[1/5] システム稼働状態・常駐登録を収集中...", "[1/5] Collecting running processes and launchd services..."))
        collectSystemContext()
        if isCancelled() { return nil }

        onProgress(msg("[2/5] アプリ・Framework・/usr/local・常駐設定・拡張・残骸をスキャン中...", "[2/5] Scanning apps, frameworks, /usr/local, daemons, extensions, and leftovers..."))
        scanLaunchd()
        if isCancelled() { return nil }
        scanApplications()
        if isCancelled() { return nil }
        scanFrameworks()
        if isCancelled() { return nil }
        scanUsrLocal()
        if isCancelled() { return nil }
        scanKextsAndSysExt()
        if isCancelled() { return nil }
        scanPrivilegedHelpers()
        if isCancelled() { return nil }
        scanPluginsAndPrefPanes()
        if isCancelled() { return nil }
        scanApplicationSupport()
        if isCancelled() { return nil }

        // Cross-check launchd dependencies & enrich codesign/pkgutil in parallel
        applyLaunchdDependenciesAndEnrich()
        if isCancelled() { return nil }

        // Sort: 削除候補 -> 要確認 -> 削除注意 -> 対象外, oldest first, largest first
        let recOrder: [String: Int] = ["削除候補": 0, "要確認": 1, "削除注意": 2, "対象外": 3]
        items.sort { a, b in
            let r0 = recOrder[a.recommendation] ?? 9
            let r1 = recOrder[b.recommendation] ?? 9
            if r0 != r1 { return r0 < r1 }
            if a.age_days != b.age_days { return a.age_days > b.age_days }
            return a.size_bytes > b.size_bytes
        }

        onProgress(msg("[3/5] インストールパッケージ履歴 (pkgutil) を収集中...", "[3/5] Collecting installed package receipts (pkgutil)..."))
        collectPackages()
        if isCancelled() { return nil }

        onProgress(msg("[4/5] システムレポート (system_profiler) と比較中...", "[4/5] Comparing with System Report (system_profiler)..."))
        let comparison = collectSystemProfilerComparison(items: items)
        if isCancelled() { return nil }

        onProgress(msg("[5/5] 調査結果を保存中...", "[5/5] Saving scan results..."))
        let elapsed = Date().timeIntervalSince(startTime)
        let (_, swVer, _) = runCmd("/usr/bin/sw_vers", ["-productVersion"], timeout: 4)
        let macVer = swVer.trimmingCharacters(in: .whitespacesAndNewlines)

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"

        var sysinfo = utsname()
        uname(&sysinfo)
        let machine = withUnsafePointer(to: &sysinfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }

        let meta = ScanMeta(
            generated_at: fmt.string(from: Date()),
            arch: machine.isEmpty ? "arm64" : machine,
            macos_version: macVer.isEmpty ? "unknown" : macVer,
            elapsed_sec: elapsed,
            version: version
        )

        return ScanReport(
            meta: meta,
            items: items,
            packages: thirdPartyPkgs,
            system_profiler_comparison: comparison,
            errors: errors
        )
    }

    // MARK: - Subprocess Helper (Safe Timeout, No Deadlock)

    private func runCmd(_ path: String, _ args: [String], timeout: TimeInterval = 8) -> (Int32, String, String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        let outDataBox = DataBox()
        let errDataBox = DataBox()
        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            outDataBox.data = outPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            errDataBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        let doneSem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in doneSem.signal() }

        do {
            try proc.run()
        } catch {
            return (-1, "", error.localizedDescription)
        }

        if doneSem.wait(timeout: .now() + timeout) == .timedOut {
            if proc.isRunning { proc.terminate() }
            _ = doneSem.wait(timeout: .now() + 1)
            return (-2, "", "timeout")
        }

        _ = group.wait(timeout: .now() + 2)
        let outStr = String(data: outDataBox.data, encoding: .utf8) ?? ""
        let errStr = String(data: errDataBox.data, encoding: .utf8) ?? ""
        return (proc.terminationStatus, outStr, errStr)
    }

    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }

    // MARK: - Mach-O / FAT Binary Parser

    private func inspectMachO(at path: String) -> [String] {
        guard let fh = FileHandle(forReadingAtPath: path) else { return [] }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 4096), data.count >= 12 else { return [] }

        let magicBE = readUInt32BE(data, 0)
        let magicLE = readUInt32LE(data, 0)

        // Single-arch Mach-O
        if magicBE == 0xFEEDFACE || magicBE == 0xFEEDFACF {
            let cpu = readUInt32BE(data, 4)
            return [cpuTypeName(cpu)]
        }
        if magicLE == 0xFEEDFACE || magicLE == 0xFEEDFACF {
            let cpu = readUInt32LE(data, 4)
            return [cpuTypeName(cpu)]
        }

        // FAT (Universal) Mach-O (32-bit or 64-bit)
        if magicBE == 0xCAFEBABE || magicBE == 0xCAFEBABF {
            let nfat = Int(readUInt32BE(data, 4))
            // Guard against Java .class files (0xCAFEBABE followed by minor/major version > 20)
            if nfat <= 0 || nfat > 20 { return [] }
            let is64 = (magicBE == 0xCAFEBABF)
            let stride = is64 ? 32 : 20
            var archs: [String] = []
            for i in 0..<nfat {
                let offset = 8 + i * stride
                guard offset + 4 <= data.count else { break }
                let cpu = readUInt32BE(data, offset)
                let name = cpuTypeName(cpu)
                if !archs.contains(name) { archs.append(name) }
            }
            return archs
        }

        return []
    }

    private func readUInt32BE(_ data: Data, _ offset: Int) -> UInt32 {
        data.withUnsafeBytes { ptr in
            var v: UInt32 = 0
            memcpy(&v, ptr.baseAddress!.advanced(by: offset), 4)
            return UInt32(bigEndian: v)
        }
    }

    private func readUInt32LE(_ data: Data, _ offset: Int) -> UInt32 {
        data.withUnsafeBytes { ptr in
            var v: UInt32 = 0
            memcpy(&v, ptr.baseAddress!.advanced(by: offset), 4)
            return UInt32(littleEndian: v)
        }
    }

    private func cpuTypeName(_ cpu: UInt32) -> String {
        switch cpu {
        case 0x0100000C: return "arm64"
        case 0x0200000C: return "arm64_32"
        case 0x01000007: return "x86_64"
        case 0x00000007: return "i386"
        case 0x00000012: return "ppc"
        case 0x01000012: return "ppc64"
        default: return String(format: "0x%x", cpu)
        }
    }

    private func classifyArch(_ archs: [String]) -> (label: String, raw: String) {
        if archs.isEmpty { return ("非バイナリ", "") }
        let raw = archs.joined(separator: ", ")
        let set = Set(archs)
        let hasArm = set.contains("arm64") || set.contains("arm64_32")
        let hasX64 = set.contains("x86_64")
        let hasI32 = set.contains("i386")
        let hasPPC = set.contains("ppc") || set.contains("ppc64")

        if hasArm && (hasX64 || hasI32) {
            return ("Universal (arm64 + x86_64)", raw)
        } else if hasArm {
            return ("Apple Silicon (arm64)", raw)
        } else if hasX64 && hasI32 {
            return ("Intel専用 (x86_64/i386)", raw)
        } else if hasX64 {
            return ("Intel専用 (x86_64)", raw)
        } else if hasI32 {
            return ("Intel 32bit (i386)", raw)
        } else if hasPPC {
            return ("旧世代 (PowerPC)", raw)
        }
        return ("不明 (\(raw))", raw)
    }

    private func isIntelOnlyLabel(_ label: String) -> Bool {
        label.hasPrefix("Intel専用") || label.hasPrefix("Intel 32bit") || label.hasPrefix("旧世代")
    }

    // MARK: - File Helpers

    private func nextID() -> String {
        itemCounter += 1
        return String(format: "item-%04d", itemCounter)
    }

    private func fileTimestamps(_ path: String) -> (created: String, modified: String, ageDays: Int) {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: path) else {
            return ("", "", 0)
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm"

        let mDate = (attrs[.modificationDate] as? Date) ?? Date()
        let cDate = (attrs[.creationDate] as? Date) ?? mDate
        let ageDays = max(0, Int((nowTs - mDate.timeIntervalSince1970) / 86400.0))
        return (fmt.string(from: cDate), fmt.string(from: mDate), ageDays)
    }

    private func computeSize(_ path: String, maxFiles: Int = 4000) -> (Int64, Bool) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else { return (0, false) }
        if !isDir.boolValue {
            let sz = (try? fm.attributesOfItem(atPath: path)[.size] as? NSNumber)?.int64Value ?? 0
            return (sz, false)
        }

        var total: Int64 = 0
        var count = 0
        var truncated = false
        let url = URL(fileURLWithPath: path)
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]
        if let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) {
            // For .app/.framework/.kext bundles, we DO want package contents
            _ = enumerator
        }
        if let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) {
            for case let fileURL as URL in enumerator {
                count += 1
                if count > maxFiles {
                    truncated = true
                    break
                }
                guard let vals = try? fileURL.resourceValues(forKeys: Set(keys)),
                      vals.isSymbolicLink != true,
                      vals.isRegularFile == true,
                      let sz = vals.fileSize else { continue }
                total += Int64(sz)
            }
        }
        return (total, truncated)
    }

    private func findBundleExecutable(bundlePath: String) -> String? {
        let fm = FileManager.default
        let infoPlist = (bundlePath as NSString).appendingPathComponent("Contents/Info.plist")
        let macOSDir = (bundlePath as NSString).appendingPathComponent("Contents/MacOS")
        if let data = fm.contents(atPath: infoPlist),
           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
           let execName = dict["CFBundleExecutable"] as? String, !execName.isEmpty {
            let candidate = (macOSDir as NSString).appendingPathComponent(execName)
            if fm.fileExists(atPath: candidate) { return candidate }
        }
        if let entries = try? fm.contentsOfDirectory(atPath: macOSDir) {
            for name in entries where !name.hasPrefix(".") {
                let p = (macOSDir as NSString).appendingPathComponent(name)
                if !inspectMachO(at: p).isEmpty { return p }
            }
        }
        return nil
    }

    private func findFrameworkExecutable(fwPath: String) -> String? {
        let fm = FileManager.default
        let baseName = ((fwPath as NSString).lastPathComponent as NSString).deletingPathExtension
        let direct = (fwPath as NSString).appendingPathComponent(baseName)
        if fm.fileExists(atPath: direct) {
            let resolved = (direct as NSString).resolvingSymlinksInPath
            if !inspectMachO(at: resolved).isEmpty { return resolved }
        }
        let versionsCurrent = (fwPath as NSString).appendingPathComponent("Versions/Current/\(baseName)")
        if fm.fileExists(atPath: versionsCurrent) {
            let resolved = (versionsCurrent as NSString).resolvingSymlinksInPath
            if !inspectMachO(at: resolved).isEmpty { return resolved }
        }
        return nil
    }

    private func isPathRunning(_ path: String) -> Bool {
        if runningPaths.contains(path) { return true }
        for cmd in runningCommands {
            if cmd.contains(path) { return true }
        }
        return false
    }

    // MARK: - 1. System Context Collection

    private func collectSystemContext() {
        // ps
        let (rc1, out1, _) = runCmd("/bin/ps", ["-axo", "pid=,comm=,args="], timeout: 6)
        if rc1 == 0 {
            for line in out1.split(separator: "\n") {
                let s = line.trimmingCharacters(in: .whitespaces)
                if s.isEmpty { continue }
                runningCommands.append(s)
                let parts = s.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
                if parts.count >= 2 {
                    runningPaths.insert(String(parts[1]))
                }
            }
        }

        // launchctl list (user domain)
        let (rc2, out2, _) = runCmd("/bin/launchctl", ["list"], timeout: 6)
        if rc2 == 0 {
            for line in out2.split(separator: "\n").dropFirst() {
                let parts = line.split(separator: "\t")
                if parts.count >= 3 {
                    launchdLabels[String(parts[2])] = String(parts[0])
                }
            }
        }

        // launchctl print system (system LaunchDaemons domain, non-root readable)
        let (rc2s, out2s, _) = runCmd("/bin/launchctl", ["print", "system"], timeout: 6)
        if rc2s == 0 && !out2s.isEmpty {
            var inServices = false
            for line in out2s.split(separator: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("services = {") {
                    inServices = true
                    systemLaunchdChecked = true
                    continue
                }
                if inServices {
                    if trimmed == "}" { break }
                    let cols = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" })
                    if let last = cols.last, last.contains(".") {
                        systemLaunchdLabels.insert(String(last))
                    }
                }
            }
        }

        // kextstat
        let (rc3, out3, _) = runCmd("/usr/sbin/kextstat", ["-l"], timeout: 6)
        if rc3 == 0 {
            for line in out3.split(separator: "\n") {
                if let range = line.range(of: #"[A-Za-z0-9_.-]+\.[A-Za-z0-9_.-]+"#, options: .regularExpression) {
                    let bid = String(line[range])
                    if !bid.hasPrefix("com.apple.") {
                        loadedKexts.insert(bid)
                    }
                }
            }
        }

        // systemextensionsctl list
        let (rc4, out4, _) = runCmd("/usr/bin/systemextensionsctl", ["list"], timeout: 6)
        if rc4 == 0 {
            for line in out4.split(separator: "\n") {
                let s = line.trimmingCharacters(in: .whitespaces)
                if s.contains("[") && s.contains("]") && !s.contains("com.apple.") {
                    let parts = s.split(whereSeparator: { $0 == "\t" || $0 == " " }).map(String.init)
                    if parts.count >= 4 {
                        let state = s.contains("activated enabled") ? "稼働中" : "停止"
                        systemExtensions.append([
                            "team": parts[1],
                            "bundle_id": parts[2],
                            "state": state,
                            "raw": s,
                        ])
                    }
                }
            }
        }

        // Installed apps index (for Application Support orphan detection)
        let fm = FileManager.default
        let appDirs = ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"]
        for dir in appDirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where name.hasSuffix(".app") {
                let full = (dir as NSString).appendingPathComponent(name)
                let clean = (name as NSString).deletingPathExtension.lowercased()
                installedAppNames.insert(clean)
                for token in clean.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) where token.count >= 3 {
                    installedVendors.insert(String(token))
                }
                let plistPath = (full as NSString).appendingPathComponent("Contents/Info.plist")
                if let data = fm.contents(atPath: plistPath),
                   let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                   let bid = dict["CFBundleIdentifier"] as? String {
                    installedBundleIDs.insert(bid.lowercased())
                    let bidParts = bid.lowercased().split(separator: ".")
                    if bidParts.count >= 2 { installedVendors.insert(String(bidParts[1])) }
                }
            }
        }
    }

    // MARK: - 2. Scan LaunchAgents / LaunchDaemons

    private func scanLaunchd() {
        let fm = FileManager.default
        let dirs: [(String, String)] = [
            ("/Library/LaunchDaemons", "LaunchDaemons (システム)"),
            ("/Library/LaunchAgents", "LaunchAgents (システム)"),
            (NSHomeDirectory() + "/Library/LaunchAgents", "LaunchAgents (ユーザー)"),
        ]

        for (dir, cat) in dirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where name.hasSuffix(".plist") {
                if name.hasPrefix("com.apple.") { continue }
                let full = (dir as NSString).appendingPathComponent(name)
                let (created, modified, age) = fileTimestamps(full)
                let (size, _) = computeSize(full, maxFiles: 10)

                var label = (name as NSString).deletingPathExtension
                var target = ""
                var disabled = false
                if let data = fm.contents(atPath: full),
                   let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                    if let l = dict["Label"] as? String, !l.isEmpty { label = l }
                    if let prog = dict["Program"] as? String {
                        target = prog
                    } else if let arr = dict["ProgramArguments"] as? [String], let first = arr.first {
                        target = first
                    }
                    if let d = dict["Disabled"] as? Bool { disabled = d }
                }

                if !target.isEmpty {
                    launchdTargets[target, default: []].append(full)
                }

                let targetExists = !target.isEmpty && fm.fileExists(atPath: target)
                let isSystemDaemon = (dir == "/Library/LaunchDaemons")
                let isRegistered: Bool = {
                    if launchdLabels[label] != nil { return true }
                    if isSystemDaemon && systemLaunchdLabels.contains(label) { return true }
                    return false
                }()
                let registrationUnverified = isSystemDaemon && !systemLaunchdChecked && !isRegistered
                let isRunning: Bool = {
                    if let pid = launchdLabels[label], pid != "-", Int(pid) != nil { return true }
                    if !target.isEmpty && isPathRunning(target) { return true }
                    return false
                }()

                var archLabel = "設定ファイル"
                var archRaw = ""
                var inspectTarget = ""
                if !target.isEmpty {
                    if targetExists {
                        let resolved = (target as NSString).resolvingSymlinksInPath
                        let archs = inspectMachO(at: resolved)
                        if !archs.isEmpty {
                            let c = classifyArch(archs)
                            archLabel = c.label
                            archRaw = c.raw
                            inspectTarget = resolved
                        }
                    } else {
                        archLabel = "起動先欠損"
                    }
                }

                var reasons: [String] = []
                if !target.isEmpty && !targetExists {
                    reasons.append("起動先ファイルが存在しません (\(target))。")
                }
                if isIntelOnlyLabel(archLabel) {
                    reasons.append("Intel 専用バイナリを起動。")
                }
                if age >= oldDays {
                    reasons.append("最終更新から \(age / 365) 年以上経過。")
                }
                if disabled {
                    reasons.append("plist 上で Disabled=true に設定。")
                }

                let rec: String
                if isRunning {
                    rec = "削除注意"
                    if isIntelOnlyLabel(archLabel) {
                        reasons.append("現在稼働中のため停止・確認が必要。")
                    }
                } else if !target.isEmpty && !targetExists {
                    if isRegistered {
                        rec = "削除注意"
                        reasons.append("launchctl に登録中のため、削除前に bootout が必要。")
                    } else if registrationUnverified {
                        rec = "要確認"
                        reasons.append("システム領域の登録状態が未確認のため要確認。")
                    } else {
                        rec = "削除候補"
                    }
                } else if isIntelOnlyLabel(archLabel) || age >= oldDays || disabled {
                    rec = isRegistered ? "削除注意" : "要確認"
                } else {
                    continue
                }

                let status: String
                if isRunning { status = "稼働中" }
                else if isRegistered && !target.isEmpty && !targetExists { status = "登録中" }
                else if !target.isEmpty && !targetExists { status = "起動先欠損" }
                else if isRegistered { status = "登録中" }
                else if registrationUnverified { status = "確認不能" }
                else { status = "停止" }

                let itemID = nextID()
                if !inspectTarget.isEmpty { inspectTargets[itemID] = inspectTarget }
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: cat,
                    name: label,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: false,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: status,
                    dependencies: target.isEmpty ? "" : "起動先: \(target)",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }
    }

    // MARK: - 3. Scan Applications

    private func scanApplications() {
        let fm = FileManager.default
        let roots: [(String, String)] = [
            ("/Applications", "アプリ"),
            (NSHomeDirectory() + "/Applications", "アプリ (ユーザー)"),
        ]

        var appPaths: [(String, String)] = []
        for (root, cat) in roots {
            guard let topEntries = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in topEntries where !name.hasPrefix(".") {
                let full = (root as NSString).appendingPathComponent(name)
                if name.hasSuffix(".app") {
                    appPaths.append((full, cat))
                } else {
                    var isDir: ObjCBool = false
                    if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue,
                       let subEntries = try? fm.contentsOfDirectory(atPath: full) {
                        for sub in subEntries where sub.hasSuffix(".app") {
                            appPaths.append(((full as NSString).appendingPathComponent(sub), cat))
                        }
                    }
                }
            }
        }

        for (appPath, cat) in appPaths {
            if isCancelled() { return }
            guard let execPath = findBundleExecutable(bundlePath: appPath) else { continue }
            let archs = inspectMachO(at: execPath)
            let (archLabel, archRaw) = classifyArch(archs)
            let (created, modified, age) = fileTimestamps(appPath)

            let intel = isIntelOnlyLabel(archLabel)
            if !intel && age < oldDays { continue }

            // Skip Apple built-in apps if non-Intel
            let infoPlist = (appPath as NSString).appendingPathComponent("Contents/Info.plist")
            if let data = fm.contents(atPath: infoPlist),
               let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let bid = dict["CFBundleIdentifier"] as? String,
               bid.hasPrefix("com.apple.") && !intel {
                continue
            }

            let running = isPathRunning(appPath) || isPathRunning(execPath)
            var reasons: [String] = []
            if intel { reasons.append("Intel 専用 (x86_64) アプリ。") }
            if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }

            let rec: String
            if running {
                rec = "削除注意"
                reasons.append("現在稼働中。")
            } else if intel && age >= oldDays {
                rec = "削除候補"
            } else {
                rec = "要確認"
            }

            let (size, truncated) = computeSize(appPath)
            let itemID = nextID()
            inspectTargets[itemID] = appPath
            items.append(LegacyItem(
                id: itemID,
                recommendation: rec,
                category: cat,
                name: (appPath as NSString).lastPathComponent,
                path: appPath,
                arch: archLabel,
                arch_raw: archRaw,
                created: created,
                modified: modified,
                age_days: age,
                size_bytes: size,
                size_truncated: truncated,
                vendor: "未確認",
                signature: "未確認",
                package: "",
                status: running ? "稼働中" : "停止",
                dependencies: "",
                reason: reasons.joined(separator: " ")
            ))
        }
    }

    // MARK: - 4. Scan Frameworks

    private func scanFrameworks() {
        let fm = FileManager.default
        let dirs = ["/Library/Frameworks", NSHomeDirectory() + "/Library/Frameworks"]
        for dir in dirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where name.hasSuffix(".framework") {
                let full = (dir as NSString).appendingPathComponent(name)
                let exec = findFrameworkExecutable(fwPath: full)
                let archs = exec.map { inspectMachO(at: $0) } ?? []
                let (archLabel, archRaw) = classifyArch(archs)
                let (created, modified, age) = fileTimestamps(full)
                let intel = isIntelOnlyLabel(archLabel)
                if !intel && age < oldDays { continue }

                let running = isPathRunning(full)
                var reasons: [String] = []
                if intel { reasons.append("Intel 専用バイナリ。") }
                if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }

                let rec = running ? "削除注意" : ((intel && age >= oldDays) ? "削除候補" : "要確認")
                let (size, truncated) = computeSize(full)
                let itemID = nextID()
                inspectTargets[itemID] = exec ?? full
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: "Frameworks",
                    name: name,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: running ? "稼働中" : "停止",
                    dependencies: "",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }
    }

    // MARK: - 5. Scan /usr/local

    private func scanUsrLocal() {
        let fm = FileManager.default
        let binDirs: [(String, String)] = [
            ("/usr/local/bin", "/usr/local/bin"),
            ("/usr/local/sbin", "/usr/local/sbin"),
        ]

        for (dir, cat) in binDirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where !name.hasPrefix(".") {
                let full = (dir as NSString).appendingPathComponent(name)
                let real = (full as NSString).resolvingSymlinksInPath
                guard fm.fileExists(atPath: real) else { continue }
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: real, isDirectory: &isDir), isDir.boolValue { continue }

                let archs = inspectMachO(at: real)
                let (archLabel, archRaw) = classifyArch(archs)
                let (created, modified, age) = fileTimestamps(real)
                let intel = isIntelOnlyLabel(archLabel)
                if !intel && age < oldDays { continue }

                var reasons: [String] = []
                if intel { reasons.append("Intel 専用 (x86_64) コマンド。") }
                if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }
                if real != full {
                    if real.hasPrefix("/usr/local/Cellar/") {
                        let parts = real.split(separator: "/")
                        let formula = parts.count >= 4 ? String(parts[3]) : ""
                        reasons.append("Intel Homebrew Formula (\(formula)) へのリンク。")
                    } else {
                        reasons.append("実体: \(real)。")
                    }
                }

                let running = isPathRunning(full) || isPathRunning(real)
                let rec: String
                if running {
                    rec = "削除注意"
                    reasons.append("現在稼働中。")
                } else if intel && age >= oldDays {
                    rec = "削除候補"
                } else {
                    rec = "要確認"
                }

                let (size, _) = computeSize(real, maxFiles: 10)
                let itemID = nextID()
                inspectTargets[itemID] = real
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: cat,
                    name: name,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: false,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: running ? "稼働中" : "停止",
                    dependencies: real != full ? "実体: \(real)" : "",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }

        // /usr/local/Frameworks
        let fwDir = "/usr/local/Frameworks"
        if let entries = try? fm.contentsOfDirectory(atPath: fwDir) {
            for name in entries where name.hasSuffix(".framework") {
                let full = (fwDir as NSString).appendingPathComponent(name)
                let exec = findFrameworkExecutable(fwPath: full)
                let archs = exec.map { inspectMachO(at: $0) } ?? []
                let (archLabel, archRaw) = classifyArch(archs)
                let (created, modified, age) = fileTimestamps(full)
                let intel = isIntelOnlyLabel(archLabel)
                if !intel && age < oldDays { continue }

                let (size, truncated) = computeSize(full)
                var reasons: [String] = []
                if intel { reasons.append("Intel 専用バイナリ。") }
                if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }
                let rec = (intel && age >= oldDays) ? "削除候補" : "要確認"
                let itemID = nextID()
                inspectTargets[itemID] = exec ?? full
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: "/usr/local/Frameworks",
                    name: name,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: "停止",
                    dependencies: "",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }

        // /usr/local/<other subdirs> (e.g., munki, mysql, etc.)
        let standardUsrLocal: Set<String> = [
            "bin", "sbin", "lib", "include", "share", "etc", "var", "opt", "Cellar",
            "Caskroom", "Frameworks", "Homebrew", "man", "libexec",
        ]
        if let entries = try? fm.contentsOfDirectory(atPath: "/usr/local") {
            for name in entries where !name.hasPrefix(".") && !standardUsrLocal.contains(name) {
                let full = "/usr/local/\(name)"
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue else { continue }
                let (created, modified, age) = fileTimestamps(full)
                if age < oldDays { continue }
                let (size, truncated) = computeSize(full)
                let running = isPathRunning(full)
                let rec = running ? "削除注意" : "要確認"
                let itemID = nextID()
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: "/usr/local",
                    name: name,
                    path: full,
                    arch: "非バイナリ",
                    arch_raw: "",
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: running ? "稼働中" : "停止",
                    dependencies: "",
                    reason: "最終更新から \(age / 365) 年以上経過。"
                ))
            }
        }
    }

    // MARK: - 6. KEXTs & SystemExtensions

    private func scanKextsAndSysExt() {
        let fm = FileManager.default
        let kextDir = "/Library/Extensions"
        if let entries = try? fm.contentsOfDirectory(atPath: kextDir) {
            for name in entries where name.hasSuffix(".kext") {
                let full = (kextDir as NSString).appendingPathComponent(name)
                let exec = findBundleExecutable(bundlePath: full)
                let archs = exec.map { inspectMachO(at: $0) } ?? []
                let (archLabel, archRaw) = classifyArch(archs)
                let (created, modified, age) = fileTimestamps(full)

                var bid = ""
                let plistPath = (full as NSString).appendingPathComponent("Contents/Info.plist")
                if let data = fm.contents(atPath: plistPath),
                   let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                   let idStr = dict["CFBundleIdentifier"] as? String {
                    bid = idStr
                }
                let loaded = !bid.isEmpty && loadedKexts.contains(bid)
                let intel = isIntelOnlyLabel(archLabel)
                var reasons: [String] = []
                if loaded {
                    reasons.append("ロード中のカーネル拡張 (KEXT)。")
                } else {
                    reasons.append("未ロードのカーネル拡張 (KEXT)。")
                }
                if intel { reasons.append("Intel 専用バイナリ。") }
                if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }

                let rec = loaded ? "削除注意" : ((intel || age >= oldDays) ? "削除候補" : "要確認")
                let (size, truncated) = computeSize(full)
                let itemID = nextID()
                inspectTargets[itemID] = full
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: "カーネル拡張 (KEXT)",
                    name: name,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: loaded ? "ロード中" : "未ロード",
                    dependencies: bid.isEmpty ? "" : "BundleID: \(bid)",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }

        for ext in systemExtensions {
            let bid = ext["bundle_id"] ?? "Unknown"
            let state = ext["state"] ?? "不明"
            let itemID = nextID()
            items.append(LegacyItem(
                id: itemID,
                recommendation: state == "稼働中" ? "削除注意" : "要確認",
                category: "システム拡張",
                name: bid,
                path: "/Library/SystemExtensions (\(bid))",
                arch: "不明",
                arch_raw: "",
                created: "",
                modified: "",
                age_days: 0,
                size_bytes: 0,
                size_truncated: false,
                vendor: ext["team"] ?? "未確認",
                signature: "未確認",
                package: "",
                status: state,
                dependencies: "",
                reason: ext["raw"] ?? ""
            ))
        }
    }

    // MARK: - 7. PrivilegedHelperTools

    private func scanPrivilegedHelpers() {
        let fm = FileManager.default
        let dir = "/Library/PrivilegedHelperTools"
        guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { return }
        for name in entries where !name.hasPrefix(".") && !name.hasPrefix("com.apple.") {
            let full = (dir as NSString).appendingPathComponent(name)
            let archs = inspectMachO(at: full)
            let (archLabel, archRaw) = classifyArch(archs)
            let (created, modified, age) = fileTimestamps(full)
            let intel = isIntelOnlyLabel(archLabel)
            if !intel && age < oldDays { continue }

            let running = isPathRunning(full)
            let registered = launchdLabels[name] != nil
            var reasons: [String] = []
            if intel { reasons.append("Intel 専用バイナリ。") }
            if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }
            if running { reasons.append("現在稼働中。") }
            else if registered { reasons.append("launchctl に登録中。") }

            let rec = running ? "削除注意" : ((intel && age >= oldDays && !registered) ? "削除候補" : "要確認")
            let status = running ? "稼働中" : (registered ? "登録中" : "停止")
            let (size, _) = computeSize(full, maxFiles: 10)
            let itemID = nextID()
            inspectTargets[itemID] = full
            items.append(LegacyItem(
                id: itemID,
                recommendation: rec,
                category: "PrivilegedHelperTools",
                name: name,
                path: full,
                arch: archLabel,
                arch_raw: archRaw,
                created: created,
                modified: modified,
                age_days: age,
                size_bytes: size,
                size_truncated: false,
                vendor: "未確認",
                signature: "未確認",
                package: "",
                status: status,
                dependencies: "",
                reason: reasons.joined(separator: " ")
            ))
        }
    }

    // MARK: - 8. Plug-Ins & PreferencePanes

    private func scanPluginsAndPrefPanes() {
        let fm = FileManager.default
        let dirs: [(String, String)] = [
            ("/Library/Internet Plug-Ins", "Internet Plug-Ins"),
            (NSHomeDirectory() + "/Library/Internet Plug-Ins", "Internet Plug-Ins"),
            ("/Library/PreferencePanes", "環境設定パネル"),
            (NSHomeDirectory() + "/Library/PreferencePanes", "環境設定パネル"),
        ]
        for (dir, cat) in dirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where !name.hasPrefix(".") {
                let full = (dir as NSString).appendingPathComponent(name)
                let exec = findBundleExecutable(bundlePath: full)
                let archs = exec.map { inspectMachO(at: $0) } ?? []
                let (archLabel, archRaw) = classifyArch(archs)
                let (created, modified, age) = fileTimestamps(full)
                let intel = isIntelOnlyLabel(archLabel)
                if !intel && age < oldDays { continue }

                var reasons: [String] = []
                if intel { reasons.append("Intel 専用バイナリ。") }
                if age >= oldDays { reasons.append("最終更新から \(age / 365) 年以上経過。") }
                let rec = (intel && age >= oldDays) ? "削除候補" : "要確認"
                let (size, truncated) = computeSize(full)
                let itemID = nextID()
                inspectTargets[itemID] = full
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: rec,
                    category: cat,
                    name: name,
                    path: full,
                    arch: archLabel,
                    arch_raw: archRaw,
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: "停止",
                    dependencies: "",
                    reason: reasons.joined(separator: " ")
                ))
            }
        }
    }

    // MARK: - 9. Application Support Orphans

    private func scanApplicationSupport() {
        let fm = FileManager.default
        let skipNames: Set<String> = [
            "apple", "icloud", "cloudkit", "callhistorydb", "callhistorytransactions",
            "addressbook", "dock", "knowledge", "mobilesync", "syncservices", "crashreporter",
            "com.apple.sharedfilelist", "com.apple.tcc", "fileprovider", "clouddocs",
        ]
        let dirs: [(String, String)] = [
            ("/Library/Application Support", "Application Support (システム)"),
            (NSHomeDirectory() + "/Library/Application Support", "Application Support (ユーザー)"),
        ]

        for (dir, cat) in dirs {
            guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in entries where !name.hasPrefix(".") {
                let lower = name.lowercased()
                if lower.hasPrefix("com.apple.") || skipNames.contains(lower) { continue }
                let full = (dir as NSString).appendingPathComponent(name)
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue else { continue }

                let (created, modified, age) = fileTimestamps(full)
                if age < oldDays { continue }

                // Check if matches any installed app/vendor
                if installedAppNames.contains(lower) || installedBundleIDs.contains(lower) || installedVendors.contains(lower) {
                    continue
                }
                let matched = installedVendors.contains { v in v.count >= 4 && lower.contains(v) }
                if matched { continue }

                let (size, truncated) = computeSize(full, maxFiles: 1500)
                let itemID = nextID()
                items.append(LegacyItem(
                    id: itemID,
                    recommendation: "要確認",
                    category: cat,
                    name: name,
                    path: full,
                    arch: "非バイナリ",
                    arch_raw: "",
                    created: created,
                    modified: modified,
                    age_days: age,
                    size_bytes: size,
                    size_truncated: truncated,
                    vendor: "未確認",
                    signature: "未確認",
                    package: "",
                    status: "停止",
                    dependencies: "",
                    reason: "最終更新から \(age / 365) 年以上経過。対応するインストール済みアプリが見つかりません。"
                ))
            }
        }
    }

    // MARK: - 10. Enrich codesign & pkgutil in Parallel

    private func applyLaunchdDependenciesAndEnrich() {
        let count = items.count
        guard count > 0 else { return }

        let lock = NSLock()
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 6

        var updated = items

        for i in 0..<count {
            queue.addOperation { [weak self] in
                guard let self = self, !self.isCancelled() else { return }
                let item = items[i]
                let target = self.inspectTargets[item.id] ?? ""

                var vendor = item.vendor ?? "未確認"
                var sig = item.signature ?? "未確認"
                var pkg = item.package ?? ""
                var rec = item.recommendation
                var deps = item.dependencies ?? ""

                // Check launchd reference downgrade
                if let refPlists = self.launchdTargets[item.path], !refPlists.isEmpty {
                    let refNames = refPlists.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
                    deps = deps.isEmpty ? "参照元: \(refNames)" : "\(deps) / 参照元: \(refNames)"
                    if rec == "削除候補" { rec = "要確認" }
                }

                if !target.isEmpty && FileManager.default.fileExists(atPath: target) {
                    let (v, s) = self.getCodesignInfo(target)
                    vendor = v
                    sig = s
                    pkg = self.getPkgInfoForFile(item.path)
                }

                let newItem = LegacyItem(
                    id: item.id,
                    recommendation: rec,
                    category: item.category,
                    name: item.name,
                    path: item.path,
                    arch: item.arch,
                    arch_raw: item.arch_raw,
                    created: item.created,
                    modified: item.modified,
                    age_days: item.age_days,
                    size_bytes: item.size_bytes,
                    size_truncated: item.size_truncated,
                    vendor: vendor,
                    signature: sig,
                    package: pkg,
                    status: item.status,
                    dependencies: deps,
                    reason: item.reason
                )
                lock.lock()
                updated[i] = newItem
                lock.unlock()
            }
        }
        queue.waitUntilAllOperationsAreFinished()
        items = updated
    }

    private func getCodesignInfo(_ path: String) -> (String, String) {
        let (rc, out, err) = runCmd("/usr/bin/codesign", ["-dv", "--verbose=2", path], timeout: 5)
        let text = out + "\n" + err
        if rc != 0 {
            if text.contains("code object is not signed at all") {
                return ("未署名", "未署名")
            }
            return ("未確認", "未確認")
        }
        var authorities: [String] = []
        var team = ""
        var ident = ""
        for line in text.split(separator: "\n") {
            let s = String(line)
            if s.hasPrefix("Authority=") {
                authorities.append(String(s.dropFirst("Authority=".count)).trimmingCharacters(in: .whitespaces))
            } else if s.hasPrefix("TeamIdentifier=") {
                team = String(s.dropFirst("TeamIdentifier=".count)).trimmingCharacters(in: .whitespaces)
            } else if s.hasPrefix("Identifier=") {
                ident = String(s.dropFirst("Identifier=".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        let vendor = authorities.first ?? ((!team.isEmpty && team != "not set") ? "Team:\(team)" : "アドホック署名")
        var parts: [String] = []
        if let a = authorities.first { parts.append("Authority=\(a)") }
        if !team.isEmpty && team != "not set" { parts.append("Team=\(team)") }
        if !ident.isEmpty { parts.append("ID=\(ident)") }
        return (vendor, parts.isEmpty ? vendor : parts.joined(separator: "; "))
    }

    private func getPkgInfoForFile(_ path: String) -> String {
        let (rc, out, _) = runCmd("/usr/sbin/pkgutil", ["--file-info", path], timeout: 4)
        if rc != 0 || out.isEmpty { return "" }
        var pkgid = ""
        var installTime = ""
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        for line in out.split(separator: "\n") {
            let s = String(line)
            if s.hasPrefix("pkgid:") {
                pkgid = String(s.dropFirst("pkgid:".count)).trimmingCharacters(in: .whitespaces)
            } else if s.hasPrefix("install-time:") {
                let raw = String(s.dropFirst("install-time:".count)).trimmingCharacters(in: .whitespaces)
                if let ts = TimeInterval(raw) {
                    installTime = fmt.string(from: Date(timeIntervalSince1970: ts))
                }
            }
        }
        if pkgid.isEmpty { return "" }
        return installTime.isEmpty ? pkgid : "\(pkgid) (\(installTime))"
    }

    // MARK: - 11. Package History

    private func collectPackages() {
        let (rc, out, _) = runCmd("/usr/sbin/pkgutil", ["--pkgs"], timeout: 10)
        guard rc == 0 else { return }
        let pkgIDs = out.split(separator: "\n").map(String.init).filter { !$0.isEmpty && !$0.hasPrefix("com.apple.") }

        let lock = NSLock()
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 8
        var collected: [InstalledPackage] = []
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"

        for pid in pkgIDs {
            queue.addOperation { [weak self] in
                guard let self = self, !self.isCancelled() else { return }
                let (rc2, out2, _) = self.runCmd("/usr/sbin/pkgutil", ["--pkg-info", pid], timeout: 4)
                guard rc2 == 0 else { return }
                var ver = ""
                var loc = ""
                var installDate = ""
                var ageDays = 0
                for line in out2.split(separator: "\n") {
                    let s = String(line)
                    if s.hasPrefix("version:") {
                        ver = String(s.dropFirst("version:".count)).trimmingCharacters(in: .whitespaces)
                    } else if s.hasPrefix("location:") {
                        loc = String(s.dropFirst("location:".count)).trimmingCharacters(in: .whitespaces)
                    } else if s.hasPrefix("install-time:") {
                        let raw = String(s.dropFirst("install-time:".count)).trimmingCharacters(in: .whitespaces)
                        if let ts = TimeInterval(raw) {
                            installDate = fmt.string(from: Date(timeIntervalSince1970: ts))
                            ageDays = max(0, Int((self.nowTs - ts) / 86400.0))
                        }
                    }
                }
                let pkg = InstalledPackage(
                    pkg_id: pid,
                    version: ver,
                    location: loc.isEmpty ? "/" : loc,
                    install_date: installDate,
                    age_days: ageDays
                )
                lock.lock()
                collected.append(pkg)
                lock.unlock()
            }
        }
        queue.waitUntilAllOperationsAreFinished()
        thirdPartyPkgs = collected.sorted { $0.age_days > $1.age_days }
    }

    // MARK: - 12. System Profiler Comparison

    private func collectSystemProfilerComparison(items: [LegacyItem]) -> SystemProfilerComparison {
        let (rc, out, _) = runCmd("/usr/sbin/system_profiler", ["SPApplicationsDataType", "-json"], timeout: 45)
        guard rc == 0, let data = out.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let apps = root["SPApplicationsDataType"] as? [[String: Any]] else {
            return SystemProfilerComparison(
                available: false,
                summary: ComparisonSummary(
                    sysprof_total_apps: 0, sysprof_intel_count: 0, sysprof_i64_count: 0, sysprof_i32_count: 0,
                    mli_intel_app_count: 0, both_count: 0, sysprof_only_count: 0, sysprof_only_covered_by_other: 0,
                    mli_only_app_count: 0, mli_non_app_count: 0
                ),
                entries: []
            )
        }

        func normPath(_ p: String) -> String {
            let trimmed = p.hasSuffix("/") ? String(p.dropLast()) : p
            return trimmed.precomposedStringWithCanonicalMapping
        }

        // Index MLI Intel apps and non-app items
        var mliIntelApps: [String: LegacyItem] = [:]
        var mliAllPaths: [String: LegacyItem] = [:]
        var mliNonAppCount = 0

        for it in items {
            let np = normPath(it.path)
            mliAllPaths[np] = it
            if it.category.hasPrefix("アプリ") {
                if it.isIntelOnly {
                    mliIntelApps[np] = it
                }
            } else {
                mliNonAppCount += 1
            }
        }

        var sysprofIntel: [String: [String: Any]] = [:]
        var i64Count = 0
        var i32Count = 0

        for app in apps {
            let arch = (app["arch_kind"] as? String) ?? ""
            guard arch == "arch_i64" || arch == "arch_i32" || arch == "arch_i32_i64" else { continue }
            guard let rawPath = app["path"] as? String, !rawPath.isEmpty else { continue }
            let np = normPath(rawPath)
            sysprofIntel[np] = app
            if arch == "arch_i32" { i32Count += 1 } else { i64Count += 1 }
        }

        var entries: [ComparisonEntry] = []
        var bothCount = 0
        var sysOnlyCount = 0
        var sysOnlyCovered = 0
        var mliOnlyCount = 0
        var entryIdx = 0

        let isoParser = ISO8601DateFormatter()
        let dispFmt = DateFormatter()
        dispFmt.dateFormat = "yyyy-MM-dd HH:mm:ss"

        func formatDisplayName(_ app: [String: Any], path: String) -> String {
            let spName = (app["_name"] as? String) ?? ""
            let appFile = (path as NSString).lastPathComponent
            let appBase = (appFile as NSString).deletingPathExtension
            let ver = (app["version"] as? String) ?? ""
            let baseLabel: String
            if !spName.isEmpty && spName.lowercased() != appBase.lowercased() {
                baseLabel = "\(spName) [\(appFile)]"
            } else {
                baseLabel = appFile.isEmpty ? spName : appFile
            }
            return ver.isEmpty ? baseLabel : "\(baseLabel) (\(ver))"
        }

        for (np, app) in sysprofIntel.sorted(by: { $0.key < $1.key }) {
            entryIdx += 1
            let rawPath = (app["path"] as? String) ?? np
            let archRaw = (app["arch_kind"] as? String) ?? ""
            let archLabel = archRaw == "arch_i32" ? "Intel 32bit (i386)" : "Intel専用 (x86_64)"
            let ver = (app["version"] as? String) ?? ""
            let obtained = (app["obtained_from"] as? String) ?? ""
            var modStr = (app["lastModified"] as? String) ?? ""
            if let d = isoParser.date(from: modStr) {
                modStr = dispFmt.string(from: d)
            }

            if let mliItem = mliIntelApps[np] {
                bothCount += 1
                entries.append(ComparisonEntry(
                    id: String(format: "cmp-%04d", entryIdx),
                    source: "both",
                    name: formatDisplayName(app, path: rawPath),
                    path: rawPath,
                    version: ver,
                    arch: archLabel,
                    modified: modStr,
                    obtained_from: obtained,
                    mli_category: mliItem.category,
                    mli_covered_by: "",
                    diff_reason: "MLI とシステムレポートの両方で一致。"
                ))
            } else {
                sysOnlyCount += 1
                var coveredBy = ""
                for (mp, _) in mliAllPaths where np.hasPrefix(mp + "/") {
                    coveredBy = mp
                    break
                }
                if !coveredBy.isEmpty { sysOnlyCovered += 1 }

                let reason: String
                if !coveredBy.isEmpty {
                    reason = "MLI では親フォルダ (\(coveredBy)) として集約カバー済。"
                } else if rawPath.hasPrefix("/Library/Printers/") {
                    reason = "プリンタドライバ (/Library/Printers) 配下のアプリ（MLI のアプリ走査対象外）。"
                } else if rawPath.hasPrefix("/Applications/") {
                    reason = "深いサブフォルダまたは通常構造外のアプリ（MLI は /Applications 直下〜1階層を走査）。"
                } else {
                    reason = "通常外のフォルダにあるアプリ（システムレポートは Spotlight 経由で Mac 全体を検出）。"
                }

                entries.append(ComparisonEntry(
                    id: String(format: "cmp-%04d", entryIdx),
                    source: "sysprof_only",
                    name: formatDisplayName(app, path: rawPath),
                    path: rawPath,
                    version: ver,
                    arch: archLabel,
                    modified: modStr,
                    obtained_from: obtained,
                    mli_category: "",
                    mli_covered_by: coveredBy,
                    diff_reason: reason
                ))
            }
        }

        for (np, mliItem) in mliIntelApps.sorted(by: { $0.key < $1.key }) where sysprofIntel[np] == nil {
            entryIdx += 1
            mliOnlyCount += 1
            entries.append(ComparisonEntry(
                id: String(format: "cmp-%04d", entryIdx),
                source: "mli_only",
                name: mliItem.name,
                path: mliItem.path,
                version: "",
                arch: mliItem.arch,
                modified: mliItem.modified ?? "",
                obtained_from: "",
                mli_category: mliItem.category,
                mli_covered_by: "",
                diff_reason: "MLI の直接バイナリ解析のみで検出（Spotlight 未登録等）。"
            ))
        }

        let summary = ComparisonSummary(
            sysprof_total_apps: apps.count,
            sysprof_intel_count: sysprofIntel.count,
            sysprof_i64_count: i64Count,
            sysprof_i32_count: i32Count,
            mli_intel_app_count: mliIntelApps.count,
            both_count: bothCount,
            sysprof_only_count: sysOnlyCount,
            sysprof_only_covered_by_other: sysOnlyCovered,
            mli_only_app_count: mliOnlyCount,
            mli_non_app_count: mliNonAppCount
        )
        return SystemProfilerComparison(available: true, summary: summary, entries: entries)
    }
}
