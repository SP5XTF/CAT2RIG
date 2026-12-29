import Foundation

/// Protokół rigctld (to, czego używa Hamlib "NET rigctl", model 2).
public enum RigctlProtocol {
    // Odpowiedź na \dump_state (protokół 1) – wspólna dla wszystkich radiów. Maska emisji Hamlib:
    // AM=1 CW=2 USB=4 LSB=8 RTTY=0x10 FM=0x20 WFM=0x40 CWR=0x80 RTTYR=0x100
    // PKTLSB=0x400 PKTUSB=0x800 PKTFM=0x1000  ->  0x1dff
    public static let dumpState: String = [
        "1",                                                    // wersja protokołu
        "2",                                                    // model: NET rigctl
        "0",                                                    // (dawniej region ITU)
        // zakresy RX: start stop emisje min_moc max_moc vfo antena
        "30000.000000 199999999.000000 0x1dff -1 -1 0x3 0x0",
        "400000000.000000 470000000.000000 0x1dff -1 -1 0x3 0x0",
        "1240000000.000000 1300000000.000000 0x1dff -1 -1 0x3 0x0",
        "0 0 0 0 0 0 0",
        // zakresy TX (moc w mW)
        "1800000.000000 54000000.000000 0x1dff 5000 100000 0x3 0x0",
        "70000000.000000 70500000.000000 0x1dff 5000 50000 0x3 0x0",
        "144000000.000000 148000000.000000 0x1dff 5000 50000 0x3 0x0",
        "430000000.000000 440000000.000000 0x1dff 5000 20000 0x3 0x0",
        "1240000000.000000 1300000000.000000 0x1dff 5000 10000 0x3 0x0",
        "0 0 0 0 0 0 0",
        // kroki strojenia
        "0x1dff 1", "0x1dff 10", "0x1dff 100", "0x1dff 1000",
        "0 0",
        // filtry
        "0x1c 2400", "0x1c 1800", "0x2 2400", "0x2 500",
        "0x1 9000", "0x1 2400", "0x20 15000", "0x20 6000", "0x40 230000",
        "0 0",
        "0",            // max RIT
        "0",            // max XIT
        "0",            // max IF shift
        "0",            // announces
        "10",           // preamp
        "20",           // tłumik
        "0x4000030", "0x4000030", // funkcje get/set: TONE (0x10), TSQL (0x20), SATMODE (1<<26)
        "0x140000000", "0x0",   // poziomy get (STRENGTH, RFPOWER_METER) / set
        "0x0", "0x0",   // parametry get/set
        "vfo_ops=0x0",
        "ptt_type=0x1", // RIG_PTT_RIG – klient wysyła PTT do nas
        "targetable_vfo=0x0",
        "has_set_vfo=1",
        "has_get_vfo=1",
        "has_set_freq=1",
        "has_get_freq=1",
        "has_set_mode=1",
        "has_get_mode=1",
        "has_set_ptt=1",
        "has_get_ptt=1",
        "timeout=1000",
        "done",
    ].joined(separator: "\n") + "\n"

    static let longNames: [String: String] = [
        "\\get_freq": "f", "\\set_freq": "F",
        "\\get_mode": "m", "\\set_mode": "M",
        "\\get_vfo": "v", "\\set_vfo": "V",
        "\\get_ptt": "t", "\\set_ptt": "T",
        "\\get_split_vfo": "s", "\\set_split_vfo": "S",
        "\\quit": "q",
        "\\get_level": "l",
        "\\get_func": "u", "\\set_func": "U",
        "\\get_split_freq": "i", "\\set_split_freq": "I",
        "\\get_split_mode": "x", "\\set_split_mode": "X",
        "\\get_ctcss_tone": "c", "\\set_ctcss_tone": "C",
        "\\get_rptr_shift": "r", "\\set_rptr_shift": "R",
        "\\get_rptr_offs": "o", "\\set_rptr_offs": "O",
    ]

    static func rprt(_ e: HamlibErr) -> String { "RPRT \(e.rawValue)\n" }

