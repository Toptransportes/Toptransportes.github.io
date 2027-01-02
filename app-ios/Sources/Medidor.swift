import Foundation

/// Porta fiel do Conta.java (Android): conta a corrida pela mesma regra
/// (velocidade confirmada pela posição). Mesma aritmética da página (fare/addFix).
final class Medidor {
    static let ACC = 40.0, PASSO = 10.0
    static let BURACO: Int64 = 15000

    var ini: Int64 = 0, fix: Int64 = 0, at: Int64 = 0, mq: Int64 = 0
    var base = 0.0, kmTar = 0.0, minTar = 0.0, mc = 0.0, mult = 1.0
    var m = 0.0, mp = 0.0, md = 0.0, D = 0.0, acc = 0.0
    var nf = 0, nv = 0, gaps = 0
    var bad = false
    var a: [Double]? , b: [Double]? , p: [Double]? , ult: [Double]?
    var va: Double?
    var pts: [[Double]] = []

    private let lock = NSRecursiveLock()
    private func run<T>(_ f: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return f() }

    static func agora() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    // igual ao Math.round do Java/JS: floor(x + 0.5)
    static func jround(_ z: Double) -> Double { (z + 0.5).rounded(.down) }
    static func r5(_ v: Double) -> Double { jround(v * 1e5) / 1e5 }
    static func dist(_ a: [Double], _ b: [Double]) -> Double {
        let r = Double.pi / 180
        let x = sin((b[0] - a[0]) * r / 2), y = sin((b[1] - a[1]) * r / 2)
        return 12742000 * asin((x * x + cos(a[0] * r) * cos(b[0] * r) * y * y).squareRoot())
    }

    func valor() -> Double {
        run {
            let v = (base + m / 1000 * kmTar + Double(Medidor.agora() - ini) / 60000.0 * minTar) * mult
            return Medidor.jround(max(v, mc) * 100 + 1e-6) / 100.0
        }
    }

    private func ponto(_ q: [Double], _ gap: Bool) {
        var j = [Medidor.r5(q[0]), Medidor.r5(q[1])]
        if gap { j.append(1) }
        pts.append(j); ult = q
    }

    /// Mesma regra de trecho() na página: só entra o que velocidade e posição confirmam.
    func trecho(_ ac: Double, _ fim: Bool) {
        run {
            guard let a = a, let p = p else { return }
            let S = Medidor.dist(a, p), s = Double(fix - at) / 1000.0
            let passo = max(Medidor.PASSO, ac * 0.6)
            if !fim && (s < 5 || S < passo) { return }
            m += bad ? ((S >= passo && S / max(s, 1) >= 0.5) ? S : 0) : min(D, S * 1.3 + 5)
            self.a = p; at = fix; D = 0; bad = false
        }
    }

    func add(_ lat: Double, _ lng: Double, _ ac: Double, _ now: Int64, _ velIn: Double?) {
        run {
            if ac > Medidor.ACC { return }
            let q = [lat, lng]; acc = ac
            var vel = velIn
            if let v = vel, v < 0.5 { vel = 0.0 }
            if a == nil {
                a = q; b = q; p = q; at = now; fix = now; va = vel; nf = 1; ponto(q, false); return
            }
            let quieto = now - fix
            if quieto <= 0 { return }
            let s = Double(quieto) / 1000.0
            let salto = Medidor.dist(p!, q)
            if salto / max(s, 1) > 60 { return }
            let gap = quieto > Medidor.BURACO && salto > 50
            nf += 1; mq = max(mq, quieto); if vel == nil { nv += 1 }
            let db = Medidor.dist(b!, q)
            if gap || (db >= max(Medidor.PASSO, ac * 0.6) && !(vel != nil && vel == 0 && db < 50)) { mp += db; b = q }
            if gap {
                trecho(ac, true); m += salto; a = q; at = now; D = 0; bad = false
            } else if vel == nil {
                bad = true
            } else {
                let d = (vel! + (va ?? vel!)) / 2 * s; D += d; md += d
            }
            p = q; fix = now; va = vel
            trecho(ac, false)
            if gap { gaps += 1; ponto(q, true) }
            else if ult == nil || Medidor.dist(ult!, q) >= 20 { ponto(q, false) }
        }
    }

