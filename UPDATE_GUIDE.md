# AXIS VOID — UPDATE & APK SIGNING GUIDE

## 1. Постоянный applicationId и версии

- **applicationId (не менять между этапами):** `com.axisvoid.runner`
- **versionCode:** автоматически увеличивается на каждой сборке (`github.run_number`).
- **versionName:** автоматически формируется как `0.2.<run_number>`.

## 2. Как обновлять игру поверх старой версии

Android обновляет APK **без удаления приложения и без потери сохранений**, только если:

1. Старый и новый APK подписаны **одним и тем же постоянным ключом**.
2. `versionCode` нового APK **выше** предыдущего.

## 3. Настройка постоянного ключа (GitHub Secrets)

Создайте один раз постоянный keystore (вне репозитория!):

```bash
keytool -genkey -v -keystore axis_void_release.keystore -alias axisvoid -keyalg RSA -keysize 2048 -validity 10000
base64 -w 0 axis_void_release.keystore > keystore.b64
```

В GitHub репозитории (**Settings → Secrets and variables → Actions**) добавьте:

- `ANDROID_KEYSTORE_BASE64` — содержимое `keystore.b64`
- `ANDROID_KEYSTORE_ALIAS` — `axisvoid`
- `ANDROID_KEYSTORE_PASSWORD` — ваш пароль

Пока эти секреты не заданы, CI честно помечает сборку в **Summary** как `TEMPORARY DEBUG KEY` — гарантированное обновление поверх старой версии без удаления начнёт работать сразу после добавления постоянного ключа.