    /// Zwraca odpowiedź albo nil, gdy klient kończy sesję.
    public static func dispatch(_ rig: RigBackend, _ line: String) -> String? {
        let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard var cmd = parts.first else { return rprt(.einval) }
        // prefiksy trybu rozszerzonego (+ ; | ,) – odpowiadamy zwykłym formatem
        let stripped = String(cmd.drop(while: { "+;|,".contains($0) }))
        if !stripped.isEmpty { cmd = stripped }
        cmd = longNames[cmd] ?? cmd
        var args = Array(parts.dropFirst())
        // niektóre wersje Hamlib dodają VFO jako pierwszy argument (np. "F VFOA 14074000") – pomijamy go
        let vfoNames: Set<String> = ["VFOA", "VFOB", "VFOC", "currVFO", "VFO", "Main", "Sub",
                                     "MainA", "MainB", "SubA", "SubB", "TX", "RX", "MEM", "None"]
        // („R None” to simplex, a nie nazwa VFO)
        if let first = args.first, vfoNames.contains(first), cmd != "V",
           !(cmd == "R" && first == "None" && args.count == 1) {
            args.removeFirst()
        }

        switch cmd {
        case "q", "Q":
            return nil
        case "\\dump_state":
            return dumpState
        case "\\chk_vfo":
            return "0\n"
        case "\\get_powerstat":
            return "1\n"
        case "\\get_lock_mode":                 // Hamlib 4.7 pyta o to co kilka sekund
            return "0\n"
        case "\\set_lock_mode":
            return rprt(.ok)

        case "f":
            let s = rig.state
            return s.online ? "\(s.freq)\n" : rprt(.etimeout)
        case "F":
            guard let a = args.first, let v = Double(a) else { return rprt(.einval) }
            return rprt(rig.setFreq(Int(v.rounded())))

        case "m":
            let s = rig.state
            return s.online ? "\(s.mode)\n\(s.width)\n" : rprt(.etimeout)
        case "M":
            guard let a = args.first else { return rprt(.einval) }
            return rprt(rig.setMode(a))

        case "t":
            return rig.state.ptt ? "1\n" : "0\n"
        case "T":
            guard let a = args.first else { return rprt(.einval) }
            return rprt(rig.setPTT(a != "0"))

        case "v":
            return "VFOA\n"
        case "V":
            // Main / Sub – wybór odbiornika (IC-9700, IC-7610); VFOA, VFOB, currVFO itd. bez zmian
            // (WSJT-X wysyła je często i nie mogą przełączać radia)
            switch args.first?.lowercased() {
            case "main": return rprt(rig.selectReceiver(true))
            case "sub": return rprt(rig.selectReceiver(false))
            default: return rprt(.ok)
            }
        case "s":
            return (rig.extras.split ?? false) ? "1\nVFOB\n" : "0\nVFOA\n"

        case "i":
            let e = rig.extras, s = rig.state
            if let f = e.txFreq { return "\(f)\n" }
            return s.online ? "\(s.freq)\n" : rprt(.etimeout)     // bez splitu nadajemy na częstotliwości odbioru
        case "I":
            guard let a = args.first, let v = Double(a) else { return rprt(.einval) }
            return rprt(rig.setSplitFreq(Int(v.rounded())))

        case "x":
            let e = rig.extras, s = rig.state
            if let m = e.txMode { return "\(m)\n\(ModeWidths.width(for: m))\n" }
            return s.online ? "\(s.mode)\n\(s.width)\n" : rprt(.etimeout)
        case "X":
            guard let a = args.first else { return rprt(.einval) }
            return rprt(rig.setSplitMode(a))

        case "c":
            guard let t = rig.extras.ctcssTenths else { return rprt(.enavail) }
            return "\(t)\n"
        case "C":
            guard let a = args.first, let v = Double(a) else { return rprt(.einval) }
            // rigctl podaje subton w dziesiątych Hz (885); akceptujemy też 88.5
            let tenths = v < 300 && a.contains(".") ? Int((v * 10).rounded()) : Int(v.rounded())
            return rprt(rig.setCTCSSTone(tenths))

        case "r":
            guard let sh = rig.extras.repeaterShift else { return rprt(.enavail) }
            return "\(sh)\n"
        case "R":
            guard let a = args.first else { return rprt(.einval) }
            return rprt(rig.setRepeaterShift(a == "+" || a == "-" ? a : "None"))
        case "o":
            guard let off = rig.extras.repeaterOffset else { return rprt(.enavail) }
            return "\(off)\n"
        case "O":
            guard let a = args.first, let v = Double(a) else { return rprt(.einval) }
            return rprt(rig.setRepeaterOffset(Int(v.rounded())))
        case "\\get_ctcss_sql":
            guard let t = rig.extras.ctcssSqlTenths else { return rprt(.enavail) }
            return "\(t)\n"
        case "\\set_ctcss_sql":
            guard let a = args.first, let v = Double(a) else { return rprt(.einval) }
            let tenths = v < 300 && a.contains(".") ? Int((v * 10).rounded()) : Int(v.rounded())
            return rprt(rig.setCTCSSSquelch(tenths))

        case "u":
            switch args.first?.uppercased() {
            case "TONE":
                guard let on = rig.extras.tone else { return rprt(.enavail) }
                return on ? "1\n" : "0\n"
            case "TSQL":
                guard let on = rig.extras.tsql else { return rprt(.enavail) }
                return on ? "1\n" : "0\n"
            case "SATMODE":
                guard let on = rig.extras.satmode else { return rprt(.enavail) }
                return on ? "1\n" : "0\n"
            default:
                return rprt(.enavail)
            }
        case "U":
            guard args.count >= 2, let f = args.first else { return rprt(.einval) }
            return rprt(rig.setFunc(f, args[1] != "0"))
        case "l":
            // S-metr i moc (gdy radio/sterownik je podaje)
            let s = rig.state
            switch args.first?.uppercased() {
            case "STRENGTH":
                guard s.online else { return rprt(.etimeout) }   // radio nie odpowiada – to nie „nieobsługiwane”
                if s.ptt { return "-54\n" }                     // podczas nadawania S-metra nie ma – S0
                guard let db = s.sMeterDB else { return rprt(.enavail) }
                return "\(db)\n"
            case "RFPOWER_METER":
                guard s.online else { return rprt(.etimeout) }
                guard s.ptt else { return "0.000000\n" }
                guard let p = s.powerPercent else { return rprt(.enavail) }
                return String(format: "%.6f\n", Double(p) / 100)
            default:
                return rprt(.enavail)
            }
        case "S":
            guard let a = args.first else { return rprt(.einval) }
            let on = a != "0"
            let rc = rig.setSplit(on)
            // radio bez splitu przez CAT: „split wyłączony” to dla niego stan normalny
            return rprt(rc == .enavail && !on ? .ok : rc)

        default:
            return rprt(.enavail)
        }
    }
}
