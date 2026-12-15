# 고양이 이삿짐센터 (Cat Moving Center)

Flutter로 만드는 아늑한 고양이 게임입니다.

## 지금 있는 것
- 타이틀 화면: 화면을 터치하면 시작
- 메인 화면: 가운데 인형집 안을 고양이가 돌아다니고, 가구 위에 올라가거나 방석에서 잠을 잡니다
- 고양이를 꾹 잡고 끌면 들어 올려서 원하는 곳에 내려놓을 수 있어요 (가구 위에 놓으면 그 위에 앉아요). 톡 치면 좋아해요
- 가구 탭: 샘플 가구 6종을 끌어서 집에 놓고, 놓은 가구를 끌어서 옮기거나 패널로 끌어 내려 보관
- 하단 바: 가구 25% · 이사 시작! 50% · 상점 25% (이사 시작!과 상점은 준비 중 화면)

아트 방향은 [docs/ART_CONCEPT.md](docs/ART_CONCEPT.md)에 있습니다.

## 빌드
GitHub Actions(`.github/workflows/build-apk.yml`)가 푸시할 때마다 테스트를 돌리고 release APK를 결과물로 올립니다.

```
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
