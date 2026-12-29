import XCTest
@testable import CAT2RIGCore

final class RigctlProtocolTests: XCTestCase {
    private var radio: FakeRadio!
    private var rig: IcomRig!

    override func setUp() {
        super.setUp()
        radio = FakeRadio(freq: 14_074_000, mode: 0x01)
        rig = makeRig(radio, pttMethod: .rts)
    }

    private func cmd(_ line: String) -> String? {
        RigctlProtocol.dispatch(rig, line)
    }

    // MARK: odczyt

    func testGetFreq() {
        XCTAssertEqual(cmd("f"), "14074000\n")
        XCTAssertEqual(cmd("\\get_freq"), "14074000\n")
        XCTAssertEqual(cmd("+f"), "14074000\n")                       // prefiks trybu rozszerzonego
    }

    func testGetMode() {
        XCTAssertEqual(cmd("m"), "USB\n2400\n")
        XCTAssertEqual(cmd("\\get_mode"), "USB\n2400\n")
    }

    func testOfflineRigReturnsTimeout() {
        let silent = FakeRadio()
        silent.silent = true
        let offline = makeRig(silent, waitOnline: false)
        XCTAssertEqual(RigctlProtocol.dispatch(offline, "f"), "RPRT -5\n")
        XCTAssertEqual(RigctlProtocol.dispatch(offline, "m"), "RPRT -5\n")
        XCTAssertEqual(RigctlProtocol.dispatch(offline, "l STRENGTH"), "RPRT -5\n",
                       "radio milczy – to nie „komenda nieobsługiwana”")
    }

    // MARK: ustawianie

    func testSetFreq() {
        XCTAssertEqual(cmd("F 7074000"), "RPRT 0\n")
        XCTAssertEqual(radio.freq, 7_074_000)
        XCTAssertEqual(cmd("f"), "7074000\n")
    }

    func testSetFreqVariants() {
        XCTAssertEqual(cmd("F 3573000.000000"), "RPRT 0\n")           // format "%f" z Hamlib
        XCTAssertEqual(radio.freq, 3_573_000)
        XCTAssertEqual(cmd("\\set_freq 10136000"), "RPRT 0\n")
        XCTAssertEqual(radio.freq, 10_136_000)
        XCTAssertEqual(cmd("F VFOA 18100000"), "RPRT 0\n")            // Hamlib z argumentem VFO
        XCTAssertEqual(radio.freq, 18_100_000)
        XCTAssertEqual(cmd("F currVFO 21074000"), "RPRT 0\n")
        XCTAssertEqual(radio.freq, 21_074_000)
    }

    func testSetFreqInvalid() {
        XCTAssertEqual(cmd("F"), "RPRT -1\n")
        XCTAssertEqual(cmd("F abc"), "RPRT -1\n")
        XCTAssertEqual(cmd("F 0"), "RPRT -1\n")
    }

    func testSetMode() {
        XCTAssertEqual(cmd("M CW 500"), "RPRT 0\n")
        XCTAssertEqual(radio.mode, 0x03)
        XCTAssertEqual(cmd("M PKTUSB 0"), "RPRT 0\n")
        XCTAssertEqual(radio.mode, 0x01)
        XCTAssertEqual(cmd("M VFOA FM -1"), "RPRT 0\n")
        XCTAssertEqual(radio.mode, 0x05)
        XCTAssertEqual(cmd("M XYZ 0"), "RPRT -1\n")
        XCTAssertEqual(cmd("M"), "RPRT -1\n")
    }

    func testSetFreqRejectedByRadio() {
        radio.nakAll = true
        XCTAssertEqual(cmd("F 7074000"), "RPRT -9\n")
    }

    // MARK: PTT

    func testPTT() {
        XCTAssertEqual(cmd("t"), "0\n")
        XCTAssertEqual(cmd("T 1"), "RPRT 0\n")
        XCTAssertTrue(radio.rts)
        XCTAssertEqual(cmd("t"), "1\n")
        XCTAssertEqual(cmd("\\set_ptt 0"), "RPRT 0\n")
        XCTAssertFalse(radio.rts)
        XCTAssertEqual(cmd("T VFOA 1"), "RPRT 0\n")
        XCTAssertTrue(radio.rts)
        XCTAssertEqual(cmd("T 0"), "RPRT 0\n")
        XCTAssertEqual(cmd("T"), "RPRT -1\n")
    }

    // MARK: VFO / split / inne

    func testVfoAndSplit() {
        XCTAssertEqual(cmd("v"), "VFOA\n")
        XCTAssertEqual(cmd("V VFOA"), "RPRT 0\n")
        XCTAssertEqual(cmd("\\set_vfo VFOB"), "RPRT 0\n")
        XCTAssertEqual(cmd("s"), "0\nVFOA\n")
        XCTAssertEqual(cmd("S 0 VFOA"), "RPRT 0\n")
        XCTAssertFalse(radio.split)
    }

