import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../models/service_request.dart';
import '../services/api_exception.dart';
import '../services/realtime_service.dart';
import '../services/service_request_service.dart';
import '../services/session_store.dart';

/// Estado compartilhado das solicitações do cliente (Módulo 1).
class ClientRequestsStore extends ChangeNotifier {
  ClientRequestsStore._() {
    _realtimeSub = RealtimeService.instance.events.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        unawaited(load(silent: true));
      });
    });
    // Rede de segurança caso o websocket caia sem o app perceber.
    _safetyRefresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (SessionStore.instance.currentUser == null) return;
      unawaited(load(silent: true));
    });
  }
  static final ClientRequestsStore instance = ClientRequestsStore._();

  final _service = ServiceRequestService.instance;
  StreamSubscription<ServiceRealtimeEvent>? _realtimeSub; // ignore: unused_field
  Timer? _debounce;
  Timer? _safetyRefresh; // ignore: unused_field

  List<ServiceRequest> requests = [];
  bool loading = false;
  String? error;

  int get pendingCount =>
      requests.where((r) => r.status == ServiceStatus.pending).length;

  int get inProgressCount =>
      requests.where((r) => r.status == ServiceStatus.inProgress).length;

  int get completedCount =>
      requests.where((r) => r.status == ServiceStatus.completed).length;

  int get totalCount => requests.length;

  Future<void>? _inFlight;

  void _safeNotify() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) notifyListeners();
    });
  }

  Future<void> load({bool silent = false}) {
    return _inFlight ??= _doLoad(silent: silent).whenComplete(() => _inFlight = null);
  }

  Future<void> _doLoad({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      _safeNotify();
    }
    try {
      requests = await _service.list();
      error = null;
    } on ApiException catch (e) {
      if (!silent) error = e.displayMessage;
    } catch (_) {
      if (!silent) error = 'Não foi possível carregar os serviços.';
    } finally {
      loading = false;
      _safeNotify();
    }
  }

  void clear() {
    requests = [];
    error = null;
    loading = false;
    _safeNotify();
  }

  Future<ServiceRequest> create(CreateServiceRequestInput input) async {
    final created = await _service.create(input);
    requests = [created, ...requests];
    _safeNotify();
    return created;
  }

  Future<ServiceRequest> update(
    String id,
    CreateServiceRequestInput input,
  ) async {
    final updated = await _service.update(id, input);
    final index = requests.indexWhere((r) => r.id == updated.id);
    if (index >= 0) {
      final next = [...requests];
      next[index] = updated;
      requests = next;
    } else {
      requests = [updated, ...requests];
    }
    _safeNotify();
    return updated;
  }
}
