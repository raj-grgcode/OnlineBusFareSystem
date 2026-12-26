//1.Import part

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:http/http.dart' as http;
import 'routes_data.dart';
import 'qr_scan_screen.dart';
import 'device_id.dart';
import 'load_money_screen.dart';
import 'pass_company_screen.dart';
import 'profile_screen.dart';
import 'student_id_screen.dart';

// Live state for a single bus/route, keyed by route_id.
class _LiveBus {
  String routeId;
  LatLng? location;
  bool online;
  double speedKmh;
  _LiveBus({
    this.routeId = '',
    this.location,
    this.online = false,
    this.speedKmh = 0.0,
  });
}

//6.Createstate is a function that returns a PassengerScreenState class
class PassengerScreen extends StatefulWidget {
  const PassengerScreen({super.key});

  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

//7.State is a built in flutter class (setState,initState,dispose)tools
class _PassengerScreenState extends State<PassengerScreen> {
  static const String _wsUrl = 'wss://busam.onrender.com/ws/passenger';
  static const String _backendUrl = 'https://busam.onrender.com';

  WebSocketChannel? _channel;
  LatLng? _myLocation;
  String _status = 'Connecting...';

  // route_id -> live state for that bus. Replaces the old single _busLocation.
  final Map<String, _LiveBus> _liveBuses = {};

  final MapController _mapController = MapController();

  StreamSubscription<Position>? _positionSub;
  bool _hasCenteredOnMe = false;
  bool _hasCenteredOnBus = false;

  int _navIndex = 0; // 0 = Home

  String? _fromStop;
  String? _toStop;
  List<String>? _searchResults; // bus IDs

  String? _deviceId;

  double _walletBalance = 0.0;

  //8.runs once
  @override
  void initState() {
    super.initState();
    _connect();
    _startTrackingMyLocation();
    _loadDeviceId();
  }

  Future<void> _loadDeviceId() async {
    final id = await getOrCreateDeviceId();
    if (mounted) setState(() => _deviceId = id);
    await _fetchWalletBalance();
  }

  Future<void> _fetchWalletBalance() async {
    if (_deviceId == null) return;
    try {
      final response = await http.get(
        Uri.parse('$_backendUrl/wallet/$_deviceId'),
      );
      final data = jsonDecode(response.body);
      if (mounted) {
        setState(() => _walletBalance = (data['balance'] ?? 0.0).toDouble());
      }
    } catch (e) {
      // silently ignore for now, balance just stays at last known value
    }
  }

  // Applies one bus's state (from either a snapshot entry or a live
  // update message) into _liveBuses. Caller wraps this in setState.
  void _applyBusUpdate(Map<String, dynamic> decoded) {
    final routeId = decoded['route_id'] as String?;
    final busId = decoded['bus_id'] as String?;
    if (routeId == null || busId == null) return;

    final lat = decoded['lat'];
    final lng = decoded['lng'];
    final driverOnline = decoded['driver_online'] ?? false;
    final speedKmh = (decoded['speed_kmh'] ?? 0.0).toDouble();

    final bus = _liveBuses.putIfAbsent(busId, () => _LiveBus());
    bus.routeId = routeId;
    bus.online = driverOnline == true;
    bus.speedKmh = speedKmh;
    bus.location = (bus.online && lat != null && lng != null)
        ? LatLng(lat, lng)
        : null;
  }

  //9. Connecting flutter to websocket
  void _connect() {
    _channel = WebSocketChannel.connect(Uri.parse(_wsUrl));
    setState(() => _status = 'Connecting...');

    _channel!.stream.listen(
      (data) {
        final decoded = jsonDecode(data);

        setState(() {
          if (decoded['type'] == 'snapshot') {
            // Initial full picture of every bus currently known
            final buses = (decoded['buses'] as List)
                .cast<Map<String, dynamic>>();
            _liveBuses.clear();
            for (final b in buses) {
              _applyBusUpdate(b);
            }
          } else {
            // A single bus's live update
            _applyBusUpdate(decoded as Map<String, dynamic>);
          }

          final liveCount = _liveBuses.values.where((b) => b.online).length;
          _status = liveCount > 0
              ? '$liveCount bus${liveCount == 1 ? '' : 'es'} live'
              : 'No bus online';
        });

        // Center the map on the first live bus we see, just once,
        // so it doesn't jump around as multiple buses update.
        if (!_hasCenteredOnBus) {
          final firstLiveLocation = _liveBuses.values
              .firstWhere(
                (b) => b.online && b.location != null,
                orElse: () => _LiveBus(),
              )
              .location;
          if (firstLiveLocation != null) {
            _hasCenteredOnBus = true;
            _mapController.move(firstLiveLocation, _mapController.camera.zoom);
          }
        }
      },
      onError: (error) {
        setState(() => _status = 'Connection error: $error');
      },
      onDone: () {
        setState(() => _status = 'Disconnected');
      },
    );
  }

