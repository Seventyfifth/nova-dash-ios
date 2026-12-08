# NOVA DASH — Native iOS Game (SwiftUI + SpriteKit)

Неоновая аркадная экшен-игра с замедлением времени, рикошетами, комбо-цепочками, 10 roguelite-усилениями, боссами каждые 5 волн, Taptic Engine вибрацией и процедурным синтезатором на `AVAudioEngine`.

## Автоматическая сборка `.ipa` (без Mac)
1. Загрузите содержимое этой папки в репозиторий GitHub (включая `.github/workflows/build-ipa.yml`).
2. Откройте вкладку **Actions** → дождитесь завершения **Build NovaDash IPA** (2–3 минуты).
3. Скачайте артефакт **`NovaDash-IPA`**, распакуйте архив и получите готовый **`NovaDash.ipa`**.
4. Установите `NovaDash.ipa` на iPhone по USB-кабелю через **Sideloadly** (или AltStore / SideStore).

## Локальная сборка на Mac (Xcode)
```bash
brew install xcodegen
xcodegen generate
open NovaDash.xcodeproj
```
Выберите ваш iPhone в Xcode и нажмите `Cmd + R`.
