import 'dart:io';

import 'package:ein_mal_eins/duell/duel_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mia = DuelPlayer('Mia', '🦊'), ben = DuelPlayer('Ben', '🐼');

  Future<DuelHost> open() async => (await DuelHost.open('puck', mia,
      setup: {'punkte': 5}, addresses: ['127.0.0.1']))!;

  test('zwei Geräte finden sich und tauschen Nachrichten aus', () async {
    final host = await open();
    final invite = DuelInvite.parse(host.invite.code)!;
    expect(invite.game, 'puck');
    final guest = (await joinDuel(invite, ben))!;
    final link = await host.guest;
    expect(link.peer.name, 'Ben');
    expect(guest.peer.name, 'Mia');
    expect(guest.peer.avatar, '🦊');
    expect((link.host, guest.host), (true, false));
    expect(guest.setup, {'punkte': 5});

    // Auch was vor dem Zuhören ankommt, geht nicht verloren.
    link.send({'a': 1});
    link.send({'a': 2});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await guest.messages.take(2).toList(), [
      {'a': 1},
      {'a': 2},
    ]);

    // Geht einer, merkt es der andere.
    final end = link.messages.toList();
    await guest.close();
    expect(await end, isEmpty);
  });

  test('ohne den richtigen Code kommt niemand hinein', () async {
    final host = await open();
    final wrong = DuelInvite('puck', host.invite.port, '0' * 32, ['127.0.0.1']);
    expect(
        await joinDuel(wrong, ben, patience: const Duration(milliseconds: 100)),
        isNull);
    // Das richtige Kind kommt danach trotzdem noch herein.
    final guest = await joinDuel(host.invite, ben);
    expect(guest, isNotNull);
    // Ein drittes nicht mehr.
    expect(
        await joinDuel(host.invite, ben,
            patience: const Duration(milliseconds: 100)),
        isNull);
    await guest!.close();
  });

  test('fremde Codes werden abgelehnt', () {
    final token = 'a' * 32;
    expect(
        DuelInvite.parse('LERNDUELL1:puck:80:$token:192.168.1.5'), isNotNull);
    for (final code in [
      '',
      'https://example.com',
      'LERNDUELL1:puck:80:$token:8.8.8.8',
      'LERNDUELL1:puck:80:$token:example.com',
      'LERNDUELL1:puck:99999:$token:192.168.1.5',
      'LERNDUELL1:puck:80:kurz:192.168.1.5',
    ]) {
      expect(DuelInvite.parse(code), isNull, reason: code);
    }
  });

  test('eigene Adressen sind nur lokale', () async {
    final host = await DuelHost.open('puck', mia);
    for (final a in host?.invite.addresses ?? const <String>[]) {
      expect(isLocalAddress(a), isTrue);
      expect(InternetAddress(a).isLoopback, isFalse);
    }
    await host?.close();
  });
}