  //Checks if the passenger gps is on or not
  Future<void> _startTrackingMyLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    _positionSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen((Position position) {
          if (!mounted) return;
          final newLocation = LatLng(position.latitude, position.longitude);
          setState(() => _myLocation = newLocation);

          if (!_hasCenteredOnMe && !_hasCenteredOnBus) {
            _hasCenteredOnMe = true;
            _mapController.move(newLocation, 16);
          }
        });
  }

  // Straight-line distance between two GPS points, in kilometers (haversine formula)
  double _haversineKm(LatLng a, LatLng b) {
    const R = 6371.0;
    final dLat = (b.latitude - a.latitude) * (math.pi / 180);
    final dLng = (b.longitude - a.longitude) * (math.pi / 180);
    final lat1 = a.latitude * (math.pi / 180);
    final lat2 = b.latitude * (math.pi / 180);
    final h =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return R * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  // Estimated minutes for a specific bus to reach a stop, based on its
  // current speed. Returns null if unknown (offline, no fix, or stopped —
  // stopped buses sort last in ranking since we can't estimate their ETA).
  double? _etaMinutesFor(String routeId, String stopName) {
    final bus = _liveBuses[routeId];
    if (bus == null || !bus.online || bus.location == null) return null;
    if (bus.speedKmh < 1) return null;
    final stopCoord = stopCoordinatesFor(stopName);
    if (stopCoord == null) return null;
    final distKm = _haversineKm(bus.location!, stopCoord);
    return (distKm / bus.speedKmh) * 60;
  }

  // Display text version of the above, for the ListTile subtitle
  String? _etaText(String routeId, String stopName) {
    final bus = _liveBuses[routeId];
    if (bus == null || !bus.online || bus.location == null) return null;
    if (bus.speedKmh < 1) return 'Bus not moving';
    final minutes = _etaMinutesFor(routeId, stopName);
    if (minutes == null) return null;
    return '~${minutes.round()} min away';
  }

  void _runSearch() {
    if (_fromStop == null || _toStop == null) return;
    final matched = searchRoutes(_fromStop!, _toStop!);
    final routeIds = matched.map((r) => r.id).toSet();
    final liveMatches = _liveBuses.entries
        .where((e) => e.value.online && routeIds.contains(e.value.routeId))
        .map((e) => e.key)
        .toList();

    liveMatches.sort((a, b) {
      final etaA = _etaMinutesFor(a, _fromStop!) ?? double.infinity;
      final etaB = _etaMinutesFor(b, _fromStop!) ?? double.infinity;
      return etaA.compareTo(etaB);
    });

    setState(() {
      _searchResults = liveMatches;
    });
  }

  @override
  void dispose() {
    _channel?.sink.close();
    _positionSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final firstLiveLocation = _liveBuses.values
        .firstWhere(
          (b) => b.online && b.location != null,
          orElse: () => _LiveBus(),
        )
        .location;
    final center =
        firstLiveLocation ?? _myLocation ?? const LatLng(27.7172, 85.3240);
    final stops = allStopNames();

    // Which route_ids should show a marker: if no search has run yet,
    // show every live bus; otherwise, only the ones matching the search.
    final Set<String> visibleBusIds = _searchResults == null
        ? _liveBuses.keys.toSet()
        : _searchResults!.toSet();
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(initialCenter: center, initialZoom: 14),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.transit_app',
              ),
              MarkerLayer(
                markers: [
                  // One marker per live, visible bus
                  for (final entry in _liveBuses.entries)
                    if (entry.value.online &&
                        entry.value.location != null &&
                        visibleBusIds.contains(entry.key))
                      Marker(
                        point: entry.value.location!,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.directions_bus,
                          color: Colors.red,
                          size: 36,
                        ),
                      ),
                  if (_myLocation != null)
                    Marker(
                      point: _myLocation!,
                      width: 30,
                      height: 30,
                      child: const Icon(
                        Icons.person_pin_circle,
                        color: Colors.blue,
                        size: 30,
                      ),
                    ),
                ],
              ),
            ],
          ),
          //1.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NPR ${_walletBalance.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text(
                              'Balance',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () {
                        if (_deviceId != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  StudentIdScreen(deviceId: _deviceId!),
                            ),
                          );
                        }
                      },
                      child: Row(
                        children: const [
                          Icon(Icons.badge_outlined),
                          SizedBox(width: 4),
                          Text('Student ID'),
                          Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          //2. Black box with status
          Positioned(
            bottom: 230,
            left: 12,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _status,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),

          //2b. QR Scan floating button (board/exit scan)
          Positioned(
            bottom: 230,
            right: 12,
            child: SafeArea(
              child: FloatingActionButton(
                heroTag: 'qr_scan_btn',
                backgroundColor: Colors.green,
                onPressed: _deviceId == null
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                QrScanScreen(deviceId: _deviceId!),
                          ),
                        );
                      },
                child: const Icon(Icons.qr_code_scanner),
              ),
            ),
          ),

          //3. search box
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searchResults != null) ...[
                      if (_searchResults!.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('No buses found for this route'),
                        )
                      else
                        // Ranked closest-first — index 0 is the nearest bus
                        ..._searchResults!.asMap().entries.map((entry) {
                          final rank = entry.key;
                          final busId = entry.value;
                          final r = allRoutes.firstWhere(
                            (route) => route.id == _liveBuses[busId]!.routeId,
                          );
                          final eta = _fromStop != null
                              ? _etaText(busId, _fromStop!)
                              : null;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.directions_bus,
                              color: rank == 0 ? Colors.green : Colors.grey,
                            ),
                            title: Text('${r.label} (Bus ${rank + 1})'),
                            subtitle: Text(
                              eta != null
                                  ? '${r.stops.map((s) => s.name).join(' → ')}\n$eta'
                                  : r.stops.map((s) => s.name).join(' → '),
                            ),
                            isThreeLine: eta != null,
                          );
                        }),

                      const Divider(),
                    ],
                    Row(
                      children: [
                        const Icon(Icons.trip_origin, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Autocomplete<String>(
                            optionsBuilder: (TextEditingValue value) {
                              if (value.text.isEmpty)
                                return const Iterable<String>.empty();
                              return stops.where(
                                (s) => s.toLowerCase().startsWith(
                                  value.text.toLowerCase(),
                                ),
                              );
                            },
                            onSelected: (String selection) =>
                                setState(() => _fromStop = selection),
                            fieldViewBuilder:
                                (context, controller, focusNode, onSubmit) {
                                  return TextField(
                                    controller: controller,
                                    focusNode: focusNode,
                                    decoration: const InputDecoration(
                                      hintText: 'From',
                                      border: InputBorder.none,
                                    ),
                                  );
                                },
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Autocomplete<String>(
                            optionsBuilder: (TextEditingValue value) {
                              if (value.text.isEmpty)
                                return const Iterable<String>.empty();
                              return stops.where(
                                (s) => s.toLowerCase().startsWith(
                                  value.text.toLowerCase(),
                                ),
                              );
                            },
                            onSelected: (String selection) =>
                                setState(() => _toStop = selection),
                            fieldViewBuilder:
                                (context, controller, focusNode, onSubmit) {
                                  return TextField(
                                    controller: controller,
                                    focusNode: focusNode,
                                    decoration: const InputDecoration(
                                      hintText: 'To',
                                      border: InputBorder.none,
                                    ),
                                  );
                                },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _runSearch,
                        child: const Text('Search buses'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _navIndex,
        selectedItemColor: Colors.green,
        unselectedItemColor: Colors.grey,
        onTap: (index) async {
          setState(() => _navIndex = index);
          if (index == 1 && _deviceId != null) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => LoadMoneyScreen(deviceId: _deviceId!),
              ),
            );
            _fetchWalletBalance();
          } else if (index == 2 && _deviceId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PassCompanyScreen(deviceId: _deviceId!),
              ),
            );
          } else if (index == 3) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            );
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet),
            label: 'Load Money',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.confirmation_number),
            label: 'Pass',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