    // MARK: split, CTCSS, TONE/TSQL/SATMODE, Main/Sub (np. QSO Studio)

    func testSplitOnOff() {
        XCTAssertEqual(cmd("S 1 VFOB"), "RPRT 0\n")
        XCTAssertTrue(radio.split)
        XCTAssertEqual(cmd("s"), "1\nVFOB\n")
        XCTAssertEqual(cmd("\\set_split_vfo 0 VFOA"), "RPRT 0\n")
        XCTAssertFalse(radio.split)
        XCTAssertEqual(cmd("s"), "0\nVFOA\n")
        XCTAssertEqual(cmd("S"), "RPRT -1\n")
    }

    func testSplitFrequencyAndModeGoToVFOB() {
        XCTAssertEqual(cmd("S 1 VFOB"), "RPRT 0\n")
        XCTAssertEqual(cmd("I 145850000"), "RPRT 0\n")
        XCTAssertEqual(radio.freqB, 145_850_000, "częstotliwość nadawania trafia do VFO B")
        XCTAssertEqual(radio.freq, 14_074_000, "VFO A (odbiór) bez zmian")
        XCTAssertEqual(radio.exchanges % 2, 0, "VFO A wraca na miejsce")
        XCTAssertEqual(cmd("i"), "145850000\n")

        XCTAssertEqual(cmd("X FM 0"), "RPRT 0\n")
        XCTAssertEqual(radio.modeB, 0x05)
        XCTAssertEqual(radio.mode, 0x01, "emisja VFO A bez zmian")
        XCTAssertEqual(cmd("x"), "FM\n15000\n")
        XCTAssertEqual(cmd("\\set_split_freq 435300000"), "RPRT 0\n")
        XCTAssertEqual(radio.freqB, 435_300_000)
        XCTAssertEqual(cmd("I abc"), "RPRT -1\n")
        XCTAssertEqual(cmd("X XYZ 0"), "RPRT -1\n")
        // zamiany VFO nie mogą zmienić częstotliwości odbioru widocznej dla klientów
        XCTAssertTrue(waitUntil { self.cmd("f") == "14074000\n" })
    }

    func testSplitFreqWithoutSplitReturnsRxFrequency() {
        XCTAssertEqual(cmd("i"), "14074000\n")
        XCTAssertEqual(cmd("x"), "USB\n2400\n")
    }

    func testCTCSSTone() {
        XCTAssertEqual(cmd("c"), "RPRT -11\n", "nieznany, dopóki nikt nie ustawi")
        XCTAssertEqual(cmd("C 670"), "RPRT 0\n")                       // 67,0 Hz
        XCTAssertEqual(radio.toneBytes, [0x00, 0x06, 0x70])
        XCTAssertEqual(cmd("c"), "670\n")
        XCTAssertEqual(cmd("C 1318"), "RPRT 0\n")                      // 131,8 Hz
        XCTAssertEqual(radio.toneBytes, [0x00, 0x13, 0x18])
        XCTAssertEqual(cmd("C 88.5"), "RPRT 0\n", "zapis w Hz też działa")
        XCTAssertEqual(radio.toneBytes, [0x00, 0x08, 0x85])
        XCTAssertEqual(cmd("C 1234"), "RPRT -1\n", "nie ma takiego subtonu")
        XCTAssertEqual(cmd("\\set_ctcss_tone 1000"), "RPRT 0\n")
        XCTAssertEqual(cmd("\\get_ctcss_tone"), "1000\n")
    }

    func testRepeaterShiftAndOffset() {
        XCTAssertEqual(cmd("r"), "RPRT -11\n", "nieznane, dopóki nikt nie ustawi")
        XCTAssertEqual(cmd("R -"), "RPRT 0\n")
        XCTAssertEqual(radio.duplex, 0x11)
        XCTAssertEqual(cmd("r"), "-\n")
        XCTAssertEqual(cmd("R +"), "RPRT 0\n")
        XCTAssertEqual(radio.duplex, 0x12)
        XCTAssertEqual(cmd("R None"), "RPRT 0\n")
        XCTAssertEqual(radio.duplex, 0x10)
        XCTAssertEqual(cmd("R +"), "RPRT 0\n")
        XCTAssertEqual(cmd("R VFOA None"), "RPRT 0\n", "nazwa VFO przed argumentem")
        XCTAssertEqual(radio.duplex, 0x10)
        XCTAssertEqual(cmd("\\set_rptr_shift -"), "RPRT 0\n")
        XCTAssertEqual(cmd("\\get_rptr_shift"), "-\n")

        XCTAssertEqual(cmd("O 600000"), "RPRT 0\n")                   // 600 kHz
        XCTAssertEqual(radio.offsetBytes, [0x00, 0x60, 0x00], "0D 00 60 00 – setki Hz, od najmłodszych cyfr")
        XCTAssertEqual(cmd("o"), "600000\n")
        XCTAssertEqual(cmd("O 7600000"), "RPRT 0\n")                  // 7,6 MHz (70 cm)
        XCTAssertEqual(radio.offsetBytes, [0x00, 0x60, 0x07])
        XCTAssertEqual(cmd("O abc"), "RPRT -1\n")
        XCTAssertEqual(cmd("R"), "RPRT -1\n")
    }