    func pontosJSON() -> String {
        run {
            let d = try? JSONSerialization.data(withJSONObject: pts)
            return d.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        }
    }

    /// Mesmo JSON do Conta.json(tudo) do Android.
    func json(_ tudo: Bool) -> String {
        run {
            var o: [String: Any] = [
                "ativa": true, "ini": ini, "m": m, "mp": mp, "md": md,
                "nf": nf, "nv": nv, "mq": mq, "mult": mult, "gaps": gaps,
                "n": pts.count, "valor": valor()
            ]
            if let p = p {
                o["lat"] = p[0]; o["lng"] = p[1]; o["acc"] = acc
                o["idade"] = Medidor.agora() - fix
            }
            if tudo {
                o["fix"] = fix; o["at"] = at; o["D"] = D; o["bad"] = bad
                o["base"] = base; o["km"] = kmTar; o["min"] = minTar; o["mc"] = mc
                if let a = a { o["a"] = [a[0], a[1]] }
                o["pts"] = pts
            }
            let d = try? JSONSerialization.data(withJSONObject: o)
            return d.flatMap { String(data: $0, encoding: .utf8) } ?? "{\"ativa\":false}"
        }
    }

    // ----- persistência (recupera corrida após o app ser morto) -----
    private static func arq() -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("corrida.json")
    }
    func salvar() {
        let s = json(true)
        try? s.data(using: .utf8)?.write(to: Medidor.arq(), options: .atomic)
    }
    static func apagar() { try? FileManager.default.removeItem(at: arq()) }

    static func novo(_ t: [String: Any]) -> Medidor {
        let c = Medidor()
        c.ini = agora(); c.fix = c.ini
        c.base = (t["base"] as? Double) ?? 0
        c.kmTar = (t["km"] as? Double) ?? 0
        c.minTar = (t["min"] as? Double) ?? 0
        c.mc = (t["mc"] as? Double) ?? 0
        c.mult = (t["mult"] as? Double) ?? 1
        return c
    }

    static func recuperar() -> Medidor? {
        guard let data = try? Data(contentsOf: arq()),
              let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let c = novo(o)
        c.ini = (o["ini"] as? NSNumber)?.int64Value ?? c.ini
        c.m = (o["m"] as? Double) ?? 0
        c.mp = (o["mp"] as? Double) ?? 0
        c.md = (o["md"] as? Double) ?? 0
        c.nf = (o["nf"] as? Int) ?? 0
        c.nv = (o["nv"] as? Int) ?? 0
        c.mq = (o["mq"] as? NSNumber)?.int64Value ?? 0
        c.gaps = (o["gaps"] as? Int) ?? 0
        c.fix = (o["fix"] as? NSNumber)?.int64Value ?? c.ini
        c.acc = (o["acc"] as? Double) ?? 99
        if let arr = o["pts"] as? [[Any]] {
            c.pts = arr.map { $0.compactMap { ($0 as? NSNumber)?.doubleValue } }
        }
        if let aAny = o["a"] as? [Any], let lat = o["lat"] as? Double, let lng = o["lng"] as? Double {
            let a = aAny.compactMap { ($0 as? NSNumber)?.doubleValue }
            guard a.count == 2 else { return c }
            c.a = a; c.p = [lat, lng]; c.ult = c.p; c.b = c.p
            c.at = (o["at"] as? NSNumber)?.int64Value ?? c.fix
            c.D = (o["D"] as? Double) ?? 0
            c.bad = (o["bad"] as? Bool) ?? false
        }
        return c
    }
}
