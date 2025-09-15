// import 'dart:async';
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:pacpic/Views/order_status_screen.dart';
// import 'package:http/http.dart' as http;
//
// import 'package:uuid/uuid.dart'; // Add `uuid` package to pubspec.yaml
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// // IMPORTANT: Replace this with your own Google Maps API Key
// const String googleMapsApiKey = "AIzaSyBRaty5Cs4xkv1dgudw_mS0PYyMxms4HFQ";
//
// class BookRideScreen extends StatefulWidget {
//   const BookRideScreen({super.key});
//
//   @override
//   State<BookRideScreen> createState() => _BookRideScreenState();
// }
//
// class _BookRideScreenState extends State<BookRideScreen> {
//   final _addressController = TextEditingController();
//   final DatabaseReference _db = FirebaseDatabase.instance.ref();
//   LatLng? _restaurantLocation;
//   String? _restaurantName;
//
//   // State for the new UI
//   String? _selectedTier;
//   LatLng? _customerLocation;
//   double? _distance;
//   double _price = 0.0;
//   bool _isPlacingOrder = false;
//
//   // State for address search
//   List<dynamic> _addressSuggestions = [];
//   Timer? _debounce;
//   String _sessionToken = Uuid().v4(); // For Places API cost optimization
//
//   @override
//   void initState() {
//     super.initState();
//     _fetchRestaurantDetails();
//     _addressController.addListener(() {
//       if (_debounce?.isActive ?? false) _debounce!.cancel();
//       _debounce = Timer(const Duration(milliseconds: 500), () {
//         if (_addressController.text.isNotEmpty) {
//           _fetchAddressSuggestions(_addressController.text);
//         } else {
//           setState(() => _addressSuggestions = []);
//         }
//       });
//     });
//   }
//
//   Future<void> _fetchRestaurantDetails() async {
//     // ... same as before
//     final restaurantId = FirebaseAuth.instance.currentUser!.uid;
//     final snapshot = await _db.child('restaurants/$restaurantId/profile').get();
//     if (snapshot.exists) {
//       final data = Map<String, dynamic>.from(snapshot.value as Map);
//       _restaurantName = data['name'];
//       _restaurantLocation = LatLng(
//         data['location']['latitude'],
//         data['location']['longitude'],
//       );
//     }
//   }
//
//   // --- NEW: Address Autocomplete Logic ---
//   Future<void> _fetchAddressSuggestions(String input) async {
//     final url = Uri.parse('https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$input&sessiontoken=$_sessionToken&key=$googleMapsApiKey');
//     final response = await http.get(url);
//     if (response.statusCode == 200) {
//       setState(() {
//         _addressSuggestions = json.decode(response.body)['predictions'];
//       });
//     }
//   }
//
//   Future<void> _selectAddress(String placeId) async {
//     final detailsUrl = Uri.parse('https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&sessiontoken=$_sessionToken&key=$googleMapsApiKey');
//     final response = await http.get(detailsUrl);
//     if (response.statusCode == 200) {
//       final details = json.decode(response.body)['result'];
//       final location = details['geometry']['location'];
//       final customerLatLng = LatLng(location['lat'], location['lng']);
//
//       // Get road distance
//       await _getRouteDetails(customerLatLng);
//
//       setState(() {
//         _addressController.text = details['formatted_address'];
//         _addressSuggestions = []; // Clear suggestions
//         _selectedTier = null; // Clear tier selection
//         _sessionToken = Uuid().v4(); // Reset session token
//       });
//     }
//   }
//
//   // --- UPDATED: Calculate road distance ---
//   Future<void> _getRouteDetails(LatLng customerLocation) async {
//     if (_restaurantLocation == null) return;
//     final url = Uri.parse('https://maps.googleapis.com/maps/api/directions/json?origin=${_restaurantLocation!.latitude},${_restaurantLocation!.longitude}&destination=${customerLocation.latitude},${customerLocation.longitude}&key=$googleMapsApiKey');
//     final response = await http.get(url);
//     final decodedResponse = json.decode(response.body);
//
//     if (decodedResponse['routes'].isNotEmpty) {
//       final leg = decodedResponse['routes'][0]['legs'][0];
//       setState(() {
//         _customerLocation = customerLocation;
//         _distance = leg['distance']['value'] / 1000.0;
//         _price = _distance! * 25; // Price for exact location
//       });
//     }
//   }
//
//   void _placeOrder() async {
//     // ... same logic as before, but now navigates to the new status screen
//     setState(() { _isPlacingOrder = true; });
//     final orderRef = _db.child('orders').push();
//
//     await orderRef.set({
//       'restaurantId': FirebaseAuth.instance.currentUser!.uid,
//       'restaurantName': _restaurantName,
//       'restaurantLocation': { 'latitude': _restaurantLocation!.latitude, 'longitude': _restaurantLocation!.longitude },
//       'customerLocation': { 'latitude': _customerLocation!.latitude, 'longitude': _customerLocation!.longitude },
//       'distance': _distance,
//       'price': _price,
//       'status': 'pending',
//       'riderId': null,
//       'createdAt': ServerValue.timestamp,
//     });
//
//     if(mounted) {
//       Navigator.of(context).pushReplacement(MaterialPageRoute(
//         builder: (ctx) => OrderStatusScreen(orderId: orderRef.key!),
//       ));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: const Text('Create New Delivery')),
//       body: SingleChildScrollView(
//         padding: const EdgeInsets.all(16.0),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.stretch,
//           children: [
//             // --- Dropdown Tiers ---
//             DropdownButtonFormField<String>(
//               value: _selectedTier,
//               hint: const Text('Select a distance tier'),
//               onChanged: (value) {
//                 setState(() {
//                   _selectedTier = value;
//                   _addressController.clear(); // Clear address if tier is chosen
//                   _addressSuggestions = [];
//                   _customerLocation = null; // Requires location for exact price
//                   if (value == '1km') _price = 25.0;
//                   if (value == '2.5km') _price = 65.0;
//                   if (value == '5km') _price = 125.0;
//                 });
//               },
//               items: const [
//                 DropdownMenuItem(value: '1km', child: Text('Upto 1 km (₹25)')),
//                 DropdownMenuItem(value: '2.5km', child: Text('Upto 2.5 km (₹65)')),
//                 DropdownMenuItem(value: '5km', child: Text('Upto 5 km (₹125)')),
//               ],
//             ),
//             const Padding(
//               padding: EdgeInsets.symmetric(vertical: 8.0),
//               child: Text('OR', textAlign: TextAlign.center),
//             ),
//             // --- Address Search ---
//             TextFormField(
//               controller: _addressController,
//               decoration: const InputDecoration(
//                 labelText: 'Enter exact customer address',
//                 border: OutlineInputBorder(),
//               ),
//               onTap: () {
//                 setState(() => _selectedTier = null); // Clear tier if typing address
//               },
//             ),
//             if (_addressSuggestions.isNotEmpty)
//               SizedBox(
//                 height: 200,
//                 child: ListView.builder(
//                   itemCount: _addressSuggestions.length,
//                   itemBuilder: (context, index) => ListTile(
//                     title: Text(_addressSuggestions[index]['description']),
//                     onTap: () => _selectAddress(_addressSuggestions[index]['place_id']),
//                   ),
//                 ),
//               ),
//             const SizedBox(height: 20),
//             // --- Price Display and Button ---
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(16.0),
//                 child: Text('Final Price: ₹${_price.toStringAsFixed(2)}',
//                   textAlign: TextAlign.center,
//                   style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
//                 ),
//               ),
//             ),
//             const SizedBox(height: 20),
//             ElevatedButton(
//               onPressed: (_isPlacingOrder || (_customerLocation == null && _selectedTier == null)) ? null : _placeOrder,
//               style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
//               child: _isPlacingOrder ? const CircularProgressIndicator(color: Colors.white) : const Text('Place Order'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'package:pacpic/Views/order_status_screen.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:uuid/uuid.dart';


