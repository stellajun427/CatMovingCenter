import '../models/home_model.dart';

class HomeService {
  Future<HomeModel> fetchInitialData() async {
    // TODO: API 통신 또는 로컬 저장소 조회 로직 구현
    return const HomeModel();
  }

  HomeModel increment(HomeModel current) {
    return current.copyWith(count: current.count + 1);
  }
}
