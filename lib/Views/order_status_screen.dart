import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
const String googleMapsApiKey = "AIzaSyBRaty5Cs4xkv1dgudw_mS0PYyMxms4HFQ";


class OrderStatusScreen extends StatefulWidget {
  final String orderId;
  const OrderStatusScreen({super.key, required this.orderId});

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  StreamSubscription? _orderSubscription;
  StreamSubscription? _riderLocationSubscription;
  String _status = 'pending';
  String? _riderId;

  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    _listenToOrder();
    _startTimeoutTimer();
  }

  @override
  void dispose() {
    _orderSubscription?.cancel();
    _riderLocationSubscription?.cancel();
    _timeoutTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _startTimeoutTimer() {
    _timeoutTimer = Timer(const Duration(minutes: 5), () {
      if (mounted && _status == 'pending') {
        FirebaseDatabase.instance
            .ref('orders/${widget.orderId}')
            .update({'status': 'cancelled'});

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text("Rider Not Found"),
            content: const Text("Sorry, we couldn't find a delivery partner at this time."),
            actions: [
              TextButton(
                child: const Text("OK"),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      }
    });
  }

  void _listenToOrder() {
    _orderSubscription = FirebaseDatabase.instance
        .ref('orders/${widget.orderId}')
        .onValue
        .listen((event) {
      if (mounted && event.snapshot.exists) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        final newStatus = data['status'];
        final newRiderId = data['riderId'];

        if (newStatus == 'completed' || newStatus == 'cancelled') {
          _timeoutTimer?.cancel();
          Navigator.of(context).pop(newStatus);
          return;
        }

        if (newStatus != _status || newRiderId != _riderId) {
          setState(() {
            _status = newStatus;
            _riderId = newRiderId;
          });

          if (_status == 'accepted' && _riderId != null) {
            _timeoutTimer?.cancel();
            _listenToRiderLocation(data['restaurantLocation']);
          }
        }
      }
    });
  }

  void _listenToRiderLocation(Map restaurantLocationData) {
    bool isFirstLocationUpdate = true;
    final restaurantLocation = LatLng(restaurantLocationData['latitude'], restaurantLocationData['longitude']);

    _riderLocationSubscription?.cancel();
    _riderLocationSubscription = FirebaseDatabase.instance
        .ref('riders/$_riderId/location')
        .onValue
        .listen((event) {
      if (mounted && event.snapshot.exists) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        final riderPosition = LatLng(data['latitude'], data['longitude']);

        setState(() {
          _markers.removeWhere((m) => m.markerId.value == 'rider');
          _markers.add(Marker(
            markerId: const MarkerId('rider'),
            position: riderPosition,
            infoWindow: const InfoWindow(title: 'Delivery Partner'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          ));
        });

        if (isFirstLocationUpdate) {
          _getRouteAndFitMap(riderPosition, restaurantLocation);
          isFirstLocationUpdate = false;
        }

        _mapController?.animateCamera(CameraUpdate.newLatLng(riderPosition));
      }
    });
  }

  Future<void> _getRouteAndFitMap(LatLng riderPos, LatLng restaurantPos) async {
    PolylinePoints polylinePoints = PolylinePoints();
    PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
      googleMapsApiKey,
      PointLatLng(riderPos.latitude, riderPos.longitude),
      PointLatLng(restaurantPos.latitude, restaurantPos.longitude),
    );

    if (result.points.isNotEmpty) {
      List<LatLng> polylineCoordinates = [];
      result.points.forEach((PointLatLng point) {
        polylineCoordinates.add(LatLng(point.latitude, point.longitude));
      });

      setState(() {
        _polylines.add(Polyline(
          polylineId: const PolylineId('route'),
          color: Colors.blueAccent,
          points: polylineCoordinates,
          width: 5,
        ));
        _markers.add(Marker(
          markerId: const MarkerId('restaurant'),
          position: restaurantPos,
          infoWindow: const InfoWindow(title: 'Your Restaurant'),
        ));
      });

      _mapController?.animateCamera(CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            riderPos.latitude < restaurantPos.latitude ? riderPos.latitude : restaurantPos.latitude,
            riderPos.longitude < restaurantPos.longitude ? riderPos.longitude : restaurantPos.longitude,
          ),
          northeast: LatLng(
            riderPos.latitude > restaurantPos.latitude ? riderPos.latitude : restaurantPos.latitude,
            riderPos.longitude > restaurantPos.longitude ? riderPos.longitude : restaurantPos.longitude,
          ),
        ),
        100.0,
      ));
    }
  }

  Widget _buildFindingRiderView() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 20),
          Text('Finding your delivery partner...', style: TextStyle(fontSize: 18)),
        ],
      ),
    );
  }

  Widget _buildTrackingMapView() {
    return GoogleMap(
      onMapCreated: (controller) => _mapController = controller,
      initialCameraPosition: const CameraPosition(target: LatLng(29.9902, 75.3941), zoom: 14),
      markers: _markers,
      polylines: _polylines,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // We handle the pop manually
      onPopInvoked: (didPop) async {
        if (didPop) return;

        if (_status == 'pending') {
          final bool shouldCancel = await showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Cancel Search?'),
              content: const Text('This will cancel the booking request for riders.'),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('No'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Yes, Cancel'),
                ),
              ],
            ),
          ) ?? false;

          if (shouldCancel && mounted) {
            await FirebaseDatabase.instance
                .ref('orders/${widget.orderId}')
                .update({'status': 'cancelled'});
            Navigator.of(context).pop();
          }
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_status == 'pending' ? 'Finding Rider' : 'Tracking Rider'),
        ),
        body: _status == 'pending' ? _buildFindingRiderView() : _buildTrackingMapView(),
        floatingActionButton: _status == 'completed' || _status == 'cancelled'
            ? FloatingActionButton.extended(
          onPressed: () => Navigator.of(context).pop(),
          label: const Text('Book Another Ride'),
          icon: const Icon(Icons.add),
        )
            : null,
      ),
    );
  }
}