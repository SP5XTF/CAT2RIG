import Foundation

/// Sposób kluczowania nadajnika.
public enum PTTMethod: String, CaseIterable, Identifiable {
    case off = "none"   // brak / VOX
    case cat            // komendą CAT (CI-V 1C 00, Yaesu TX1;, Kenwood TX;, FT-817 0x08)
    case rts, dtr       // linią RTS/DTR interfejsu
    public var id: String { rawValue }
}

/// Kody błędów Hamlib (RPRT n).
public enum HamlibErr: Int {
    case ok = 0, einval = -1, etimeout = -5, erjcted = -9, enavail = -11
}

public struct RigState: Equatable {
    public var freq = 0
    public var mode = "USB"
    public var width = 2400
    public var ptt = false
    public var online = false
    /// Szybkie zmiany częstotliwości – radio skanuje (SCAN) albo ktoś szybko kręci gałką.
    public var scanning = false
    /// S-metr w dB względem S9 (S0 = -54, S9 = 0, S9+60 = 60); nil – radio/sterownik nie podaje.
    public var sMeterDB: Int? = nil
    /// Moc wyjściowa w % (tylko podczas nadawania); nil – brak odczytu.
    public var powerPercent: Int? = nil
    /// true: moc jest odczytem względnym (wskazanie miernika radia podczas nadawania,
    /// bez kalibracji), np. IC-706MKIIG – CI-V nie ma tam komendy odczytu mocy.
    public var powerRelative = false
}

/// Wspólny interfejs sterowników radia (Icom/Xiegu CI-V, Yaesu, Kenwood/Elecraft).
/// Używa go serwer rigctl i okno programu.
public protocol RigBackend: AnyObject, Sendable {
    var state: RigState { get }
    var debugFrames: Bool { get set }
    func setFreq(_ hz: Int) -> HamlibErr
    func setMode(_ name: String) -> HamlibErr
    func setPTT(_ on: Bool) -> HamlibErr
    func close()

    // Split i CTCSS (komendy rigctl S/s, I/i, X/x, C/c, U/u TONE|TSQL).
    // Sterowniki, które tego nie obsługują, zwracają .enavail (RPRT -11).
    var extras: RigExtras { get }
    func setSplit(_ on: Bool) -> HamlibErr
    func setSplitFreq(_ hz: Int) -> HamlibErr
    func setSplitMode(_ name: String) -> HamlibErr
    /// Subton CTCSS w dziesiątych częściach Hz (88,5 Hz = 885).
    func setCTCSSTone(_ tenths: Int) -> HamlibErr
    /// Funkcje TONE (nadawanie subtonu), TSQL (blokada szumów na subton), SATMODE (tryb satelitarny).
    func setFunc(_ name: String, _ on: Bool) -> HamlibErr
    /// Wybór odbiornika Main / Sub (IC-9700, IC-7610). Inne nazwy VFO są ignorowane (RPRT 0).
    func selectReceiver(_ main: Bool) -> HamlibErr
    /// Przesunięcie przemiennikowe: "+", "-" albo "None" (simplex).
    func setRepeaterShift(_ shift: String) -> HamlibErr
    /// Wielkość przesunięcia w Hz (np. 600000).
    func setRepeaterOffset(_ hz: Int) -> HamlibErr
    /// Subton blokady szumów (TSQL) w dziesiątych Hz.
    func setCTCSSSquelch(_ tenths: Int) -> HamlibErr
}

/// Stan split i CTCSS. nil = nieznany (np. radio nie pozwala go odczytać, a nikt go nie ustawił).
public struct RigExtras: Equatable {
    public var split: Bool? = nil
    public var txFreq: Int? = nil
    public var txMode: String? = nil
    public var ctcssTenths: Int? = nil
    public var tone: Bool? = nil
    public var tsql: Bool? = nil
    public var satmode: Bool? = nil
    public var repeaterShift: String? = nil      // "+", "-", "None"
    public var repeaterOffset: Int? = nil
    public var ctcssSqlTenths: Int? = nil
    public init() {}
}

/// Standardowe subtony CTCSS (dziesiąte części Hz), jak w Hamlib (common_ctcss_list).
public enum CTCSS {
    public static let tones: [Int] = [
        670, 693, 719, 744, 770, 797, 825, 854, 885, 915, 948, 974, 1000, 1035, 1072, 1109,
        1148, 1188, 1230, 1273, 1318, 1365, 1413, 1462, 1500, 1567, 1598, 1622, 1655, 1679,
        1713, 1738, 1773, 1799, 1835, 1862, 1899, 1928, 1966, 1995, 2035, 2065, 2107, 2181,
        2257, 2291, 2336, 2418, 2503, 2541,
    ]
    public static func isValid(_ tenths: Int) -> Bool { tones.contains(tenths) }
}

/// Wykrywanie SCAN – wspólne dla wszystkich sterowników.
public enum ScanDetection {
    public static let window: TimeInterval = 2.0
    public static let minChanges = 4
}

/// Przybliżone szerokości filtrów do raportowania klientom.
public enum ModeWidths {
    public static func width(for mode: String, narrow: Bool = false) -> Int {
        let base = mode.hasPrefix("PKT") ? String(mode.dropFirst(3)) : mode
        switch base {
        case "LSB", "USB": return narrow ? 1800 : (mode.hasPrefix("PKT") ? 3000 : 2400)
        case "CW", "CWR": return narrow ? 500 : 2400
        case "RTTY", "RTTYR": return narrow ? 500 : 2400
        case "AM": return narrow ? 2400 : 9000
        case "FM": return narrow ? 6000 : 15000
        case "WFM": return 230000
        default: return 2400
        }
    }
}
