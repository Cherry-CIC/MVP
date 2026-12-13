import 'dart:async';

import 'package:cherry_mvp/core/services/push_notification_service.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_page.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_reminder_dialog.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_timer_bubble.dart';
import 'package:cherry_mvp/features/orders/widgets/ready_to_collect_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Checks on entry and foregrounding. If another screen is open, wait until
/// the buyer returns before presenting a modal over their home screen.
class DeliveryReminderHost extends StatefulWidget {
  const DeliveryReminderHost({
    super.key,
    required this.userId,
    required this.builder,
    this.openLink,
    this.now = DateTime.now,
  });

  final String userId;
  final DateTime Function() now;
  final Future<bool> Function(Uri)? openLink;
  final Widget Function(BuildContext context, Widget? timer) builder;

  static void setHomeSelected(BuildContext context, bool isSelected) {
    context.findAncestorStateOfType<_DeliveryReminderHostState>()?._setHomeSelected(isSelected);
  }

  static void retryPending(BuildContext context) => setHomeSelected(context, true);

  @override
  State<DeliveryReminderHost> createState() => _DeliveryReminderHostState();
}

class _DeliveryReminderHostState extends State<DeliveryReminderHost> with WidgetsBindingObserver {
  List<OrderSummary> _eligible = [];
  Set<String> _dismissed = {};
  final Set<String> _resolved = {};
  late final StreamSubscription<String> _resolutionSubscription;
  StreamSubscription<dynamic>? _pushSubscription;
  late final Timer _refreshTimer;

  String get _preferenceKey => 'deliveryReminder.${widget.userId}';

  bool _homeSelected = true;
  bool _pending = true;
  bool _fetching = false;
  bool _queuedWhileFetching = false;
  int _generation = 0;
  DialogRoute<Object>? _dialog;
  OrderSummary? _shownOrder;

  bool get _canPresent => _homeSelected && ModalRoute.of(context)?.isCurrent == true;

