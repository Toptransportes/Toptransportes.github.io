import Foundation
import CoreLocation

/// GPS nativo do iOS. Equivale ao serviço Corrida.java do Android:
/// conta com a tela apagada ou outro app na frente (Always + background updates).
final class Localizacao: NSObject, CLLocationManagerDelegate {
    static let shared = Localizacao()
    private let mgr = CLLocationManager()

    /// Última posição conhecida (pra mostrar no mapa e liberar o "Iniciar").
    private(set) var ultima: CLLocation?
    /// Chamado a cada posição, durante a corrida.
    var aoAndar: ((Double, Double, Double, Int64, Double?) -> Void)?

    override init() {
        super.init()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        mgr.activityType = .automotiveNavigation
        mgr.distanceFilter = kCLDistanceFilterNone
        mgr.pausesLocationUpdatesAutomatically = false
    }

    var autorizado: Bool {
        let s = mgr.authorizationStatus
        return s == .authorizedAlways || s == .authorizedWhenInUse
    }
    var sempre: Bool { mgr.authorizationStatus == .authorizedAlways }

    func pedirPermissao() {
        if mgr.authorizationStatus == .notDetermined {
            mgr.requestWhenInUseAuthorization()
        } else if mgr.authorizationStatus == .authorizedWhenInUse {
            mgr.requestAlwaysAuthorization()
        }
    }

    /// Foreground: atualiza o mapa mesmo fora de corrida.
    func ligarLeve() {
        mgr.startUpdatingLocation()
    }

    /// Corrida: libera contagem com a tela apagada / outro app na frente.
    func ligarCorrida() {
        if mgr.authorizationStatus == .authorizedWhenInUse { mgr.requestAlwaysAuthorization() }
        if mgr.authorizationStatus == .authorizedAlways {
            mgr.allowsBackgroundLocationUpdates = true
            mgr.showsBackgroundLocationIndicator = true
        }
        mgr.startUpdatingLocation()
    }

    func pararCorrida() {
        mgr.allowsBackgroundLocationUpdates = false
        // segue em modo leve pro mapa continuar enquanto o app estiver aberto
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        ultima = l
        let now = Int64(l.timestamp.timeIntervalSince1970 * 1000)
        let acc = l.horizontalAccuracy > 0 ? l.horizontalAccuracy : 30
        let vel: Double? = l.speed >= 0 ? l.speed : nil
        aoAndar?(l.coordinate.latitude, l.coordinate.longitude, acc, now, vel)
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if autorizado { mgr.startUpdatingLocation() }
    }
}
