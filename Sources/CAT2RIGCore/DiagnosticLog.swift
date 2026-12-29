import Foundation

/// Log programu w pliku – do wysłania autorowi przez testerów.
///
/// Okno pokazuje tylko ostatnie 300 wpisów i traci je po zamknięciu programu. Tutaj trafia
/// wszystko i zostaje także po zawieszeniu albo ponownym uruchomieniu CAT2RIG:
/// `~/Library/Logs/CAT2RIG/cat2rig.log`, a po przekroczeniu limitu starsza część
/// w `cat2rig.old.log`. Zapis idzie własną kolejką, więc nie czeka na niego ani okno, ani radio.
public final class DiagnosticLog: @unchecked Sendable {

    public static let shared = DiagnosticLog(
        directory: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/CAT2RIG"))

    public let url: URL
    let previousURL: URL
    private let maxBytes: Int
    private let queue = DispatchQueue(label: "cat2rig.diagnostic-log", qos: .utility)
    // dostęp tylko na `queue`
    private var file: FileHandle?
    private var size = 0
    private let formatter: DateFormatter

    init(directory: URL, maxBytes: Int = 3_000_000) {
        url = directory.appendingPathComponent("cat2rig.log")
        previousURL = directory.appendingPathComponent("cat2rig.old.log")
        self.maxBytes = maxBytes
        formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    }

    /// Dopisuje wpis; wraca od razu, można wołać z dowolnego wątku.
    public func write(_ message: String) {
        let now = Date()
        queue.async { [self] in
            append("\(formatter.string(from: now))  \(message)\n")
        }
    }

    /// Czeka, aż wszystkie dotychczasowe wpisy trafią do pliku (zamykanie programu).
    public func flush() {
        queue.sync {}
    }

    private func append(_ line: String) {
        let data = Data(line.utf8)
        if file != nil && size + data.count > maxBytes {
            try? file?.close()
            file = nil
            try? FileManager.default.removeItem(at: previousURL)
            try? FileManager.default.moveItem(at: url, to: previousURL)
        }
        if file == nil { openFile() }
        do {
            try file?.write(contentsOf: data)
            size += data.count
        } catch {
            file = nil                    // np. pełny dysk – następny wpis spróbuje od nowa
        }
    }

    private func openFile() {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path) { _ = fm.createFile(atPath: url.path, contents: nil) }
        guard let f = try? FileHandle(forWritingTo: url) else { return }
        size = Int((try? f.seekToEnd()) ?? 0)
        file = f
    }

    // MARK: plik do wysłania

    /// Proponowana nazwa pliku: "CAT2RIG-log-1.10.2-20261229-0115.txt".
    public static func reportFileName(version: String, date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmm"
        return "CAT2RIG-log-\(version)-\(f.string(from: date)).txt"
    }

    /// Jeden plik tekstowy: ustawienia, log programu (starsza i bieżąca część), koniec logu Hamlib.
    /// Ścieżka katalogu domowego (zawiera nazwę użytkownika) jest zamieniana na „~”.
    public func report(header: [(name: String, value: String)], hamlibLog: URL?,
                       home: String = NSHomeDirectory()) -> String {
        flush()
        var out = "CAT2RIG – log\n\n"
        for (name, value) in header { out += "\(name): \(value)\n" }
        out += "\n===== cat2rig.log =====\n"
        out += Self.tail(of: previousURL, maxBytes: maxBytes) ?? ""
        out += Self.tail(of: url, maxBytes: maxBytes) ?? ""
        if let hamlibLog = hamlibLog, let text = Self.tail(of: hamlibLog, maxBytes: 1_000_000), !text.isEmpty {
            out += "\n===== hamlib.log =====\n" + text
        }
        return home.count > 1 ? out.replacingOccurrences(of: home, with: "~") : out
    }

    /// Koniec pliku, od pełnej linii; nil, gdy pliku nie ma.
    static func tail(of url: URL, maxBytes: Int) -> String? {
        guard let f = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? f.close() }
        let end = Int((try? f.seekToEnd()) ?? 0)
        let start = max(0, end - maxBytes)
        guard (try? f.seek(toOffset: UInt64(start))) != nil,
              var data = try? f.readToEnd() else { return "" }
        if start > 0, let nl = data.firstIndex(of: 0x0A) {
            data = data[data.index(after: nl)...]
        }
        return String(decoding: data, as: UTF8.self)
    }
}
