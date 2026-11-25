import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/realtime_service.dart';

/// Escuta eventos do Reverb e chama [onRealtimeReload] (ex.: recarregar lista).
mixin RealtimeReloadMixin<T extends StatefulWidget> on State<T> {
  StreamSubscription<ServiceRealtimeEvent>? _realtimeSub;
  Timer? _debounce;
  Timer? _safetyRefresh;

  /// Rede de segurança: recarrega periodicamente caso o websocket tenha caído
  /// sem o app perceber (evento perdido entre queda e reconexão).
  static const _safetyInterval = Duration(seconds: 30);

  /// Override para recarregar dados sem spinner agressivo.
  Future<void> onRealtimeReload(ServiceRealtimeEvent event);

  @override
  void initState() {
    super.initState();
    _realtimeSub = RealtimeService.instance.events.listen((event) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        unawaited(onRealtimeReload(event));
      });
    });
    _safetyRefresh = Timer.periodic(_safetyInterval, (_) {
      if (!mounted) return;
      unawaited(onRealtimeReload(const ServiceRealtimeEvent(action: 'resync')));
    });
  }

  @override
  void dispose() {
    _safetyRefresh?.cancel();
    _debounce?.cancel();
    _realtimeSub?.cancel();
    super.dispose();
  }
}
