import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// Ein Kind, wie es auf dem anderen Gerät erscheint.
class DuelPlayer {
  const DuelPlayer(this.name, this.avatar);

  final String name;
  final String avatar;

  static DuelPlayer _parse(Map<String, Object?> json) {
    String text(String key, int most, String fallback) {
      final v = json[key];
      return v is String && v.isNotEmpty && v.length <= most ? v : fallback;
    }

    return DuelPlayer(
        text('name', 40, 'Das andere Kind'), text('bild', 16, '🐾'));
  }
}

typedef DuelMessage = Map<String, Object?>;

/// Verbindung zum Gerät des anderen Kindes.
abstract class DuelLink {
  DuelPlayer get peer;

  /// Hat dieses Gerät das Spiel eröffnet?
  bool get host;

  /// Was beim Eröffnen festgelegt wurde, z. B. die Punktzahl.
  DuelMessage get setup;

  /// Endet, wenn die Verbindung weg ist. Nur einmal zu abonnieren.
  Stream<DuelMessage> get messages;

  void send(DuelMessage message);
  Future<void> close();
}

/// Direkte Verbindung im WLAN, ohne Internet und ohne Server.
class SocketLink implements DuelLink {
  SocketLink._(this._socket, this.host);

  static const _maxLength = 2000;

  final WebSocket _socket;
  final _messages = StreamController<DuelMessage>();
  final _hello = Completer<DuelMessage>();

  @override
  final bool host;
  @override
  late final DuelPlayer peer;
  @override
  late final DuelMessage setup;
  @override
  Stream<DuelMessage> get messages => _messages.stream;

  /// Beide stellen sich vor, danach ist die Verbindung bereit.
  static Future<SocketLink> _open(
    WebSocket socket,
    DuelPlayer me, {
    required bool host,
    DuelMessage setup = const {},
  }) async {
    final link = SocketLink._(socket, host);
    // Bleibt das andere Gerät stumm, gilt die Verbindung als weg.
    socket
      ..pingInterval = const Duration(seconds: 4)
      ..listen(link._onData, onDone: link._onDone, onError: (_) {});
    link.send({'name': me.name, 'bild': me.avatar, 'spiel': setup});
    try {
      final hello =
          await link._hello.future.timeout(const Duration(seconds: 5));
      link.peer = DuelPlayer._parse(hello);
      final theirs = hello['spiel'];
      link.setup =
          host ? setup : (theirs is Map<String, Object?> ? theirs : const {});
      return link;
    } catch (_) {
      unawaited(link.close());
      rethrow;
    }
  }

  void _onData(Object? data) {
    if (data is! String || data.length > _maxLength) return;
    final Object? json;
    try {
      json = jsonDecode(data);
    } on FormatException {
      return;
    }
    if (json is! DuelMessage) return;
    if (!_hello.isCompleted) {
      _hello.complete(json);
    } else if (!_messages.isClosed) {
      _messages.add(json);
    }
  }

  void _onDone() {
    if (!_hello.isCompleted) {
      _hello.completeError(const SocketException('Verbindung beendet'));
    }
    _messages.close();
  }

  @override
  void send(DuelMessage message) {
    if (_socket.readyState == WebSocket.open) _socket.add(jsonEncode(message));
  }

  @override
  Future<void> close() async {
    try {
      await _socket.close().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Schon weg.
    }
  }
}

/// Der Inhalt des QR-Codes: wo das Spiel wartet und das Geheimnis, ohne das
/// niemand sonst im WLAN mitspielen kann.
class DuelInvite {
  const DuelInvite(this.game, this.port, this.token, this.addresses);

  static const _prefix = 'LERNDUELL1';

  final String game;
  final int port;
  final String token;
  final List<String> addresses;

  String get code =>
      [_prefix, game, port, token, addresses.join(',')].join(':');

  static DuelInvite? parse(String code) {
    final parts = code.split(':');
    if (code.length > 300 || parts.length != 5 || parts[0] != _prefix) {
      return null;
    }
    final port = int.tryParse(parts[2]);
    final addresses = parts[4].split(',');
    if (port == null || port < 1 || port > 65535) return null;
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(parts[3])) return null;
    if (addresses.length > _maxAddresses) return null;
    // Nur Geräte im eigenen Netz, nichts im Internet.
    if (!addresses.every(isLocalAddress)) return null;
    return DuelInvite(parts[1], port, parts[3], addresses);
  }

  static const _maxAddresses = 4;
}

