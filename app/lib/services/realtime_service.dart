import 'dart:async';
import 'dart:convert';

import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../models/user.dart';
import 'session_store.dart';

class ServiceRealtimeEvent {
  final String action;
  final String? serviceRequestId;
  final String? status;
  final String? city;

  const ServiceRealtimeEvent({
    required this.action,
    this.serviceRequestId,
    this.status,
    this.city,
  });

  factory ServiceRealtimeEvent.fromJson(Map<String, dynamic> json) {
    return ServiceRealtimeEvent(
      action: json['action']?.toString() ?? 'updated',
      serviceRequestId: json['service_request_id']?.toString(),
      status: json['status']?.toString(),
      city: json['city']?.toString(),
    );
  }
}

/// Conexão Pusher-compatible com Laravel Reverb.
class RealtimeService {
  RealtimeService._();
  static final RealtimeService instance = RealtimeService._();

  PusherChannelsClient? _client;
  final List<StreamSubscription<dynamic>> _subs = [];
  final _controller = StreamController<ServiceRealtimeEvent>.broadcast();

  String? _connectedUserId;
  String _connectedCitiesKey = '';
  Timer? _resyncDebounce;

  Stream<ServiceRealtimeEvent> get events => _controller.stream;

  /// Força as telas a recarregarem (após reconnect / resume).
  void requestResync() {
    _resyncDebounce?.cancel();
    _resyncDebounce = Timer(const Duration(milliseconds: 400), () {
      if (_controller.isClosed) return;
      _controller.add(const ServiceRealtimeEvent(action: 'resync'));
      debugPrint('[realtime] resync solicitado');
    });
  }

  Future<void> connect({bool force = false}) async {
    final token = SessionStore.instance.accessToken;
    final user = SessionStore.instance.currentUser;
    if (token == null || token.isEmpty || user == null) {
      await disconnect();
      return;
    }

    final citiesKey = _citySlugsFor(user).join(',');
    if (!force &&
        _connectedUserId == user.id &&
        _connectedCitiesKey == citiesKey &&
        _client != null) {
      return;
    }

    await disconnect();

    final key = ApiConfig.reverbKey;
    final host = ApiConfig.reverbHost;
    if (key.isEmpty || host.isEmpty) {
      debugPrint('[realtime] REVERB_APP_KEY/HOST não configurados — pulando.');
      return;
    }

    _connectedUserId = user.id;
    _connectedCitiesKey = citiesKey;

    try {
      final options = PusherChannelsOptions.fromHost(
        scheme: ApiConfig.reverbScheme,
        host: host,
        key: key,
        port: ApiConfig.reverbPort,
        shouldSupplyMetadataQueries: true,
        metadata: PusherChannelsOptionsMetadata.byDefault(),
      );

      // Detecta conexões meio-mortas rapidamente: sem atividade por 25s o
      // cliente envia ping; sem pong em 10s, reconecta.

      final client = PusherChannelsClient.websocket(
        options: options,
        activityDurationOverride: const Duration(seconds: 25),
        waitForPongDuration: const Duration(seconds: 10),
        connectionErrorHandler: (exception, trace, refresh) {
          debugPrint('[realtime] erro de conexão: $exception');
          refresh();
        },
      );
      _client = client;

      final authUri = Uri.parse(ApiConfig.broadcastAuthUrl);
      final authHeaders = <String, String>{
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };

      final channelNames = <String>['private-user.${user.id}'];
      if (user.type == AccountType.professional) {
        for (final slug in _citySlugsFor(user)) {
          channelNames.add('private-city.$slug');
        }
      }

      final channels = <PrivateChannel>[
        for (final name in channelNames)
          client.privateChannel(
            name,
            authorizationDelegate:
                EndpointAuthorizableChannelTokenAuthorizationDelegate
                    .forPrivateChannel(
              authorizationEndpoint: authUri,
              headers: authHeaders,
            ),
          ),
      ];

      for (final channel in channels) {
        _subs.add(
          channel.bind('service.updated').listen((event) {
            debugPrint(
              '[realtime] evento service.updated em ${channel.name}: ${event.data}',
            );
            _onChannelEvent(event);
          }),
        );
        _subs.add(
          channel.whenSubscriptionSucceeded().listen((_) {
            debugPrint('[realtime] inscrito em ${channel.name}');
            // Evita perder eventos disparados durante o reconnect.
            requestResync();
          }),
        );
        _subs.add(
          channel.bind('pusher:subscription_error').listen((event) {
            debugPrint(
              '[realtime] erro inscrição ${channel.name}: ${event.data}',
            );
          }),
        );
      }

      _subs.add(
        client.lifecycleStream.listen((state) {
          debugPrint('[realtime] lifecycle: $state');
        }),
      );

      _subs.add(
        client.onConnectionEstablished.listen((_) {
          for (final channel in channels) {
            channel.subscribe();
          }
          debugPrint(
            '[realtime] conectado user=${user.id} canais=$channelNames',
          );
        }),
      );

      await client.connect();
    } catch (e, st) {
      debugPrint('[realtime] falha ao conectar: $e\n$st');
      await disconnect();
    }
  }

  void _onChannelEvent(ChannelReadEvent event) {
    try {
      final raw = event.data;
      Map<String, dynamic> json;
      if (raw is Map<String, dynamic>) {
        json = raw;
      } else if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return;
        json = decoded;
      } else {
        return;
      }
      if (!_controller.isClosed) {
        _controller.add(ServiceRealtimeEvent.fromJson(json));
      }
    } catch (e) {
      debugPrint('[realtime] evento inválido: $e');
    }
  }

  Future<void> disconnect() async {
    _resyncDebounce?.cancel();
    _resyncDebounce = null;
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();

    final client = _client;
    _client = null;
    _connectedUserId = null;
    _connectedCitiesKey = '';
    if (client != null) {
      try {
        client.dispose();
      } catch (_) {}
    }
  }

  List<String> _citySlugsFor(AppUser user) {
    final cities = <String>{
      ...user.servingCities,
      if (user.city != null && user.city!.trim().isNotEmpty) user.city!.trim(),
    };
    return cities
        .map(_citySlug)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
  }

  /// Espelha `User::normalizeCityName` + hífen do backend.
  String? _citySlug(String city) {
    var value = city.trim();
    if (value.isEmpty) return null;
    value = _stripAccents(value);
    value = value.replaceAll(
      RegExp(r'[\s]*[\/,.\-–—][\s]*[A-Za-z]{2}$'),
      '',
    );
    value = value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (value.isEmpty) return null;
    return value.replaceAll(' ', '-');
  }

  String _stripAccents(String input) {
    const from = 'àáâãäåæçèéêëìíîïñòóôõöùúûüýÿÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝ';
    const to = 'aaaaaaaceeeeiiiinooooouuuuyyAAAAAAACEEEEIIIINOOOOOUUUUY';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final idx = from.indexOf(ch);
      buffer.write(idx >= 0 ? to[idx] : ch);
    }
    return buffer.toString();
  }
}
