# GRAVITY SHIFT: ESCAPE THE NULL

3D-раннер для Android на Godot 4.3 (GDScript). Игрок автоматически бежит вперёд и меняет гравитацию: пол, левая стена, потолок, правая стена. Персонаж физически падает на соседнюю поверхность, а не просто вращает камеру.

**Статус: Stage 1 из 6** (прототип механики). THE NULL, процедурная генерация, биомы, звук, прогрессия и AAB пока не реализованы.

## Обязательные документы проекта

- [`VISUAL_QUALITY_SPEC.md`](VISUAL_QUALITY_SPEC.md): требования к финальному визуальному качеству и ассетам.
- [`LOCALIZATION_SPEC.md`](LOCALIZATION_SPEC.md): мультиязычность (English + Русский, расширяемо).

Все новые функции и материалы должны им соответствовать. К следующему этапу переходим только после подтверждения владельца проекта.

## Управление

- Касание левой половины экрана (или `A` / стрелка влево): гравитация влево.
- Касание правой половины (или `D` / стрелка вправо): гравитация вправо.
- Кнопка в правом верхнем углу: временный переключатель языка (позже его заменит экран Settings).
- После крушения или финиша касание запускает заново.

## Локализация

Все строки интерфейса лежат в `localization/*.po` и берутся через `tr("КЛЮЧ")`. Список языков: `localization/languages.json`. Выбранный язык сохраняется на устройстве. Подробности и порядок добавления нового языка в `LOCALIZATION_SPEC.md`.

## Структура

| Путь | Назначение |
|---|---|
| `scripts/core/gravity_sim.gd` | Симуляция: гравитация, коллизии, смерть (без зависимости от сцены, без текста) |
| `scripts/core/track_data.gd` | Тестовая трасса: панели, барьеры, провалы |
| `scripts/core/save_store.gd` | Локальное сохранение (рекорд, язык) с восстановлением после повреждения файла |
| `scripts/core/locale_manager.gd` | Реестр языков поверх TranslationServer |
| `scripts/view/` | Геометрия трассы, модель героя, камера |
| `scripts/ui/hud.gd` | HUD и ввод |
| `scripts/main.gd` | Связывает симуляцию, сцену и локализацию |
| `localization/` | Файлы переводов и манифест языков |
| `tests/` | Автотесты (headless) и пилот-бот |
| `tools/` | Проверка структуры и ресурсов для CI |

## Тесты

```
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/run_locale_test.gd
godot --headless --path . --script res://tests/run_scene_test.gd
```

## Сборка

### Через GitHub Actions

Каждый push в `main` или `stage-*` запускает `.github/workflows/ci.yml`: проверка структуры, проверка GDScript, автотесты, проверка ресурсов, экспорт debug APK. APK лежит в артефакте `gravity-shift-debug-apk` на странице запуска (Actions, нужный запуск, Artifacts). Текстовые логи шагов публикуются в ветку `ci-report`.

### Локально

1. Godot 4.3 и export templates 4.3.
2. Android SDK (platform-tools, build-tools 34.0.0, platform android-34), JDK 17, debug keystore в настройках редактора.
3. `godot --headless --path . --import`
4. `godot --headless --path . --export-debug "Android" build/gravity-shift-debug.apk`

## Установка на телефон

Скачайте APK из артефакта, откройте на телефоне и разрешите установку из неизвестных источников. Это debug-сборка, подписанная временным ключом.

## Безопасность

Ключи и пароли в репозитории не хранятся. Debug-keystore создаётся на раннере при каждой сборке. Release-подпись (Stage 6) должна идти через GitHub Secrets.
