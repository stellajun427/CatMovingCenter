---
name: stella-mvc
description: Flutter 프로젝트를 기능(Feature) 단위의 Model-Service-Controller(MVC) 폴더 구조로 초기화하거나, 지정한 상위 폴더 아래에 새 기능의 MVC 모듈을 생성한다.
allowed-tools: Read, Write, Edit, Glob, Bash(mkdir *), Bash(flutter analyze)
---

# Flutter Feature-First MVC 생성기 (`/taylor-mvc`)

기능(Feature) 폴더 아래에 `models`, `services`, `controllers`, `views` 계층을 독립적으로 구성한다. 다른 전역 규칙보다 본 스킬의 Feature-First 디렉토리 구조를 최우선으로 따른다.

## 1. 인자(`$ARGUMENTS`) 파싱 및 경로 결정  사용자가 전달한 `$ARGUMENTS`를 분석해 **생성 대상 경로(`target_dir`)**와 **기능명(`snake_name`, `PascalName`)**을 결정한다.

1. **인자가 비어 있는 경우**
   - `target_dir`: `lib/home`
   - `snake_name`: `home` / `PascalName`: `Home`
2. **단일 기능명만 전달된 경우** (예: `/taylor-mvc chat`)
   - `target_dir`: `lib/chat`
   - `snake_name`: `chat` / `PascalName`: `Chat`
3. **슬래시(`/`)가 포함된 경로로 전달된 경우** (예: `/taylor-mvc features/chat` 또는 `/taylor-mvc lib/features/chat`)
   - 앞에 `lib/`가 없으면 `lib/`를 붙인다 → `target_dir`: `lib/features/chat`
   - 마지막 경로명을 기능명으로 추출한다 → `snake_name`: `chat` / `PascalName`: `Chat`
4. **기능명과 상위 폴더가 공백으로 구분된 경우** (예: `/taylor-mvc chat features` 또는 `/taylor-mvc chat lib/features`)
   - 두 번째 인자를 상위 폴더로 결합한다 → `target_dir`: `lib/features/chat`
   - `snake_name`: `chat` / `PascalName`: `Chat`

※ 디렉토리 생성 전에 실제 생성될 전체 경로(`target_dir`)를 한 줄로 출력한 뒤 즉시 작업을 진행한다.

## 2. 실행 절차

1. **디렉토리 생성**
   `{{target_dir}}` 하위에 다음 4개 디렉토리를 생성한다. (`lib/` 루트 바로 아래에 `models`, `pages` 등을 직접 만들지 않는다.)
   - `{{target_dir}}/models`
   - `{{target_dir}}/services`
   - `{{target_dir}}/controllers`
   - `{{target_dir}}/views`

2. **템플릿 기반 파일 생성**
   `templates/` 디렉토리의 4개 템플릿 파일을 읽고 `{{snake_name}}`, `{{PascalName}}` 변수를 치환하여 파일을 생성한다.
   - `templates/model.dart.tmpl` → `{{target_dir}}/models/{{snake_name}}_model.dart`
   - `templates/service.dart.tmpl` → `{{target_dir}}/services/{{snake_name}}_service.dart`
   - `templates/controller.dart.tmpl` → `{{target_dir}}/controllers/{{snake_name}}_controller.dart`
   - `templates/page.dart.tmpl` → `{{target_dir}}/views/{{snake_name}}_page.dart`

3. **`lib/main.dart` 정리 (초기화 시에만 수행)**
   - `lib/main.dart`에 `flutter create`로 생성된 기본 카운터 코드(`MyHomePage`, `_MyHomePageState`)가 남아 있는 경우에만 이를 제거한다.
   - `{{target_dir}}`에서 맨 앞의 `lib/`를 제거한 상대 경로(예: `home` 또는 `features/home`)를 사용해 `import '<relative_dir>/views/{{snake_name}}_page.dart';`를 추가하고, `MyApp`의 `home`을 `const {{PascalName}}Page()`로 연결한다.
   - 이미 커스텀 화면이 구성된 기존 프로젝트에 새 기능을 추가하는 경우 `lib/main.dart`는 수정하지 않는다.

4. **아키텍처 엄수 규칙**
   - `Service` 파일에는 절대 `package:flutter/material.dart`, `package:flutter/widgets.dart`, `BuildContext`를 import하거나 참조하지 않는다.
   - `View` 파일에는 비즈니스 로직과 `setState()`를 사용하지 않으며, 상태 갱신은 `ListenableBuilder`로 처리한다.

5. **정적 분석 검증**
   - `flutter analyze`를 실행해 import 경로 오류나 린트 경고가 없는지 확인하고 문제가 있으면 즉시 수정한다.