const String googleMapsApiKey = "AIzaSyBRaty5Cs4xkv1dgudw_mS0PYyMxms4HFQ";

class BookRideScreen extends StatefulWidget {
  const BookRideScreen({super.key});

  @override
  State<BookRideScreen> createState() => _BookRideScreenState();
}

class _BookRideScreenState extends State<BookRideScreen> {
  final _addressController = TextEditingController();
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  LatLng? _restaurantLocation;
  String? _restaurantName;

  String? _selectedTier;
  LatLng? _customerLocation;
  double? _distance;
  double _price = 0.0;
  bool _isPlacingOrder = false;
  bool _isOverDistanceLimit = false;

  List<dynamic> _addressSuggestions = [];
  Timer? _debounce;
  String _sessionToken = Uuid().v4();

  @override
  void initState() {
    super.initState();
    _fetchRestaurantDetails();
    _addressController.addListener(_onAddressChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _addressController.removeListener(_onAddressChanged);
    _addressController.dispose();
    super.dispose();
  }

  void _onAddressChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (_addressController.text.isNotEmpty) {
        _fetchAddressSuggestions(_addressController.text);
      } else {
        if (mounted) setState(() => _addressSuggestions = []);
      }
    });
  }

  Future<void> _fetchRestaurantDetails() async {
    final restaurantId = FirebaseAuth.instance.currentUser!.uid;
    final snapshot = await _db.child('restaurants/$restaurantId/profile').get();
    if (mounted && snapshot.exists) {
      final data = Map<String, dynamic>.from(snapshot.value as Map);
      _restaurantName = data['name'];
      _restaurantLocation = LatLng(
        data['location']['latitude'],
        data['location']['longitude'],
      );
    }
  }

  Future<void> _fetchAddressSuggestions(String input) async {
    final url = Uri.parse('https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$input&sessiontoken=$_sessionToken&key=$googleMapsApiKey');
    final response = await http.get(url);
    if (mounted && response.statusCode == 200) {
      setState(() {
        _addressSuggestions = json.decode(response.body)['predictions'];
      });
    }
  }

  Future<void> _selectAddress(String placeId) async {
    _addressController.removeListener(_onAddressChanged);

    final detailsUrl = Uri.parse('https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&sessiontoken=$_sessionToken&key=$googleMapsApiKey');
    final response = await http.get(detailsUrl);
    if (mounted && response.statusCode == 200) {
      final details = json.decode(response.body)['result'];
      final location = details['geometry']['location'];
      final customerLatLng = LatLng(location['lat'], location['lng']);

      await _getRouteDetails(customerLatLng);

      if (mounted) {
        setState(() {
          _addressController.text = details['formatted_address'];
          _addressSuggestions = [];
          _selectedTier = null;
          _sessionToken = Uuid().v4();
        });
      }
    }
    _addressController.addListener(_onAddressChanged);
  }

  Future<void> _getRouteDetails(LatLng customerLocation) async {
    if (_restaurantLocation == null) return;
    final url = Uri.parse('https://maps.googleapis.com/maps/api/directions/json?origin=${_restaurantLocation!.latitude},${_restaurantLocation!.longitude}&destination=${customerLocation.latitude},${customerLocation.longitude}&key=$googleMapsApiKey');
    final response = await http.get(url);
    final decodedResponse = json.decode(response.body);

    if (mounted && decodedResponse['routes'].isNotEmpty) {
      final leg = decodedResponse['routes'][0]['legs'][0];
      final distanceInKm = leg['distance']['value'] / 1000.0;

      setState(() {
        _customerLocation = customerLocation;
        _distance = distanceInKm;
        _price = _distance! * 25;
        _isOverDistanceLimit = distanceInKm > 5.0;
      });
    }
  }

  // --- THIS FUNCTION IS NOW FIXED ---
  void _placeOrder() async {
    setState(() { _isPlacingOrder = true; });
    final orderRef = _db.child('orders').push();

    // Create the data map for the order
    final Map<String, dynamic> orderData = {
      'restaurantId': FirebaseAuth.instance.currentUser!.uid,
      'restaurantName': _restaurantName,
      'restaurantLocation': {
        'latitude': _restaurantLocation!.latitude,
        'longitude': _restaurantLocation!.longitude
      },
      'price': _price,
      'status': 'pending',
      'riderId': null,
      'createdAt': ServerValue.timestamp,
    };

    // Conditionally add fields based on the order type
    if (_selectedTier != null) {
      orderData['orderType'] = 'tier';
      orderData['deliveryTier'] = _selectedTier;
    } else {
      orderData['orderType'] = 'exact_location';
      orderData['customerLocation'] = {
        'latitude': _customerLocation!.latitude,
        'longitude': _customerLocation!.longitude
      };
      orderData['distance'] = _distance;
    }

    await orderRef.set(orderData);

    if(mounted) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (ctx) => OrderStatusScreen(orderId: orderRef.key!),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canPlaceOrder = !_isPlacingOrder &&
        (_selectedTier != null || (_customerLocation != null && !_isOverDistanceLimit));

    return Scaffold(
      appBar: AppBar(title: const Text('Create New Delivery')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: _selectedTier,
              hint: const Text('Select a distance tier'),
              onChanged: (value) {
                setState(() {
                  _selectedTier = value;
                  _addressController.clear();
                  _addressSuggestions = [];
                  _customerLocation = null;
                  _distance = null;
                  _isOverDistanceLimit = false;
                  if (value == '1km') _price = 25.0;
                  else if (value == '2.5km') _price = 65.0;
                  else if (value == '5km') _price = 125.0;
                  else _price = 0.0;
                });
              },
              items: const [
                DropdownMenuItem(value: '1km', child: Text('Upto 1 km (₹25)')),
                DropdownMenuItem(value: '2.5km', child: Text('Upto 2.5 km (₹65)')),
                DropdownMenuItem(value: '5km', child: Text('Upto 5 km (₹125)')),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Text('OR', textAlign: TextAlign.center),
            ),
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Enter exact customer address',
                border: OutlineInputBorder(),
              ),
              onTap: () {
                setState(() {
                  _selectedTier = null;
                  _price = 0.0;
                  _isOverDistanceLimit = false;
                });
              },
            ),
            if (_addressSuggestions.isNotEmpty)
              SizedBox(
                height: 200,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _addressSuggestions.length,
                  itemBuilder: (context, index) => ListTile(
                    title: Text(_addressSuggestions[index]['description']),
                    onTap: () => _selectAddress(_addressSuggestions[index]['place_id']),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            if (_isOverDistanceLimit)
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(
                  "This location is over the 5km delivery limit.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text('Final Price: ₹${_price.toStringAsFixed(2)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: canPlaceOrder ? _placeOrder : null,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _isPlacingOrder ? const CircularProgressIndicator(color: Colors.white) : const Text('Place Order'),
            ),
          ],
        ),
      ),
    );
  }
}