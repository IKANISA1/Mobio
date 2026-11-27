import Contacts
import ContactsUI
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, CNContactPickerDelegate {
  private var bioPayChannel: FlutterMethodChannel?
  private var phoneResult: FlutterResult?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MobioBioPay") else { return }
    let channel = FlutterMethodChannel(name: "mobio.utility/biopay", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(false); return }
      switch call.method {
      case "pickPhone": self.pickPhone(result)
      case "shareText":
        guard let text = (call.arguments as? [String: Any])?["text"] as? String,
              !text.isEmpty, text.utf16.count <= 1600, let presenter = self.presenter() else {
          result(false); return
        }
        let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
          popover.sourceView = presenter.view
          let bounds = presenter.view.bounds
          popover.sourceRect = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
          popover.permittedArrowDirections = []
        }
        presenter.present(controller, animated: true) { result(true) }
      default: result(FlutterMethodNotImplemented)
      }
    }
    bioPayChannel = channel
  }

  private func presenter() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard let scene = scenes.first(where: { $0.activationState == .foregroundActive && $0.windows.contains(where: { $0.isKeyWindow }) }),
          var controller = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return nil }
    while let presented = controller.presentedViewController { controller = presented }
    return controller.isBeingDismissed ? nil : controller
  }

  private func pickPhone(_ result: @escaping FlutterResult) {
    guard phoneResult == nil, let presenter = presenter() else {
      result(FlutterError(code: "CONTACT_UNAVAILABLE", message: nil, details: nil)); return
    }
    let controller = CNContactPickerViewController()
    controller.delegate = self
    controller.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    controller.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    controller.predicateForSelectionOfProperty = NSPredicate(format: "key == %@", CNContactPhoneNumbersKey)
    phoneResult = result
    presenter.present(controller, animated: true)
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    let result = phoneResult
    phoneResult = nil
    result?(nil)
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect property: CNContactProperty) {
    let result = phoneResult
    phoneResult = nil
    guard let phone = property.value as? CNPhoneNumber else { result?(nil); return }
    let contact = property.contact
    let names: [CNKeyDescriptor] = [CNContactGivenNameKey as NSString, CNContactFamilyNameKey as NSString]
    let name = contact.areKeysAvailable(names) ? ([contact.givenName, contact.familyName].joined(separator: " ")) : ""
    result?(["name": String(name.prefix(160)), "number": String(phone.stringValue.prefix(80))])
  }
}

// Use Flutter’s scene lifecycle without the retired invite or payment link handlers.
class MobioSceneDelegate: FlutterSceneDelegate {}
