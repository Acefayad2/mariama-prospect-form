import Capacitor

final class BridgeViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(ContactsPlugin())
        bridge?.registerPluginInstance(CalendarPlugin())
    }
}
