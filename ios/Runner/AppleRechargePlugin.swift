import Flutter
import StoreKit

enum AppleRechargePlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "origin.apple_recharge", binaryMessenger: registrar.messenger())
    guard #available(iOS 15.0, *) else {
      channel.setMethodCallHandler { _, result in
        result(FlutterError(
          code: "unsupported", message: "App Store 充值需要 iOS 15 或更新版本", details: nil))
      }
      return
    }
    let bridge = StoreKitRechargeBridge(channel: channel)
    channel.setMethodCallHandler(bridge.handle)
  }
}

@available(iOS 15.0, *)
private final class StoreKitRechargeBridge {
  private var updates: Task<Void, Never>?
  private var purchasedTransactions: [UInt64: Transaction] = [:]

  init(channel: FlutterMethodChannel) {
    updates = Task { @MainActor in
      for await update in Transaction.updates {
        if Self.receipt(update) != nil {
          channel.invokeMethod("transactionUpdated", arguments: nil)
        }
      }
    }
  }

  deinit {
    updates?.cancel()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    Task { @MainActor in
      do {
        let arguments = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "product":
          let product = try await productForSale(arguments)
          result(product.displayPrice)
        case "purchase":
          guard let token = (arguments["appAccountToken"] as? String).flatMap(UUID.init(uuidString:)) else {
            throw StoreError.invalidRequest
          }
          let product = try await productForSale(arguments)
          switch try await product.purchase(options: [.appAccountToken(token)]) {
          case .success(let verification):
            guard case .verified(let transaction) = verification,
              let receipt = Self.receipt(verification)
            else {
              throw StoreError.unverified
            }
            purchasedTransactions[transaction.id] = transaction
            result(["status": "purchased", "receipt": receipt])
          case .pending:
            result(["status": "pending"])
          case .userCancelled:
            result(["status": "cancelled"])
          @unknown default:
            throw StoreError.unavailable
          }
        case "unfinished":
          var receipts: [[String: String]] = []
          for await verification in Transaction.unfinished {
            if let receipt = Self.receipt(verification) {
              receipts.append(receipt)
            }
          }
          result(receipts)
        case "finish":
          guard let id = (arguments["transactionId"] as? String).flatMap(UInt64.init) else {
            throw StoreError.invalidRequest
          }
          if let transaction = purchasedTransactions.removeValue(forKey: id) {
            await transaction.finish()
          } else {
            for await verification in Transaction.unfinished {
              if case .verified(let transaction) = verification, transaction.id == id {
                await transaction.finish()
                break
              }
            }
          }
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch let error as StoreError {
        result(FlutterError(code: error.rawValue, message: error.message, details: nil))
      } catch {
        result(FlutterError(
          code: "storekit", message: "App Store 暂时无法处理充值，请稍后重试", details: nil))
      }
    }
  }

  @MainActor
  private func productForSale(_ arguments: [String: Any]) async throws -> Product {
    guard let id = arguments["productId"] as? String, !id.isEmpty else {
      throw StoreError.invalidRequest
    }
    guard AppStore.canMakePayments else { throw StoreError.restricted }
    let products = try await Product.products(for: [id])
    guard let product = products.first(where: { $0.id == id }),
      product.type == .consumable
    else { throw StoreError.unavailable }
    guard await Storefront.current?.countryCode == "CHN",
      product.priceFormatStyle.currencyCode == "CNY",
      product.price == Decimal(6)
    else { throw StoreError.priceChanged }
    return product
  }

  private static func receipt(_ verification: VerificationResult<Transaction>) -> [String: String]? {
    guard case .verified(let transaction) = verification,
      transaction.productType == .consumable,
      transaction.appAccountToken != nil
    else { return nil }
    return ["transactionId": String(transaction.id), "signedTransaction": verification.jwsRepresentation]
  }

  private enum StoreError: String, Error {
    case invalidRequest, restricted, unavailable, priceChanged, unverified

    var message: String {
      switch self {
      case .invalidRequest: return "App Store 充值请求无效，请重新打开充值页面"
      case .restricted: return "当前设备无法进行 App Store 内购"
      case .unavailable: return "App Store 充值商品暂不可用"
      case .priceChanged: return "6 元充值档仅适用于价格匹配的中国大陆 App Store"
      case .unverified: return "App Store 交易暂未验证，请稍后重试"
      }
    }
  }
}
