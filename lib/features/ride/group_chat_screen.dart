import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../app/constants/app_config.dart';
import '../../app/theme/app_theme.dart';
import 'data/connect_api.dart';

enum _WsStatus { connecting, connected, offline }

class _ChatMessage {
  const _ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
  });

  factory _ChatMessage.fromJson(Json json) => _ChatMessage(
    id: (json['id'] as String?) ?? '',
    senderId: (json['senderId'] as String?) ?? '',
    senderName: (json['senderName'] as String?) ?? 'Rider',
    text: (json['text'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
        DateTime.now(),
  );

  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;
}

class _MemberPresence {
  const _MemberPresence({
    required this.id,
    required this.name,
    required this.role,
  });

  factory _MemberPresence.fromJson(Json json) => _MemberPresence(
    id: (json['id'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Rider',
    role: (json['role'] as String?) ?? 'member',
  );

  final String id;
  final String name;
  final String role;
}

class _MemberLocation {
  const _MemberLocation({
    required this.userId,
    required this.name,
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.updatedAt,
  });

  factory _MemberLocation.fromJson(Json json) => _MemberLocation(
    userId: (json['userId'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Rider',
    lat: (json['lat'] as num?)?.toDouble() ?? 0,
    lng: (json['lng'] as num?)?.toDouble() ?? 0,
    accuracy: (json['accuracy'] as num?)?.toDouble() ?? 0,
    updatedAt:
        DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
        DateTime.now(),
  );

  final String userId;
  final String name;
  final double lat;
  final double lng;
  final double accuracy;
  final DateTime updatedAt;
}

class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({
    super.key,
    required this.api,
    required this.groupId,
    required this.groupName,
    this.initialMembers = const [],
  });

  final ConnectApi api;
  final String groupId;
  final String groupName;
  final List<Json> initialMembers;

  static Future<void> show(
    BuildContext context, {
    required ConnectApi api,
    required String groupId,
    required String groupName,
    List<Json> initialMembers = const [],
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GroupChatScreen(
          api: api,
          groupId: groupId,
          groupName: groupName,
          initialMembers: initialMembers,
        ),
      ),
    );
  }

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen>
    with WidgetsBindingObserver {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _mapController = MapController();

  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSub;
  StreamSubscription<Position>? _locationSub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  int _reconnectAttempts = 0;

  _WsStatus _wsStatus = _WsStatus.connecting;
  String? _statusHint;
  int _mode = 0; // 0 = Chat, 1 = Live Map
  bool _sending = false;
  bool _sharingLocation = false;
  bool _locating = false;
  bool _disposed = false;
  bool _mapReady = false;
  bool _centeredOnce = false;

  final List<_ChatMessage> _messages = [];
  List<_MemberPresence> _members = [];
  final Set<String> _onlineIds = {};
  final Map<String, _MemberLocation> _locations = {};

  String get _myId => (widget.api.profile?['id'] as String?) ?? '';
  String get _myName => (widget.api.profile?['name'] as String?) ?? 'You';
  String get _groupPath => '/groups/${Uri.encodeComponent(widget.groupId)}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _members = [
      for (final m in widget.initialMembers) _MemberPresence.fromJson(m),
    ];
    if (_members.every((m) => m.id != _myId) && _myId.isNotEmpty) {
      _members = [
        _MemberPresence(id: _myId, name: _myName, role: 'member'),
        ..._members,
      ];
    }
    unawaited(_loadInitialRest());
    unawaited(_connectWebSocket());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _locationSub?.cancel();
    _socketSub?.cancel();
    _socket?.close();
    _messageController.dispose();
    _scrollController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _wsStatus != _WsStatus.connected &&
        !_disposed) {
      _reconnectAttempts = 0;
      unawaited(_connectWebSocket());
    }
  }

  Future<void> _loadInitialRest() async {
    try {
      final data = await widget.api.get('$_groupPath/messages');
      if (!mounted || _disposed) return;
      _applySnapshot(data);
    } catch (_) {
      // Handled gracefully by WebSocket status indicator.
    }
  }

  Future<void> _connectWebSocket() async {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    await _socketSub?.cancel();
    await _socket?.close();
    _socket = null;

    if (mounted) {
      setState(() => _wsStatus = _WsStatus.connecting);
    }

    final token = widget.api.accessToken;
    if (token == null || token.isEmpty) {
      if (mounted) {
        setState(() {
          _wsStatus = _WsStatus.offline;
          _statusHint = 'Please sign in again to connect.';
        });
      }
      return;
    }

    final uri = widget.api.webSocketUri('$_groupPath/ws');
    try {
      final ws = await WebSocket.connect(
        uri.toString(),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      if (_disposed) {
        await ws.close();
        return;
      }
      _socket = ws;
      _reconnectAttempts = 0;
      if (mounted) {
        setState(() {
          _wsStatus = _WsStatus.connected;
          _statusHint = null;
          if (_myId.isNotEmpty) _onlineIds.add(_myId);
        });
      }

      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _sendWsJson({'type': 'ping'});
      });

      final currentLoc = _locations[_myId];
      if (_sharingLocation && currentLoc != null) {
        _sendWsJson({
          'type': 'location',
          'lat': currentLoc.lat,
          'lng': currentLoc.lng,
          'accuracy': currentLoc.accuracy,
        });
      }

      _socketSub = ws.listen(
        _onSocketData,
        onError: (_) => _handleDisconnect('Live chat disconnected.'),
        onDone: () => _handleDisconnect('Live chat disconnected.'),
        cancelOnError: true,
      );
    } catch (error) {
      final message = error.toString().contains('404')
          ? 'Live chat needs the updated backend deployed.'
          : 'Not connected. Retrying automatically…';
      _handleDisconnect(message);
    }
  }

  void _handleDisconnect(String hint) {
    _pingTimer?.cancel();
    _socket = null;
    if (_disposed || !mounted) return;
    setState(() {
      _wsStatus = _WsStatus.offline;
      _statusHint = hint;
    });
    _reconnectTimer?.cancel();
    final seconds = switch (_reconnectAttempts) {
      0 => 2,
      1 => 4,
      2 => 8,
      _ => 15,
    };
    _reconnectAttempts++;
    _reconnectTimer = Timer(
      Duration(seconds: seconds),
      () => unawaited(_connectWebSocket()),
    );
  }

  void _onSocketData(dynamic raw) {
    if (_disposed || !mounted || raw is! String) return;
    Json payload;
    try {
      payload = jsonDecode(raw) as Json;
    } catch (_) {
      return;
    }
    switch (payload['type']) {
      case 'snapshot':
        _applySnapshot(payload);
      case 'presence':
        final list = (payload['onlineUserIds'] as List?) ?? const [];
        setState(() {
          _onlineIds
            ..clear()
            ..addAll(list.cast<String>());
        });
      case 'message':
        final msgJson = payload['message'];
        if (msgJson is Json) {
          final msg = _ChatMessage.fromJson(msgJson);
          _appendMessage(msg);
        }
      case 'location':
        final locJson = payload['location'];
        if (locJson is Json) {
          final loc = _MemberLocation.fromJson(locJson);
          setState(() => _locations[loc.userId] = loc);
        }
    }
  }

  void _applySnapshot(Json data) {
    final msgRows = (data['messages'] as List?) ?? const [];
    final memberRows = (data['members'] as List?) ?? const [];
    final onlineRows = (data['onlineUserIds'] as List?) ?? const [];
    final locRows = (data['locations'] as List?) ?? const [];

    setState(() {
      if (memberRows.isNotEmpty) {
        _members = [
          for (final m in memberRows.cast<Json>()) _MemberPresence.fromJson(m),
        ];
      }
      _onlineIds
        ..clear()
        ..addAll(onlineRows.cast<String>());
      for (final raw in locRows.cast<Json>()) {
        final loc = _MemberLocation.fromJson(raw);
        _locations[loc.userId] = loc;
      }
      final existingIds = {for (final m in _messages) m.id};
      for (final raw in msgRows.cast<Json>()) {
        final msg = _ChatMessage.fromJson(raw);
        if (msg.id.isNotEmpty && existingIds.add(msg.id)) {
          _messages.add(msg);
        }
      }
      _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    });
    _scrollToBottom();
  }

  void _appendMessage(_ChatMessage msg) {
    if (_messages.any((m) => m.id == msg.id && msg.id.isNotEmpty)) return;
    setState(() => _messages.add(msg));
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  bool _sendWsJson(Json payload) {
    final ws = _socket;
    if (ws == null || ws.readyState != WebSocket.open) return false;
    try {
      ws.add(jsonEncode(payload));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;
    _messageController.clear();

    if (_sendWsJson({'type': 'message', 'text': text})) {
      return;
    }

    // REST fallback if WebSocket is currently reconnecting.
    setState(() => _sending = true);
    try {
      final saved = await widget.api.request(
        'POST',
        '$_groupPath/messages',
        data: {'text': text},
      );
      if (mounted) _appendMessage(_ChatMessage.fromJson(saved));
    } catch (error) {
      if (!mounted) return;
      _messageController.text = text;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleLocationSharing() async {
    if (_sharingLocation) {
      await _locationSub?.cancel();
      _locationSub = null;
      if (mounted) setState(() => _sharingLocation = false);
      return;
    }

    setState(() => _locating = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _showSnack('Please turn on GPS / location services first.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnack('Location permission is required to share your location.');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      _publishPosition(pos, recenter: true);

      await _locationSub?.cancel();
      _locationSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen((p) => _publishPosition(p));

      if (mounted) setState(() => _sharingLocation = true);
    } catch (error) {
      _showSnack('Could not get location: $error');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _publishPosition(Position pos, {bool recenter = false}) {
    if (_disposed || !mounted) return;
    final loc = _MemberLocation(
      userId: _myId,
      name: _myName,
      lat: pos.latitude,
      lng: pos.longitude,
      accuracy: pos.accuracy,
      updatedAt: DateTime.now(),
    );
    setState(() => _locations[_myId] = loc);
    _sendWsJson({
      'type': 'location',
      'lat': pos.latitude,
      'lng': pos.longitude,
      'accuracy': pos.accuracy,
    });
    if ((recenter || !_centeredOnce) && _mapReady) {
      _centeredOnce = true;
      _mapController.move(LatLng(loc.lat, loc.lng), 16);
    }
  }

  void _focusLocation(_MemberLocation loc) {
    setState(() => _mode = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_mapReady) {
        _mapController.move(LatLng(loc.lat, loc.lng), 16);
      }
    });
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _isOnline(String userId) {
    if (userId == _myId && _wsStatus == _WsStatus.connected) return true;
    return _onlineIds.contains(userId);
  }

  @override
  Widget build(BuildContext context) {
    final onlineCount = _members.where((m) => _isOnline(m.id)).length;
    final offlineCount = (_members.length - onlineCount).clamp(
      0,
      _members.length,
    );

    final (connLabel, connColor) = switch (_wsStatus) {
      _WsStatus.connected => ('Live', AppColors.success),
      _WsStatus.connecting => ('Connecting', AppColors.primaryBright),
      _WsStatus.offline => ('Offline', AppColors.danger),
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.groupName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '$onlineCount online · $offlineCount offline',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _wsStatus == _WsStatus.offline
                  ? () {
                      _reconnectAttempts = 0;
                      unawaited(_connectWebSocket());
                    }
                  : null,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: connColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: connColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: connColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      connLabel,
                      style: TextStyle(
                        color: connColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _PresenceStrip(
              members: _members,
              isOnline: _isOnline,
              hasLocation: (id) => _locations.containsKey(id),
              onTapMember: (member) {
                final loc = _locations[member.id];
                if (loc != null) {
                  _focusLocation(loc);
                } else if (member.id == _myId) {
                  setState(() => _mode = 1);
                } else {
                  _showSnack('${member.name} hasn’t shared a location yet.');
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: _ModeSwitcher(
                mode: _mode,
                locationCount: _locations.length,
                onChanged: (next) => setState(() => _mode = next),
              ),
            ),
            if (_wsStatus == _WsStatus.offline && _statusHint != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusHint!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: _mode,
                children: [_buildChatBody(), _buildMapBody()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBody() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Icon(
                            Icons.forum_outlined,
                            color: AppColors.primaryBright,
                            size: 27,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Start chatting with your group',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Coordinate pickup points, bus timings, and see who’s online in real time.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isMe = msg.senderId == _myId;
                    return _MessageBubble(
                      message: msg,
                      isMe: isMe,
                      senderOnline: _isOnline(msg.senderId),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: _sharingLocation
                    ? 'Stop sharing location'
                    : 'Share my location',
                onPressed: _locating ? null : _toggleLocationSharing,
                style: IconButton.styleFrom(
                  backgroundColor: _sharingLocation
                      ? AppColors.successBg
                      : AppColors.surfaceAlt,
                  foregroundColor: _sharingLocation
                      ? AppColors.success
                      : AppColors.primaryBright,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _sharingLocation
                          ? AppColors.success.withValues(alpha: 0.4)
                          : AppColors.border,
                    ),
                  ),
                ),
                icon: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _sharingLocation
                            ? Icons.location_on_rounded
                            : Icons.my_location_rounded,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _messageController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  minLines: 1,
                  maxLines: 4,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Message ${widget.groupName}…',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Send',
                onPressed: _sending ? null : _sendMessage,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapBody() {
    final locationList = _locations.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final initialPoint = _locations[_myId] != null
        ? LatLng(_locations[_myId]!.lat, _locations[_myId]!.lng)
        : locationList.isNotEmpty
        ? LatLng(locationList.first.lat, locationList.first.lng)
        : const LatLng(19.0760, 72.8777); // Default: Mumbai until GPS locks.

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: initialPoint,
            initialZoom: locationList.isEmpty ? 12.0 : 15.5,
            maxZoom: 19.0,
            minZoom: 3.0,
            onMapReady: () => _mapReady = true,
          ),
          children: [
            TileLayer(
              urlTemplate: AppConfig.osmTileUrlTemplate,
              userAgentPackageName: AppConfig.osmUserAgentPackageName,
            ),
            CircleLayer(
              circles: [
                for (final loc in locationList)
                  if (loc.accuracy > 0 && loc.accuracy <= 250)
                    CircleMarker(
                      point: LatLng(loc.lat, loc.lng),
                      radius: loc.accuracy,
                      useRadiusInMeter: true,
                      color: (_isOnline(loc.userId)
                              ? AppColors.success
                              : AppColors.danger)
                          .withValues(alpha: 0.14),
                      borderColor: (_isOnline(loc.userId)
                              ? AppColors.success
                              : AppColors.danger)
                          .withValues(alpha: 0.45),
                      borderStrokeWidth: 1.5,
                    ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final loc in locationList)
                  Marker(
                    point: LatLng(loc.lat, loc.lng),
                    width: 86,
                    height: 68,
                    alignment: Alignment.topCenter,
                    child: _MapMemberPin(
                      loc: loc,
                      online: _isOnline(loc.userId),
                      isMe: loc.userId == _myId,
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 15,
                      color: locationList.isEmpty
                          ? AppColors.textSecondary
                          : AppColors.primaryBright,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      locationList.isEmpty
                          ? 'No shared locations yet'
                          : '${locationList.length} sharing location',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_locations[_myId] != null)
                IconButton(
                  tooltip: 'Center on me',
                  onPressed: () {
                    final me = _locations[_myId]!;
                    _mapController.move(LatLng(me.lat, me.lng), 16.5);
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.background.withValues(
                      alpha: 0.9,
                    ),
                    foregroundColor: AppColors.primaryBright,
                    side: const BorderSide(color: AppColors.border),
                  ),
                  icon: const Icon(Icons.gps_fixed_rounded, size: 20),
                ),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (locationList.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final loc in locationList) ...[
                          InkWell(
                            onTap: () {
                              if (_mapReady) {
                                _mapController.move(
                                  LatLng(loc.lat, loc.lng),
                                  16.5,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (_isOnline(loc.userId)
                                          ? AppColors.success
                                          : AppColors.danger)
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: _isOnline(loc.userId)
                                          ? AppColors.success
                                          : AppColors.danger,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    loc.userId == _myId ? 'You' : loc.name,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _shortTimeAgo(loc.updatedAt.toLocal()),
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _sharingLocation
                      ? AppColors.dangerBg
                      : AppColors.primary,
                  foregroundColor: _sharingLocation
                      ? AppColors.danger
                      : AppColors.onPrimary,
                  minimumSize: const Size.fromHeight(48),
                  side: _sharingLocation
                      ? BorderSide(
                          color: AppColors.danger.withValues(alpha: 0.45),
                        )
                      : BorderSide.none,
                ),
                onPressed: _locating ? null : _toggleLocationSharing,
                icon: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _sharingLocation
                            ? Icons.location_off_rounded
                            : Icons.my_location_rounded,
                        size: 19,
                      ),
                label: Text(
                  _sharingLocation
                      ? 'Stop sharing my location'
                      : 'Share my live location',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresenceStrip extends StatelessWidget {
  const _PresenceStrip({
    required this.members,
    required this.isOnline,
    required this.hasLocation,
    required this.onTapMember,
  });

  final List<_MemberPresence> members;
  final bool Function(String userId) isOnline;
  final bool Function(String userId) hasLocation;
  final ValueChanged<_MemberPresence> onTapMember;

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) return const SizedBox.shrink();
    final sorted = [...members]
      ..sort((a, b) {
        final ao = isOnline(a.id) ? 0 : 1;
        final bo = isOnline(b.id) ? 0 : 1;
        if (ao != bo) return ao.compareTo(bo);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: sorted.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final member = sorted[index];
          final online = isOnline(member.id);
          final statusColor = online ? AppColors.success : AppColors.danger;
          final first = member.name.trim().split(' ').first;
          final initial = member.name.trim().isEmpty
              ? '?'
              : member.name.trim()[0].toUpperCase();

          return InkWell(
            onTap: () => onTapMember(member),
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.7),
                            width: 1.8,
                          ),
                        ),
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: online
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.background,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      if (hasLocation(member.id))
                        Positioned(
                          left: -2,
                          top: -2,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.background,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              size: 8.5,
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: online
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: online ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ModeSwitcher extends StatelessWidget {
  const _ModeSwitcher({
    required this.mode,
    required this.locationCount,
    required this.onChanged,
  });

  final int mode;
  final int locationCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTab(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Chat',
              selected: mode == 0,
              disableAnim: disableAnim,
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTab(
              icon: Icons.map_outlined,
              label: locationCount > 0 ? 'Live Map ($locationCount)' : 'Live Map',
              selected: mode == 1,
              disableAnim: disableAnim,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.disableAnim,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool disableAnim;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppColors.onPrimary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? AppColors.onPrimary
                      : AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.senderOnline,
  });

  final _ChatMessage message;
  final bool isMe;
  final bool senderOnline;

  @override
  Widget build(BuildContext context) {
    final statusColor = senderOnline ? AppColors.success : AppColors.danger;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: isMe
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          border: Border.all(
            color: isMe
                ? AppColors.primary.withValues(alpha: 0.4)
                : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (!isMe) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6.5,
                    height: 6.5,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      message.senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryBright,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
            ],
            Text(
              message.text,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormat('h:mm a').format(message.createdAt.toLocal()),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapMemberPin extends StatelessWidget {
  const _MapMemberPin({
    required this.loc,
    required this.online,
    required this.isMe,
  });

  final _MemberLocation loc;
  final bool online;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final ringColor = online ? AppColors.success : AppColors.danger;
    final initial = loc.name.trim().isEmpty
        ? '?'
        : loc.name.trim()[0].toUpperCase();
    final label = isMe ? 'You' : loc.name.trim().split(' ').first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.background.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ringColor.withValues(alpha: 0.7)),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isMe ? AppColors.primary : AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: ringColor, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: ringColor.withValues(alpha: 0.45),
                blurRadius: 10,
              ),
            ],
          ),
          child: Text(
            initial,
            style: TextStyle(
              color: isMe ? AppColors.onPrimary : AppColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

String _shortTimeAgo(DateTime localTime) {
  final diff = DateTime.now().difference(localTime);
  if (diff.inSeconds < 60 && !diff.isNegative) return 'now';
  if (diff.inMinutes < 60 && !diff.isNegative) return '${diff.inMinutes}m';
  if (diff.inHours < 24 && !diff.isNegative) return '${diff.inHours}h';
  return DateFormat('MMM d').format(localTime);
}