    func testCTCSSSquelch() {
        XCTAssertEqual(cmd("\\set_ctcss_sql 1273"), "RPRT 0\n")     // 127,3 Hz
        XCTAssertEqual(radio.toneSqlBytes, [0x00, 0x12, 0x73])
        XCTAssertTrue(radio.writtenFrames.contains([0xFE, 0xFE, 0x58, 0xE0, 0x1B, 0x01, 0x00, 0x12, 0x73, 0xFD]))
        XCTAssertEqual(cmd("\\get_ctcss_sql"), "1273\n")
        XCTAssertEqual(cmd("\\set_ctcss_sql 999"), "RPRT -1\n")
    }

    /// Format subtonu jest zgodny z Hamlib i dokumentacją Icom: 127,3 Hz = 1B 00 00 12 73.
    /// RPRT -9 oznacza odmowę radia (np. IC-706MKIIG nie ustawia subtonu przez CAT).
    func testToneFrameFormatAndRadioRejection() {
        XCTAssertEqual(cmd("C 1273"), "RPRT 0\n")
        XCTAssertTrue(radio.writtenFrames.contains([0xFE, 0xFE, 0x58, 0xE0, 0x1B, 0x00, 0x00, 0x12, 0x73, 0xFD]))
        radio.rejectsTone = true
        XCTAssertEqual(cmd("C 1273"), "RPRT -9\n", "radio odrzuciło (NAK)")
        XCTAssertEqual(cmd("\\set_ctcss_sql 1273"), "RPRT -9\n")
        XCTAssertEqual(cmd("U TSQL 1"), "RPRT 0\n", "włączenie TSQL działa niezależnie od tonu")
    }

    func testToneTsqlSatmode() {
        XCTAssertEqual(cmd("U TONE 1"), "RPRT 0\n")
        XCTAssertTrue(radio.function(0x42))
        XCTAssertEqual(cmd("u TONE"), "1\n")
        XCTAssertEqual(cmd("U TONE 0"), "RPRT 0\n")
        XCTAssertFalse(radio.function(0x42))
        XCTAssertEqual(cmd("u TONE"), "0\n")
        XCTAssertEqual(cmd("U TSQL 1"), "RPRT 0\n")
        XCTAssertTrue(radio.function(0x43))
        XCTAssertEqual(cmd("U SATMODE 1"), "RPRT 0\n")
        XCTAssertTrue(radio.function(0x5A))
        XCTAssertEqual(cmd("u SATMODE"), "1\n")
        XCTAssertEqual(cmd("U SATMODE 0"), "RPRT 0\n")
        XCTAssertEqual(cmd("U NB 1"), "RPRT -11\n")
        XCTAssertEqual(cmd("U TONE"), "RPRT -1\n")
        XCTAssertEqual(cmd("u TUNER"), "RPRT -11\n")
    }

    func testMainSubReceiver() {
        XCTAssertEqual(cmd("V Sub"), "RPRT 0\n")
        XCTAssertEqual(radio.receiver, 0xD1)
        XCTAssertEqual(cmd("V Main"), "RPRT 0\n")
        XCTAssertEqual(radio.receiver, 0xD0)
        let before = radio.writtenFrames.count
        XCTAssertEqual(cmd("V VFOB"), "RPRT 0\n")
        XCTAssertEqual(radio.writtenFrames.count, before, "V VFOA/VFOB nie przełączają radia")
    }

