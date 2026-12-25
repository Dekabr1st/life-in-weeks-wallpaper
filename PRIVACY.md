# What Weeks reads, writes and changes

[По-русски](#данные-и-разрешения) · [Home](README.md)

## macOS 1.12

| Action | What happens | Inspect the code |
| --- | --- | --- |
| Open Weeks | Reads local settings. A fresh profile starts with wallpaper updates off. | [Startup](macOS/main.swift) · [Weeks and Store](macOS/Model.swift) |
| Add a picture | Opens the system file picker. Decodes the selected file and prepares a local copy up to 4,096 pixels on the long edge. Saving the layout writes a PNG. | [LayoutDraft.add and save](macOS/Artwork.swift) · [Photo.decode](macOS/Photo.swift) |
| Mark a cell | Saves progress, calendar baselines and the last mark time to a JSON file. | [Store.change and commit](macOS/Model.swift) |
| Enable wallpaper | Renders PNG files and calls the macOS wallpaper API on the primary display or all displays. Later changes repeat this while enabled. | [Panel](macOS/main.swift) · [updateDesktop and updateScreen](macOS/Model.swift) |
| Quit | Stops the menu bar app. macOS keeps the wallpaper you set. | [Panel and Delegate](macOS/main.swift) |

The app has no network client, account, telemetry, advertising SDK, background updater, login item or privileged helper. It does not ask to read the screen, camera, microphone, contacts or location. Accessibility labels describe controls for assistive technology. They do not give Weeks control over other apps.

The Mac build is **not sandboxed**. These statements describe the source in this release. They are not operating system restrictions or an independent security audit. Standard macOS checks can still appear when launching a downloaded app or accessing protected files. [App metadata](macOS/Info.plist) · [Build commands](macOS/build.command)

## Storage and removal

The language choice is stored in macOS user preferences (interfaceLanguage) or in language.txt in the Windows data folder.

- Mac data lives in `~/Library/Application Support/Недели/`. The Windows preview uses `%LOCALAPPDATA%\Weeks\`. The two formats differ.
- The folder contains settings, typed captions, marks, imported images and wallpaper files. These are ordinary local files. Backups and anyone with access to the folder may be able to read them.
- Removing a photo from the layout may leave it visible in a previous wallpaper file. Older Mac wallpapers are retained because other Spaces may still use them. The folder can grow over time.
- To remove local data, quit Weeks, change wallpapers for affected desktops and displays, then remove the app’s data folder. Back it up first if you want to keep your progress. Original photos selected elsewhere are left alone.

## Verify the download

Compare the SHA-256 value of your download with the one in [the release notes](CHANGELOG.md). This checks that the bytes match the listed archive. It cannot establish who built it or prove safety.

```sh
shasum -a 256 Weeks-1.12-macOS.zip
```

You can [build from source](README.md#build-from-source) instead. The Mac version uses Apple frameworks and Swift. The release is ad hoc signed, with no Apple Developer ID or notarization.

## Windows preview

The Windows code uses a local [file picker](Windows/Editor.cs), [image processing](Windows/Artwork.cs) and [IDesktopWallpaper](Windows/Desktop.cs). It includes a [separate UI test](Windows/UiCheck.cs) that uses a temporary folder. Windows desktop testing is still pending. Build tools can download dependencies. The app itself contains no update or analytics client.

## Данные и разрешения

При первом запуске установка обоев выключена. Приложение читает [локальные настройки](macOS/Model.swift). Фотографии добавляются через [системное окно выбора файлов](macOS/Artwork.swift). При сохранении программа записывает [копии в PNG](macOS/Photo.swift). После нажатия «Установить обои» она создаёт изображение для выбранных экранов и передаёт его в [системный API обоев](macOS/Model.swift). При следующих изменениях фон обновляется.

В коде приложения нет сетевого клиента, аналитики, рекламы, автозагрузки, фонового обновления или помощника с правами администратора. Приложение не запрашивает запись экрана, доступ к камере, микрофону, геопозиции или управление другими программами. Системные предупреждения при запуске или выборе защищённых файлов всё же возможны.

Сборка Mac работает вне App Sandbox. Здесь описано проверяемое поведение кода версии 1.12. Это не гарантия безопасности или независимый аудит. [Параметры приложения](macOS/Info.plist) · [Сценарий сборки](macOS/build.command)

Выбор языка хранится в пользовательских настройках macOS или в файле language.txt в папке приложения на Windows. Настройки, подписи, время последней отметки, копии фотографий и готовые обои хранятся в обычных файлах. На Mac это папка `~/Library/Application Support/Недели/`, в предварительной версии Windows — `%LOCALAPPDATA%\Weeks\`. Не публикуйте эти папки и их содержимое в отчётах об ошибках.

Старые обои на Mac могут оставаться на диске, в том числе после удаления картинки из редактора. Они могут использоваться на других рабочих столах. Чтобы удалить данные, закройте приложение, смените фон на всех нужных экранах и рабочих столах, затем удалите папку данных. Если хотите сохранить прогресс, сначала сделайте резервную копию.
