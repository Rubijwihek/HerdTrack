import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Parsed LoRa -> ESP32-32U -> BLE telemetry frame:
/// `ID=VACA01;FIX=1;LAT=20.938412;LON=-89.615234;SAT=7;RSSI=-65;SNR=11.0`
class BleTelemetryPacket {
  const BleTelemetryPacket({
    required this.collarId,
    required this.hasFix,
    required this.lat,
    required this.lng,
    required this.satellites,
    required this.receivedAt,
    required this.raw,
    this.rssi,
    this.snr,
  });

  final String collarId;
  final bool hasFix;
  final double lat;
  final double lng;
  final int satellites;
  final int? rssi;
  final double? snr;
  final DateTime receivedAt;
  final String raw;

  bool get hasValidCoordinates => hasFix && (lat.abs() > 0.0001 || lng.abs() > 0.0001);

  static BleTelemetryPacket? parse(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;

    final fields = <String, String>{};
    for (final part in trimmed.split(';')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().toUpperCase();
      final val = part.substring(idx + 1).trim();
      fields[key] = val;
    }

    final id = fields['ID'];
    final lat = double.tryParse(fields['LAT'] ?? '');
    final lon = double.tryParse(fields['LON'] ?? '');
    if (id == null || lat == null || lon == null) return null;

    final fix = (fields['FIX'] ?? '0') == '1';
    final sat = int.tryParse(fields['SAT'] ?? '0') ?? 0;
    final rssi = double.tryParse(fields['RSSI'] ?? '')?.round();
    final snr = double.tryParse(fields['SNR'] ?? '');

    return BleTelemetryPacket(
      collarId: id,
      hasFix: fix,
      lat: lat,
      lng: lon,
      satellites: sat,
      rssi: rssi,
      snr: snr,
      receivedAt: DateTime.now(),
      raw: trimmed,
    );
  }
}

enum BleLinkState { disconnected, scanning, connecting, connected, error }

/// Connects to the ESP32-32U receiver ("HerdTrack-Base") over Nordic UART
/// Service (NUS) and streams live telemetry packets to [HerdStore].
class BleTelemetryService extends ChangeNotifier {
  static const targetDeviceName = 'HerdTrack-Base';
  static final Guid serviceGuid = Guid('6e400001-b5a3-f393-e0a9-e50e24dcca9e');
  static final Guid txCharGuid = Guid('6e400003-b5a3-f393-e0a9-e50e24dcca9e');

  void Function(BleTelemetryPacket packet)? onPacket;

  BleLinkState _state = BleLinkState.disconnected;
  String _statusMessage = 'Sin conectar a la estación base';
  String? _deviceName;
  BleTelemetryPacket? _lastPacket;
  int _packetCount = 0;

  BluetoothDevice? _device;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;
  final StringBuffer _rxBuffer = StringBuffer();

  BleLinkState get state => _state;
  bool get isConnected => _state == BleLinkState.connected;
  bool get isBusy => _state == BleLinkState.scanning || _state == BleLinkState.connecting;
  String get statusMessage => _statusMessage;
  String? get deviceName => _deviceName;
  BleTelemetryPacket? get lastPacket => _lastPacket;
  int get packetCount => _packetCount;