    func testSplitNotSupportedByDriver() {
        let kw = FakeTextRadio(kind: .kenwood)
        let rig2 = makeBackend("ts590", kw)
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "S 1 VFOB"), "RPRT -11\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "S 0 VFOA"), "RPRT 0\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "C 885"), "RPRT -11\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "U TONE 1"), "RPRT -11\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "V Main"), "RPRT -11\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "R -"), "RPRT -11\n")
        XCTAssertEqual(RigctlProtocol.dispatch(rig2, "O 600000"), "RPRT -11\n")
    }

    func testSessionCommands() {
        XCTAssertEqual(cmd("\\chk_vfo"), "0\n")
        XCTAssertEqual(cmd("\\get_powerstat"), "1\n")
        XCTAssertEqual(cmd("\\get_lock_mode"), "0\n")
        XCTAssertEqual(cmd("\\set_lock_mode 0"), "RPRT 0\n")
        XCTAssertNil(cmd("q"))
        XCTAssertNil(cmd("Q"))
        XCTAssertNil(cmd("\\quit"))
    }

    func testUnknownCommandIsNotAvailable() {
        XCTAssertEqual(cmd("l AF"), "RPRT -11\n")
        XCTAssertEqual(cmd("l RFPOWER"), "RPRT -11\n")            // WSJT-X / Hamlib 4.7 pyta co 4 s
        XCTAssertEqual(cmd("u TUNER"), "RPRT -11\n")
        XCTAssertEqual(cmd("\\get_func TUNER"), "RPRT -11\n")
        XCTAssertEqual(cmd("\\foo_bar 1 2 3"), "RPRT -11\n")
    }
}

/// Sprawdza \dump_state tak, jak parsuje go netrigctl_open() w Hamlib.
final class DumpStateTests: XCTestCase {

    private func isZeroLine(_ l: String, fields: Int) -> Bool {
        let f = l.split(separator: " ")
        return f.count == fields && f.allSatisfy { Double($0) == 0 }
    }

    func testStructureMatchesHamlibParser() throws {
        let text = RigctlProtocol.dumpState
        XCTAssertTrue(text.hasSuffix("done\n"))
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let last = lines.removeLast()
        XCTAssertEqual(last, "", "brak końcowego znaku nowej linii")
        var i = 0
        func next() -> String { defer { i += 1 }; return lines[i] }

        XCTAssertEqual(next(), "1", "wersja protokołu")
        XCTAssertEqual(next(), "2", "model NET rigctl")
        XCTAssertEqual(next(), "0", "region ITU")

        // zakresy RX i TX: po 7 pól, zakończone linią z siedmioma zerami
        for name in ["RX", "TX"] {
            var count = 0
            while true {
                let l = next()
                if isZeroLine(l, fields: 7) { break }
                let f = l.split(separator: " ")
                XCTAssertEqual(f.count, 7, "\(name): \(l)")
                let start = try XCTUnwrap(Double(f[0])), end = try XCTUnwrap(Double(f[1]))
                XCTAssertLessThan(start, end)
                count += 1
            }
            XCTAssertGreaterThan(count, 0, "brak zakresów \(name)")
        }

        // kroki strojenia i filtry: po 2 pola, zakończone "0 0"
        for name in ["kroki strojenia", "filtry"] {
            var count = 0
            while true {
                let l = next()
                if isZeroLine(l, fields: 2) { break }
                let f = l.split(separator: " ")
                XCTAssertEqual(f.count, 2, "\(name): \(l)")
                XCTAssertTrue(f[0].hasPrefix("0x"), "\(name): maska emisji w hex")
                XCTAssertNotNil(Int(f[1]))
                count += 1
            }
            XCTAssertGreaterThan(count, 0, "brak: \(name)")
        }

        // rit, xit, ifshift, announces, preamp, att, 6 masek funkcji/poziomów/parametrów
        for _ in 0..<12 {
            let l = next()
            XCTAssertFalse(l.contains("="), "za mało linii przed sekcją klucz=wartość: \(l)")
        }

        // sekcja klucz=wartość aż do "done"
        var keys: [String: String] = [:]
        while true {
            let l = next()
            if l == "done" { break }
            let kv = l.split(separator: "=", maxSplits: 1).map(String.init)
            XCTAssertEqual(kv.count, 2, "zła linia: \(l)")
            keys[kv[0]] = kv[1]
        }
        XCTAssertEqual(i, lines.count, "dane po \"done\"")

        XCTAssertEqual(keys["ptt_type"], "0x1", "klient musi wysyłać PTT do nas (RIG_PTT_RIG)")
        XCTAssertEqual(keys["has_set_vfo"], "1", "bez tego WSJT-X nie ustawia częstotliwości")
        XCTAssertEqual(keys["has_set_freq"], "1")
        XCTAssertEqual(keys["has_set_ptt"], "1")
    }

    func testCoversIC706Bands() {
        let tx = RigctlProtocol.dumpState
        XCTAssertTrue(tx.contains("1800000.000000 54000000.000000"), "KF + 6 m")
        XCTAssertTrue(tx.contains("144000000.000000 148000000.000000"), "2 m")
        XCTAssertTrue(tx.contains("430000000.000000 440000000.000000"), "70 cm")
    }
}
