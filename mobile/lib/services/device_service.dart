import 'package:flutter/foundation.dart';

/// The glasses link, as far as this phone can know it today.
///
/// Real Bluetooth pairing needs the glasses firmware protocol, which does not
/// exist yet, so nothing here ever claims a real connection. The only way to
/// get a "connected" state is the explicit demo mode below, which is off by
/// default and is always labeled as a simulation. No battery value is invented:
/// [batteryPercent] stays null until real hardware reports one.
class GlassesDevice {
  final String name;
  final int? batteryPercent;
  final bool connected;

  /// True only while the labeled demo mode is on. Never a real device.
  final bool simulated;

  const GlassesDevice({
    this.name = 'VisionMate Glasses',
    this.batteryPercent,
    this.connected = false,
    this.simulated = false,
  });
}

class DeviceService extends ChangeNotifier {
  DeviceService({GlassesDevice initial = const GlassesDevice()}) : _device = initial;

  GlassesDevice _device;

  GlassesDevice get device => _device;
  bool get demoMode => _device.simulated;

  /// Turns the labeled simulation on or off. Off by default.
  void setDemoMode(bool on) {
    _device = on
        ? const GlassesDevice(connected: true, simulated: true)
        : const GlassesDevice();
    notifyListeners();
  }
}