  Future<void> connect() async {
    if (isBusy || isConnected) return;

    try {
      final okPermissions = await _ensurePermissions();
      if (!okPermissions) {
        _setError('Activa los permisos de Bluetooth y Ubicación para conectar.');
        return;
      }

      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        if (!kIsWeb && Platform.isAndroid) {
          try {
            await FlutterBluePlus.turnOn();
          } catch (_) {}
        }
        final after = await FlutterBluePlus.adapterState.first;
        if (after != BluetoothAdapterState.on) {
          _setError('Enciende el Bluetooth en tu celular.');
          return;
        }
      }

      _state = BleLinkState.scanning;
      _statusMessage = 'Buscando $targetDeviceName...';
      notifyListeners();

      final found = Completer<BluetoothDevice?>();

      await _scanSub?.cancel();
      _scanSub = FlutterBluePlus.onScanResults.listen((results) {
        if (found.isCompleted) return;
        for (final r in results) {
          final advName = r.advertisementData.advName.trim();
          final platName = r.device.platformName.trim();
          final hasNus = r.advertisementData.serviceUuids.contains(serviceGuid);
          if (advName == targetDeviceName || platName == targetDeviceName || hasNus) {
            found.complete(r.device);
            return;
          }
        }
      });

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

      final device = await found.future.timeout(
        const Duration(seconds: 11),
        onTimeout: () => null,
      );

      await FlutterBluePlus.stopScan();
      await _scanSub?.cancel();
      _scanSub = null;

      if (device == null) {
        _setError('No se encontró $targetDeviceName. Verifica que el ESP32 esté encendido.');
        return;
      }

      await _connectToDevice(device);
    } catch (e) {
      _setError('Error BLE: $e');
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    _state = BleLinkState.connecting;
    _statusMessage = 'Conectando a ${device.platformName.isNotEmpty ? device.platformName : targetDeviceName}...';
    notifyListeners();

    _device = device;
    await _connSub?.cancel();
    _connSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected && _state == BleLinkState.connected) {
        _cleanupStreams();
        _state = BleLinkState.disconnected;
        _statusMessage = 'Estación base desconectada';
        notifyListeners();
      }
    });

    await device.connect(autoConnect: false, timeout: const Duration(seconds: 12));

    if (!kIsWeb && Platform.isAndroid) {
      try {
        await device.requestMtu(128);
      } catch (_) {}
    }

    final services = await device.discoverServices();
    BluetoothCharacteristic? txChar;
    for (final s in services) {
      if (s.uuid == serviceGuid) {
        for (final c in s.characteristics) {
          if (c.uuid == txCharGuid) {
            txChar = c;
            break;
          }
        }
      }
    }

    if (txChar == null) {
      await disconnect();
      _setError('El dispositivo no tiene el servicio Nordic UART.');
      return;
    }

    _rxBuffer.clear();
    await _notifySub?.cancel();
    _notifySub = txChar.onValueReceived.listen(_onBytesReceived);
    await txChar.setNotifyValue(true);

    _deviceName = device.platformName.isNotEmpty ? device.platformName : targetDeviceName;
    _state = BleLinkState.connected;
    _statusMessage = 'Conectado a $_deviceName';
    notifyListeners();
  }

  void _onBytesReceived(List<int> bytes) {
    if (bytes.isEmpty) return;
    final chunk = utf8.decode(bytes, allowMalformed: true);
    _rxBuffer.write(chunk);

    final content = _rxBuffer.toString();
    if (content.contains('\n')) {
      final lines = content.split('\n');
      _rxBuffer.clear();
      _rxBuffer.write(lines.last);
      for (var i = 0; i < lines.length - 1; i++) {
        _handleLine(lines[i]);
      }
    } else if (content.startsWith('ID=') && content.contains('LON=')) {
      // Fallback if a full frame arrived without trailing newline
      _rxBuffer.clear();
      _handleLine(content);
    } else if (_rxBuffer.length > 512) {
      _rxBuffer.clear();
    }
  }

  void _handleLine(String line) {
    final packet = BleTelemetryPacket.parse(line);
    if (packet == null) return;
    _lastPacket = packet;
    _packetCount++;
    _statusMessage = packet.hasValidCoordinates
        ? 'GPS real · ${packet.satellites} sat · ${packet.rssi ?? '--'} dBm'
        : 'Enlace LoRa OK (sin fix GPS) · ${packet.rssi ?? '--'} dBm';
    onPacket?.call(packet);
    notifyListeners();
  }

  Future<bool> _ensurePermissions() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? false;
    final connOk = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
    final locOk = statuses[Permission.locationWhenInUse]?.isGranted ?? false;
    // On Android 12+ scan+connect suffice; on Android <=11 location suffices.
    return (scanOk && connOk) || locOk;
  }

  Future<void> disconnect() async {
    await _cleanupStreams();
    final d = _device;
    _device = null;
    if (d != null) {
      try {
        await d.disconnect();
      } catch (_) {}
    }
    _state = BleLinkState.disconnected;
    _statusMessage = 'Desconectado';
    notifyListeners();
  }

  Future<void> _cleanupStreams() async {
    await _scanSub?.cancel();
    _scanSub = null;
    await _notifySub?.cancel();
    _notifySub = null;
    await _connSub?.cancel();
    _connSub = null;
  }

  void _setError(String message) {
    _state = BleLinkState.error;
    _statusMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _cleanupStreams();
    _device?.disconnect();
    super.dispose();
  }
}