  String _dismissalId(OrderSummary order, [DateTime? at]) {
    final reference = at ?? widget.now();
    return order.canShowCollectionReminder
        ? 'collection:${order.id}:${order.collectionDeadline!.isAfter(reference) ? 'ready' : 'expired'}'
        : order.id;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resolutionSubscription = context.read<OrdersViewModel>().resolvedOrders.listen((id) {
      if (mounted) setState(() => _resolved.add(id));
    });
    PushNotificationService? pushService;
    try {
      pushService = context.read<PushNotificationService?>();
    } on ProviderNotFoundException {
      pushService = null;
    }
    _pushSubscription = pushService?.foregroundMessages.listen((_) {
      if (!mounted) return;
      _pending = true;
      if (_canPresent || _dialog?.isCurrent == true) {
        _pending = false;
        _check(++_generation);
      }
    });
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (_canPresent || _dialog?.isCurrent == true)) {
        _check(++_generation);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_homeSelected && ModalRoute.isCurrentOf(context) == true) _scheduleCheck();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _generation++;
      _pending = true;
      final dialog = _dialog;
      if (dialog != null && dialog.isActive) {
        dialog.navigator?.removeRoute(dialog, DeliveryReminderAction.interrupted);
      }
    } else if (state == AppLifecycleState.resumed) {
      _pending = true;
      _scheduleCheck();
    }
  }

  void _scheduleCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _pending &&
          _dialog == null &&
          _canPresent &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _pending = false;
        _check(++_generation);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _setHomeSelected(bool isSelected) {
    _homeSelected = isSelected;
    if (isSelected && _pending) _scheduleCheck();
  }

  Future<void> _check(int generation) async {
    if (_fetching) {
      _pending = true;
      _queuedWhileFetching = true;
      return;
    }
    _fetching = true;
    try {
      final result = await context.read<IOrdersRepository>().fetchOrders(deliveryRemindersOnly: true);
      if (!mounted || generation != _generation) return;
      if (!result.isSuccess) {
        _pending = true;
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || generation != _generation) return;
      if (!_canPresent && _dialog?.isCurrent != true) {
        _pending = true;
        return;
      }

      final now = widget.now();
      final eligible =
          (result.value ?? const <OrderSummary>[])
              .where((order) => order.canShowAnyReminder(now) && !_resolved.contains(order.id))
              .toList()
            ..sort((a, b) {
              final deadlineOrder = a.reminderDeadline!.compareTo(b.reminderDeadline!);
              return deadlineOrder != 0 ? deadlineOrder : a.id.compareTo(b.id);
            });
      final saved = prefs.getStringList(_preferenceKey) ?? const <String>[];
      setState(() {
        _eligible = eligible;
        _dismissed = saved.toSet();
      });

      final shown = _shownOrder;
      if (_dialog != null && shown != null) {
        final latest = eligible.where((order) => order.id == shown.id).firstOrNull;
        if (latest == null ||
            latest.canShowCollectionReminder != shown.canShowCollectionReminder ||
            latest.deliveryState != shown.deliveryState ||
            latest.reminderDeadline != shown.reminderDeadline ||
            latest.collectionLocationQuery != shown.collectionLocationQuery ||
            latest.trackingUri != shown.trackingUri) {
          _pending = true;
          _queuedWhileFetching = true;
          _dialog!.navigator?.removeRoute(_dialog!, DeliveryReminderAction.interrupted);
        }
        return;
      }

      final unseen = eligible.where((order) => !_dismissed.contains(_dismissalId(order, now))).firstOrNull;
      if (unseen != null) {
        unawaited(_showReminder(unseen));
      }
    } finally {
      _fetching = false;
      final retryQueued = _queuedWhileFetching;
      _queuedWhileFetching = false;
      if (mounted && retryQueued && _pending && _dialog == null && _canPresent) _scheduleCheck();
    }
  }

  Future<bool> _launchExternalUri(Uri uri) async {
    try {
      return await (widget.openLink?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication));
    } catch (_) {
      return false;
    }
  }

  Future<bool> _openPreferredLockerMap(OrderSummary order, TargetPlatform platform) async {
    final primary = order.preferredCollectionMapUri(platform);
    if (primary != null && await _launchExternalUri(primary)) {
      return true;
    }
    final fallback = order.collectionMapFallbackUri;
    if (fallback != null && fallback != primary && await _launchExternalUri(fallback)) {
      return true;
    }
    return false;
  }

  Future<void> _showReminder(OrderSummary order) async {
    final latest = _eligible.where((candidate) => candidate.id == order.id).firstOrNull;
    if (latest == null || latest.canShowCollectionReminder != order.canShowCollectionReminder) return;
    order = latest;

    final openTime = widget.now();
    if (_dialog != null || !_canPresent || _resolved.contains(order.id) || !order.canShowAnyReminder(openTime)) {
      return;
    }

    final isCollection = order.canShowCollectionReminder;
    final route = DialogRoute<Object>(
      context: context,
      builder: (_) => isCollection
          ? ReadyToCollectDialog(
              order: order,
              collectionDeadline: order.collectionDeadline!,
              now: widget.now,
              canOpenMap: order.hasCollectionLocation,
              canTrackParcel: order.trackingUri != null,
            )
          : DeliveryReminderDialog(order: order, now: widget.now),
    );
    setState(() {
      _dialog = route;
      _shownOrder = order;
    });
    final action = await Navigator.of(context).push(route);
    if (!mounted) return;
    final closeIds = action == DeliveryReminderAction.interrupted
        ? const <String>{}
        : <String>{
            _dismissalId(order, openTime),
            _dismissalId(order, widget.now()),
          };
    final remember = closeIds.any((id) => !_dismissed.contains(id));
    setState(() {
      _dialog = null;
      _shownOrder = null;
      if (remember) _dismissed.addAll(closeIds);
    });
    if (action == DeliveryReminderAction.interrupted) {
      if (_pending) _scheduleCheck();
      return;
    }
    if (remember) {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await prefs.setStringList(_preferenceKey, _dismissed.toList());
    }
    if (!mounted || !_canPresent || !order.canShowAnyReminder(widget.now())) return;

    if (isCollection) {
      bool? opened;
      if (action == ReadyToCollectAction.openMap) {
        if (!order.collectionDeadline!.isAfter(widget.now())) return;
        opened = await _openPreferredLockerMap(order, Theme.of(context).platform);
      } else if (action == ReadyToCollectAction.trackParcel && order.trackingUri != null) {
        opened = await _launchExternalUri(order.trackingUri!);
      }

      if (opened == false && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not open this link. Please try again.'),
            action: SnackBarAction(label: 'Try again', onPressed: () => _showReminder(order)),
          ),
        );
      }
      return;
    }

    final orders = context.read<OrdersViewModel>();
    if (action == DeliveryReminderAction.view) {
      await OrderActions.viewItem(context, order, orders);
    } else if (action == DeliveryReminderAction.report) {
      await OrderActions.reportProblem(context, order, orders);
    }
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    _resolutionSubscription.cancel();
    _refreshTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final dialog = _dialog;
    if (dialog != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (dialog.isActive) dialog.navigator?.removeRoute(dialog, DeliveryReminderAction.interrupted);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final order = _eligible
        .where(
          (order) =>
              _dismissed.contains(_dismissalId(order, now)) &&
              !_resolved.contains(order.id) &&
              order.canShowAnyReminder(now) &&
              order.reminderDeadline!.isAfter(now),
        )
        .firstOrNull;

    return widget.builder(
      context,
      order == null || _dialog != null
          ? null
          : DeliveryTimerBubble(
              key: const ValueKey('delivery-timer-bubble'),
              deadline: order.reminderDeadline!,
              now: widget.now,
              purpose: order.canShowCollectionReminder
                  ? DeliveryTimerPurpose.collection
                  : DeliveryTimerPurpose.confirmation,
              onTap: () => _showReminder(order),
              onExpired: () {
                setState(() {
                  if (!order.canShowCollectionReminder) {
                    _eligible.removeWhere((item) => item.id == order.id);
                  }
                  _pending = true;
                });
                // Refresh before choosing an expired notice or the next stage.
                _scheduleCheck();
              },
            ),
    );
  }
}
