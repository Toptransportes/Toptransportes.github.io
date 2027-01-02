import Foundation

/// Fila de corridas e recibos enviada ao script do Google (porta do Envio.java).
/// Guarda em arquivo e reenvia quando houver internet.
final class Envio {
    static let shared = Envio()
    static let TOKEN = "20f114b652d7fe2122f1"

    private let lock = NSLock()
    private var rodando = false

    private var arq: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("fila.json")
    }

    var url: String {
        get { UserDefaults.standard.string(forKey: "url") ?? "" }
    }
    func setUrl(_ u: String) {
        UserDefaults.standard.set(u, forKey: "url")
        flush()
    }

    private func ler() -> [[String: Any]] {
        guard let d = try? Data(contentsOf: arq),
              let a = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]] else { return [] }
        return a
    }
    private func salvar(_ a: [[String: Any]]) {
        if let d = try? JSONSerialization.data(withJSONObject: a) {
            try? d.write(to: arq, options: .atomic)
        }
    }

    func pendentes() -> Int {
        lock.lock(); defer { lock.unlock() }
        return ler().count
    }

    func add(_ o: [String: Any]) {
        lock.lock()
        var a = ler(); a.append(o); salvar(a)
        lock.unlock()
        flush()
    }

    func flush() {
        lock.lock()
        if rodando { lock.unlock(); return }
        let u = url
        if u.isEmpty { lock.unlock(); return }
        rodando = true
        lock.unlock()

        DispatchQueue.global(qos: .utility).async {
            while true {
                self.lock.lock()
                let a = self.ler()
                if a.isEmpty { self.lock.unlock(); break }
                let item = a[0]
                self.lock.unlock()

                if !self.post(u, item) { break }

                self.lock.lock()
                var b = self.ler()
                if !b.isEmpty { b.removeFirst(); self.salvar(b) }
                self.lock.unlock()
            }
            self.lock.lock(); self.rodando = false; self.lock.unlock()
        }
    }

    private func post(_ u: String, _ oIn: [String: Any]) -> Bool {
        guard let url = URL(string: u) else { return false }
        var o = oIn; o["token"] = Envio.TOKEN
        guard let body = try? JSONSerialization.data(withJSONObject: o) else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        var ok = false
        let sem = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: req) { _, resp, _ in
            if let h = resp as? HTTPURLResponse { ok = h.statusCode >= 200 && h.statusCode < 400 }
            sem.signal()
        }
        task.resume()
        sem.wait()
        return ok
    }
}
