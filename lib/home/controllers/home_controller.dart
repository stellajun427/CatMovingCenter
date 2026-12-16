import 'package:flutter/foundation.dart';
import '../models/home_model.dart';
import '../services/home_service.dart';

class HomeController extends ChangeNotifier {
  final HomeService _service;

  HomeController({HomeService? service})
      : _service = service ?? HomeService();

  HomeModel _state = const HomeModel();
  bool _isLoading = false;

  HomeModel get state => _state;
  bool get isLoading => _isLoading;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      _state = await _service.fetchInitialData();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void incrementCount() {
    _state = _service.increment(_state);
    notifyListeners();
  }
}
