import 'dart:async';
import 'dart:io';

import 'package:multicast_dns/multicast_dns.dart';

import '../../domain/models/tv_device.dart';

/// Discovers CHiQ L32G5NW and other Android TVs on the local Wi-Fi network
/// advertising the `_androidtvremote2._tcp.local` mDNS/Bonjour service.
class MdnsDiscoveryService {
  const MdnsDiscoveryService();

  Future<List<TvDevice>> discover({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final discovered = <String, TvDevice>{};
    final client = MDnsClient(
      rawDatagramSocketFactory: (
        dynamic host,
        int port, {
        bool? reuseAddress,
        bool? reusePort,
        int? ttl,
      }) {
        return RawDatagramSocket.bind(
          host,
          port,
          reuseAddress: true,
          reusePort: !Platform.isAndroid,
          ttl: ttl ?? 1,
        );
      },
    );

    try {
      await client.start();

      final ptrStream = client
          .lookup<PtrResourceRecord>(
            ResourceRecordQuery.serverPointer(ChiqTvProfile.mdnsServiceType),
            timeout: timeout,
          )
          .timeout(timeout, onTimeout: (sink) => sink.close());

      await for (final PtrResourceRecord ptr in ptrStream) {
        final friendlyName = _extractFriendlyName(ptr.domainName);
        await for (final SrvResourceRecord srv in client
            .lookup<SrvResourceRecord>(
              ResourceRecordQuery.service(ptr.domainName),
              timeout: const Duration(seconds: 2),
            )
            .timeout(
              const Duration(seconds: 2),
              onTimeout: (sink) => sink.close(),
            )) {
          await for (final IPAddressResourceRecord ip in client
              .lookup<IPAddressResourceRecord>(
                ResourceRecordQuery.addressIPv4(srv.target),
                timeout: const Duration(seconds: 2),
              )
              .timeout(
                const Duration(seconds: 2),
                onTimeout: (sink) => sink.close(),
              )) {
            final host = ip.address.address;
            final device = TvDevice(
              id: host,
              name: friendlyName,
              host: host,
              port: srv.port > 0 ? srv.port : ChiqTvProfile.remotePort,
              pairingPort: ChiqTvProfile.pairingPort,
              model: friendlyName.toUpperCase().contains('CHIQ')
                  ? ChiqTvProfile.model
                  : 'Android TV',
            );
            discovered[host] = device;
          }
        }
      }
    } catch (_) {
      // Discovery can fail when multicast is restricted (e.g. simulator or
      // guest Wi-Fi). Manual IP entry always remains available.
    } finally {
      client.stop();
    }

    final list = discovered.values.toList();
    // Sort CHiQ / L32G5NW devices first.
    list.sort((a, b) {
      final aChiq = a.name.toUpperCase().contains('CHIQ') ||
          a.name.toUpperCase().contains('L32G5');
      final bChiq = b.name.toUpperCase().contains('CHIQ') ||
          b.name.toUpperCase().contains('L32G5');
      if (aChiq != bChiq) return aChiq ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  static String _extractFriendlyName(String domainName) {
    const suffix = '.${ChiqTvProfile.mdnsServiceType}';
    if (domainName.endsWith(suffix)) {
      return domainName.substring(0, domainName.length - suffix.length);
    }
    return domainName.split('.').first;
  }
}
