import UIKit
import WebKit

/// Tela do app: a mesma página do site, guardada dentro do app (WKWebView),
/// com a ponte "Nativo" e a contagem nativa em segundo plano.
final class WebVC: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private var web: WKWebView!
    private var medidor: Medidor?
    private var empurrar: Timer?
    private var ultimoSave: Int64 = 0

    private var versao: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
    }

    override func loadView() {
        let cfg = WKWebViewConfiguration()
        cfg.setURLSchemeHandler(AssetScheme(), forURLScheme: "topapp")
        cfg.allowsInlineMediaPlayback = true
        let cc = cfg.userContentController
        cc.add(self, name: "top")
        let js = (try? String(contentsOf: Bundle.main.url(forResource: "ponte", withExtension: "js")!, encoding: .utf8)) ?? ""
        cc.addUserScript(WKUserScript(source: js.replacingOccurrences(of: "__VERSAO__", with: versao),
                                      injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = self
        web.isOpaque = false
        web.backgroundColor = UIColor(white: 0.039, alpha: 1)   // #0a0a0a
        web.scrollView.backgroundColor = web.backgroundColor
        view = web
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark

        Localizacao.shared.aoAndar = { [weak self] lat, lng, acc, now, vel in
            self?.medidor?.add(lat, lng, acc, now, vel)
        }
        // Recupera corrida se o app foi morto no meio.
        if let c = Medidor.recuperar() {
            medidor = c
            Localizacao.shared.ligarCorrida()
        }
        Localizacao.shared.pedirPermissao()
        Localizacao.shared.ligarLeve()

        web.load(URLRequest(url: URL(string: "topapp://top/teste-motorista/index.html")!))

        empurrar = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in self?.empurraEstado() }

        NotificationCenter.default.addObserver(self, selector: #selector(voltou),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func voltou() { Envio.shared.flush() }

    // ----- empurra o estado pro cache da página -----
    private func empurraEstado() {
        guard UIApplication.shared.applicationState == .active else { return }
        let estado: String
        if let c = medidor {
            estado = c.json(true)
            let agora = Medidor.agora()
            if agora - ultimoSave > 5000 { c.salvar(); ultimoSave = agora }
        } else {
            estado = inativo()
        }
        let pontos = medidor?.pontosJSON() ?? "[]"
        let fila = Envio.shared.pendentes()
        let envio = Envio.shared.url
        let gpsok = Localizacao.shared.autorizado

        let js = """
        (function(){var c=window.__top;if(!c)return;\
        c.estado=\(jsStr(estado));c.pontos=\(jsStr(pontos));\
        c.fila=\(fila);c.gpsok=\(gpsok ? "true" : "false");\
        if(document.activeElement&&document.activeElement.id==='c-url'){}else{c.envio=\(jsStr(envio))}})();
        """
        web.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Estado fora de corrida, com a última posição (pra mapa e botão Iniciar).
    private func inativo() -> String {
        var o: [String: Any] = ["ativa": false]
        if let l = Localizacao.shared.ultima {
            o["lat"] = l.coordinate.latitude
            o["lng"] = l.coordinate.longitude
            o["acc"] = l.horizontalAccuracy > 0 ? l.horizontalAccuracy : 30
            o["idade"] = Medidor.agora() - Int64(l.timestamp.timeIntervalSince1970 * 1000)
        }
        let d = try? JSONSerialization.data(withJSONObject: o)
        return d.flatMap { String(data: $0, encoding: .utf8) } ?? "{\"ativa\":false}"
    }

    private func jsStr(_ s: String) -> String {
        let d = try! JSONSerialization.data(withJSONObject: [s])
        let a = String(data: d, encoding: .utf8)!   // ["..."]
        return String(a.dropFirst().dropLast())
    }

    // ----- mensagens vindas da página (ponte.js) -----
    func userContentController(_ u: WKUserContentController, didReceive msg: WKScriptMessage) {
        guard let body = msg.body as? [String: Any], let m = body["m"] as? String else { return }
        let a = (body["a"] as? String) ?? ""
        switch m {
        case "iniciar":
            guard Localizacao.shared.autorizado else { Localizacao.shared.pedirPermissao(); return }
            if medidor != nil { return }
            guard let t = obj(a) else { return }
            let c = Medidor.novo(t); c.salvar(); medidor = c
            Localizacao.shared.ligarCorrida()
            empurraEstado()
        case "finalizar":
            medidor?.trecho(0, true)
            medidor?.salvar()
            Localizacao.shared.pararCorrida()
            empurraEstado()
        case "dinamica":
            if let v = Double(a), v == 1 || v == 1.1 || v == 1.2 { medidor?.mult = v; medidor?.salvar() }
        case "limpar":
            Medidor.apagar(); medidor = nil
        case "setEnvio":
            Envio.shared.setUrl(a.trimmingCharacters(in: .whitespaces))
        case "enviarCorrida":
            if let o = obj(a) { Envio.shared.add(o) }
        case "enviarRecibo":
            if let w = obj(a), let inner = w["json"] as? String, var o = obj(inner) {
                o["tipo"] = "recibo"
                o["email"] = w["email"] as? String ?? ""
                o["png"] = w["png"] as? String ?? ""
                Envio.shared.add(o)
            }
        default: break
        }
    }

    private func obj(_ s: String) -> [String: Any]? {
        guard let d = s.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }
}

/// Serve os arquivos do site (HTML, leaflet, imagens) guardados no app, via topapp://.
final class AssetScheme: NSObject, WKURLSchemeHandler {
    func webView(_ w: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { task.didFailWithError(erro()); return }
        var rel = url.path
        if rel.hasPrefix("/") { rel.removeFirst() }
        if rel.isEmpty { rel = "teste-motorista/index.html" }
        let base = Bundle.main.resourceURL!.appendingPathComponent("web")
        let file = base.appendingPathComponent(rel)
        guard let data = try? Data(contentsOf: file) else { task.didFailWithError(erro()); return }
        let resp = URLResponse(url: url, mimeType: mime(rel), expectedContentLength: data.count, textEncodingName: nil)
        task.didReceive(resp); task.didReceive(data); task.didFinish()
    }
    func webView(_ w: WKWebView, stop task: WKURLSchemeTask) {}

    private func erro() -> NSError { NSError(domain: "top", code: 404) }
    private func mime(_ p: String) -> String {
        if p.hasSuffix(".html") { return "text/html" }
        if p.hasSuffix(".js") { return "text/javascript" }
        if p.hasSuffix(".css") { return "text/css" }
        if p.hasSuffix(".png") { return "image/png" }
        if p.hasSuffix(".jpg") || p.hasSuffix(".jpeg") { return "image/jpeg" }
        if p.hasSuffix(".webmanifest") { return "application/manifest+json" }
        return "application/octet-stream"
    }
}
