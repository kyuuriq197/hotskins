# HotSkins

HotSkins превращает фото в графические файлы оформления карты Wallet и
позволяет сохранить их через системный выбор файлов iOS. Обычная сборка
**не изменяет карты Apple Wallet**.

## Обычный sandbox iOS и доступ к Wallet

`Hotd0gShim.h/.m` и `HDWallet.h/.m` остаются в репозитории, но исключены из
обычной цели приложения `Skins`. Bridging Header также не подключён к этой
цели. Приложение не компилирует и не линкует shim Hotd0g, не запрашивает
специальные entitlements и не обращается к приватным файлам Wallet.

Обычное iOS-приложение не может читать или записывать
`/private/var/mobile/Library/Passes/Cards`. Apple Developer, Development,
Distribution и действующие Enterprise-сертификаты не предоставляют такого
доступа; подпись через Feather, KSign или другой инструмент переподписи не
меняет sandbox приложения. Поэтому в этой сборке недоступны поиск карт,
замена их оформления и сброс кэша. Успешная операция с Wallet не
имитируется.

Генератор фото продолжает работать: он создаёт PNG- и PDF-файлы скина и
позволяет экспортировать их в Files. Это не устанавливает их в Wallet.

## Требования

- macOS с Xcode 16 или новее
- iOS 17 или новее, iPhone
- Уникальный Bundle Identifier и действующие сертификат и provisioning
  profile для подписанной установки

## Сборка unsigned Release IPA

Unsigned IPA предназначена для последующей подписи собственной identity и
подходящим provisioning profile:

```bash
cd HotSkin
BUNDLE_ID=com.yourcompany.hotskins BUILD_MODE=unsigned ./build-ipa.sh
```

Bundle ID по умолчанию — `com.kyuuriq197.hotskins`; замени его на identifier,
зарегистрированный для твоей Apple Developer team. Скрипт собирает Release
для generic iOS device, упаковывает `Payload/Skins.app`, проверяет ZIP и
структуру приложения и явно сообщает, что результат не подписан. Файл:
`HotSkin/build/Skins-Release-unsigned.ipa`.

Unsigned IPA нельзя установить напрямую. Для подписи нужен provisioning
profile, выданный для того же Bundle ID. Не добавляй entitlements, которые
этот профиль не разрешает.

## Сборка и экспорт подписанной Release IPA через Xcode

Для локальной подписи Xcode должен быть настроен на учётную запись с нужными
сертификатами и профилями:

```bash
cd HotSkin
BUNDLE_ID=com.yourcompany.hotskins \
TEAM_ID=ABCDE12345 \
BUILD_MODE=signed \
EXPORT_METHOD=development \
./build-ipa.sh
```

Допустимые `EXPORT_METHOD`: `development`, `ad-hoc`, `app-store-connect` и
`enterprise`. Выбери тип и provisioning profile для нужного способа
распространения. Например, Enterprise-экспорт требует действующего
корпоративного Enterprise membership и соответствующего In-House профиля.
Скрипт называет IPA подписанной только после успешного экспорта Xcode и
проверки `codesign`.

Для сборки в Xcode открой `Skins.xcodeproj`, задай Bundle ID, принадлежащий
твоей команде, выбери team в **Signing & Capabilities** и собери или
архивируй схему **Skins**. В проекте включена automatic signing; team,
identity, profile и entitlements не зашиты.

## GitHub Actions

`.github/workflows/build-ipa.yml` собирает и проверяет unsigned Release IPA
при push, pull request или ручном запуске workflow и загружает её как
artifact `HotSkins-unsigned-Release-IPA`. Workflow не хранит данные для
подписи. Подписывать релиз нужно в Xcode с учётной записью и provisioning
profile пользователя.

## Файлы проекта

- `Sources/ContentView.swift` — выбор фото, генерация и явное описание
  ограничения доступа к Wallet
- `Sources/SkinRenderer.swift` — генерация PNG/PDF из фото
- `Sources/SkinExportPicker.swift` — системный экспорт через Files
- `Sources/HDWallet.h/.m` и `Sources/Hotd0gShim.h/.m` — исходники сохранены,
  но не входят в обычную app target
- `Sources/BridgingHeader.h` — исходник сохранён, но target его не подключает

`Skins.ipa` в репозитории — ранее созданный unsigned-архив с Bundle ID
`com.mak5er.hotskin`; скрипт сборки его не читает и не использует. Для
тестирования и распространения используй новый artifact.

## Лицензия

`Hotd0gShim.h/.m` содержит сторонний код под GPL-3.0-or-later. Перед
распространением исходников ознакомься с лицензией в заголовке файла и
лицензионными условиями репозитория.
