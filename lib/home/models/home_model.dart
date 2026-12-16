class HomeModel {
  final String title;
  final int count;

  const HomeModel({
    this.title = 'Home',
    this.count = 0,
  });

  HomeModel copyWith({
    String? title,
    int? count,
  }) {
    return HomeModel(
      title: title ?? this.title,
      count: count ?? this.count,
    );
  }
}