/// Eine Adresse, wie sie nur in Heimnetzen und Hotspots vorkommt?
bool isLocalAddress(String address) {
  final ip = InternetAddress.tryParse(address);
  if (ip == null || ip.type != InternetAddressType.IPv4) return false;
  final [a, b, _, _] = ip.rawAddress;
  return a == 10 ||
      a == 127 ||
      a == 172 && b >= 16 && b < 32 ||
      a == 192 && b == 168;
}

/// Wartet auf das andere Kind.
class DuelHost {
  DuelHost._(this._server, this.invite, this._me, this._setup) {
    _server.listen(_onRequest, onError: (_) {});
  }

  final HttpServer _server;
  final DuelInvite invite;
  final DuelPlayer _me;
  final DuelMessage _setup;
  final _guest = Completer<DuelLink>();
  bool _closed = false;

  /// Das erste Kind, das den Code gescannt hat.
  Future<DuelLink> get guest => _guest.future;

  /// Null, wenn das Gerät in keinem WLAN ist.
  static Future<DuelHost?> open(
    String game,
    DuelPlayer me, {
    DuelMessage setup = const {},
    @visibleForTesting List<String>? addresses,
  }) async {
    try {
      final own = addresses ?? await _ownAddresses();
      if (own.isEmpty) return null;
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      final random = Random.secure();
      final token = [
        for (var i = 0; i < 16; i++)
          random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join();
      return DuelHost._(
          server, DuelInvite(game, server.port, token, own), me, setup);
    } on SocketException {
      return null;
    }
  }

  static Future<List<String>> _ownAddresses() async {
    final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
    // Das WLAN zuerst, danach der eigene Hotspot; Mobilfunk und VPN nie.
    int rank(NetworkInterface i) => i.name == 'en0' || i.name == 'wlan0'
        ? 0
        : i.name.startsWith('pdp_ip') ||
                i.name.startsWith('rmnet') ||
                i.name.startsWith('utun') ||
                i.name.startsWith('tun')
            ? 9
            : 1;
    final use = all.where((i) => rank(i) < 9).toList()
      ..sort((a, b) => rank(a) - rank(b));
    return [
      for (final i in use)
        for (final a in i.addresses)
          if (!a.isLoopback && isLocalAddress(a.address)) a.address,
    ].take(DuelInvite._maxAddresses).toList();
  }

  Future<void> _onRequest(HttpRequest request) async {
    if (request.uri.path != '/${invite.token}' ||
        _guest.isCompleted ||
        !WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    try {
      final socket = await WebSocketTransformer.upgrade(request,
          compression: CompressionOptions.compressionOff);
      final link =
          await SocketLink._open(socket, _me, host: true, setup: _setup);
      if (_guest.isCompleted || _closed) {
        await link.close();
        return;
      }
      _guest.complete(link);
      await close();
    } catch (e) {
      debugPrint('Mitspieler kam nicht zustande: $e');
    }
  }

  /// Nimmt niemanden mehr an; eine bestehende Verbindung bleibt.
  Future<void> close() async {
    _closed = true;
    await _server.close();
  }
}

/// Verbindet mit dem Gerät, dessen Code gescannt wurde. Versucht es eine
/// Weile, denn beim ersten Mal fragt iOS noch nach der Erlaubnis für das
/// lokale Netzwerk. Null, wenn es nicht klappt oder [cancelled] gilt.
Future<DuelLink?> joinDuel(
  DuelInvite invite,
  DuelPlayer me, {
  bool Function()? cancelled,
  Duration patience = const Duration(seconds: 30),
}) async {
  final watch = Stopwatch()..start();
  bool stop() => (cancelled?.call() ?? false) || watch.elapsed > patience;
  while (!stop()) {
    for (final address in invite.addresses) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 3);
      try {
        final socket = await WebSocket.connect(
          'ws://$address:${invite.port}/${invite.token}',
          compression: CompressionOptions.compressionOff,
          customClient: client,
        ).timeout(const Duration(seconds: 4));
        final link = await SocketLink._open(socket, me, host: false);
        if (!(cancelled?.call() ?? false)) return link;
        await link.close();
        return null;
      } catch (e) {
        debugPrint('Verbindungsversuch: $e');
        client.close(force: true);
      }
      if (stop()) return null;
    }
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }
  return null;
}
