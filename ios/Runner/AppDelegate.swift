import CoreMotion
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var gyroStreamHandler: BackdropGyroStreamHandler?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)
    if let registrar = registry.registrar(forPlugin: "OriginAppleRecharge") {
      AppleRechargePlugin.register(with: registrar)
    }
    if let gyroRegistrar = registry.registrar(forPlugin: "OriginBackdropGyro") {
      let handler = BackdropGyroStreamHandler()
      gyroStreamHandler = handler
      let channel = FlutterEventChannel(
        name: "origin_club/backdrop_gyro",
        binaryMessenger: gyroRegistrar.messenger()
      )
      channel.setStreamHandler(handler)
    }
  }
}

private final class BackdropGyroStreamHandler: NSObject, FlutterStreamHandler {
  private let motionManager = CMMotionManager()
  private var eventSink: FlutterEventSink?
  private var hasBaseline = false
  private var baselinePitch: Double = 0.0
  private var baselineRoll: Double = 0.0
  private var smoothedTiltX: Double = 0.0
  private var smoothedTiltY: Double = 0.0
  private var smoothedRateX: Double = 0.0
  private var smoothedRateY: Double = 0.0

  private static let maxTiltRad: Double = 0.55

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    eventSink = events
    guard motionManager.isDeviceMotionAvailable else {
      return nil
    }
    resetState()
    motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
    motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
      guard let self, let motion, let sink = self.eventSink else { return }
      let pitch = motion.attitude.pitch
      let roll = motion.attitude.roll

      if !self.hasBaseline {
        self.baselinePitch = pitch
        self.baselineRoll = roll
        self.hasBaseline = true
        return
      }

      self.baselinePitch += (pitch - self.baselinePitch) * 0.015
      self.baselineRoll += (roll - self.baselineRoll) * 0.015

      let relRoll = max(-1.0, min(1.0, (roll - self.baselineRoll) / Self.maxTiltRad))
      let relPitch = max(-1.0, min(1.0, (pitch - self.baselinePitch) / Self.maxTiltRad))

      self.smoothedTiltX += (relRoll - self.smoothedTiltX) * 0.22
      self.smoothedTiltY += (relPitch - self.smoothedTiltY) * 0.22

      let wx = max(-6.0, min(6.0, motion.rotationRate.x))
      let wy = max(-6.0, min(6.0, motion.rotationRate.y))
      self.smoothedRateX += (wy - self.smoothedRateX) * 0.35
      self.smoothedRateY += (wx - self.smoothedRateY) * 0.35

      let payload: [Double] = [
        max(-1.0, min(1.0, self.smoothedTiltX)),
        max(-1.0, min(1.0, self.smoothedTiltY)),
        max(-1.0, min(1.0, self.smoothedRateX / 2.6)),
        max(-1.0, min(1.0, self.smoothedRateY / 2.6)),
      ]
      self.smoothedRateX *= 0.84
      self.smoothedRateY *= 0.84
      sink(payload)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  private func stop() {
    if motionManager.isDeviceMotionActive {
      motionManager.stopDeviceMotionUpdates()
    }
    eventSink = nil
  }

  private func resetState() {
    hasBaseline = false
    baselinePitch = 0.0
    baselineRoll = 0.0
    smoothedTiltX = 0.0
    smoothedTiltY = 0.0
    smoothedRateX = 0.0
    smoothedRateY = 0.0
  }
}
