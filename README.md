# z2flowPC v1.3.2 — Flowseal + bol-van/zapret2 Manager для Windows

Консольный менеджер, конструктор гибридных стратегий и автообновлятор ядра [bol-van/zapret2](https://github.com/bol-van/zapret2) (`winws2.exe`) с полной поддержкой стратегий, списков, фейков и Lua-скриптов [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) для Windows 10/11 (x64).

Является ПК-аналогом роутерного [z2flow](https://github.com/RiderFyCfy/z2flow): единая понятная структура меню (7 разделов), умная автопроверка флагов провайдера (`:ip_id=zero` и `wssize`) перед обрезкой, автоматическая сборка гибрида в «Автонастройке в 1 клик», проверка и автопочинка Steam (11 доменов), 11-целевой тест с живым видео YouTube (`VID`) и UDP-пакетами (`UDP`), приоритетные списки обхода/исключений без конфликтов и проверка обновлений `zapret2` без лимитов GitHub API.

---

## Быстрая установка (PowerShell в 1 команду)

Откройте PowerShell и выполните:

```powershell
irm https://raw.githubusercontent.com/RiderFyCfy/z2flowPC/main/install.ps1 | iex
```

Установщик запросит права администратора, установит `z2flowPC` в `C:\z2flowPC`, создаст ярлык на рабочем столе и сразу запустит меню.

> Чтобы установить в другую папку (без кириллицы и вне OneDrive):
> ```powershell
> $env:Z2FLOWPC_DIR = "D:\z2flowPC"; irm https://raw.githubusercontent.com/RiderFyCfy/z2flowPC/main/install.ps1 | iex
> ```

### Ручная установка

1. Скачайте репозиторий (или нажмите **Code → Download ZIP**) и распакуйте, например, в `C:\z2flowPC`.
2. Запустите **`z2flowPC.bat`** (права администратора запросятся автоматически).
3. Выберите **`1. Автоматическая настройка`** — скрипт сам скачает актуальный `winws2.exe` + `WinDivert` от `bol-van`, синхронизирует стратегии/листы/фейки Flowseal, проверит стратегии и установит службу `zapret`.

---

## Главное меню (7 понятных разделов)

```text
 1. Автонастройка в 1 клик (гибрид + тест флагов + YouTube/Discord/Steam)
 2. Починить YouTube / Discord / Steam / Всё (быстрое восстановление)
 3. Выбрать стратегию вручную и управление службой
 4. Проверка работы, Steam, флаги провайдера и сборка гибрида
 5. Настройки обхода (видео YouTube, игры, сайты, защита пакетов)
 6. Мои сайты и IP (добавить в обход или в исключения)
 7. Обновления, бэкап и управление zapret2
 0. Выход
```

---

## Ключевые возможности

### Автопроверка обновлений при каждом открытии окна (`v1.3.2`)
- При каждом открытии `z2flowPC` сразу проверяет актуальные версии самого `z2flowPC` и ядра `zapret2` (`bol-van/zapret2`).
- Если вышла новая версия — сразу выводит предупреждение и спрашивает **`Обновить сейчас? [y/n]`**; при ответе `y` скачивает обновление, проверяет синтаксис и автоматически перезапускает окно уже в новой версии (отключается флагом `-NoUpdateCheck` или в `п. 5 -> п. 8`).

### Автоочистка других сборок zapret / GoodbyeDPI (`v1.3.1`)
- При установке (`install.ps1`), автонастройке (`-Auto`), тестах и применении стратегии `z2flowPC` автоматически закрывает сторонние процессы (`winws.exe`, `winws2.exe`, `goodbyedpi.exe`, `ciadpi.exe` и окна `.bat` из других папок вроде `zapret-discord-youtube-*`) и убирает их из автозапуска (службы Windows, `HKCU/HKLM Run`, папки `Startup`, Планировщик задач, а также зависший драйвер `WinDivert` из чужой папки), не удаляя сами файлы пользователя.
- Также доступна ручная команда `z2flowPC.bat -CleanOthers` и проверка в `-Doctor`.

### Автопроверка флагов провайдера (`:ip_id=zero` и `wssize`) перед обрезкой (`v1.3.0`)
- Скрипт **не режет `:ip_id=zero` вслепую**: сначала запускает живой A/B-тест (с `:ip_id=zero` vs без него на `YouTube`, живом `*.googlevideo.com`, `Discord` и `PortWatch`) и тест `wssize` (`-ProbeFlags` / `п. 5 -> п. 5`).
- Если на вашем провайдере `:ip_id=zero` работает нормально — оригинальные флаги Flowseal сохраняются (`StripIpIdZero=false`); если провайдер их режет — автообрезка включается автоматически.

### Умная проверка и автопочинка Steam (`-FixSteam` / `п. 2 -> п. 3` / `п. 4 -> п. 3`)
- Проверяет **11 доменов Steam** (Магазин, Сообщество/профили, API, Авторизация, Cloudflare CDN `>16 КБ`, Fastly обложки/аватары/CSS/JS `>16 КБ`, Akamai CDN, Мастерская/скриншоты).
- Автоматически переключает проблемные или медленные домены (`ИСКЛЮЧЕНИЯ -> приоритетный ОБХОД` или наоборот), проверяет результат и откатывает правку, если улучшений нет.

### Автонастройка в 1 клик (`п. 1` / `-Auto`) — сразу собирает гибрид и проверяет всё
- Обновляет ядро `zapret2` и ресурсы Flowseal, проверяет флаги провайдера (`:ip_id=zero` и `wssize`), тестирует стратегии по **11 целям** (`YT`, `IMG`, `VID`, `DC`, `CDN`, `FIL`, `UDP`, `CF-87K`, `PW`, `EU`, `RU`), **сразу собирает гибрид `custom (HYBRID BEST).bat`**, а в конце проверяет и дочинивает **YouTube + видео**, **Discord + голос UDP** и **Steam**.

### Проверка и обновление ядра `zapret2` (`bol-van/zapret2`)
- Автоматически определяет точную локальную версию `winws2.exe` (напрямую из бинарника) и сравнивает её с последним релизом [bol-van/zapret2](https://github.com/bol-van/zapret2/releases/latest) через HTTP-редирект (**без лимитов GitHub API**).
- При выходе новой версии показывает уведомление прямо в шапке главного меню.
- Обновление в 1 клик (`п. 7 -> п. 1` или `-UpdateZapret2`): безопасно останавливает службу и драйвер `WinDivert`, скачивает официальные `winws2.exe`, `WinDivert.dll`, `WinDivert64.sys`, `cygwin1.dll` и базовые Lua-скрипты из [bol-van/zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle), проверяет PE-заголовок, обновляет файлы и восстанавливает службу.
- Отдельно обновляет стратегии, листы, `.bin`-фейки и Lua-помощники из [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) одним ZIP-архивом (`п. 7 -> п. 2`), не затирая ваши `custom*.bat` и `ACTIVE_*.bin`.

### Расширенный тест на 11 целей и конструктор гибрида (`custom (HYBRID BEST).bat`)
- Во время бенчмарка проверяет **11 целей** (`YT`, `IMG`, живой видеосервер `VID` `*.googlevideo.com`, `DC`, `CDN`, `FIL`, голосовые/игровые UDP-пакеты `UDP` STUN `3478/19302`, `CF-87KB`, `PortWatch`, `EU`, `Ya.ru`) и считает баллы/задержку отдельно для 3 групп: **YouTube и видео**, **Discord и голос** и **Сайты/CDN/Игры**.
- Собирает единую стратегию `custom (HYBRID BEST).bat` из лучших блоков каждого направления, добавляет оптимизированный профиль **Discord Voice** (`19294-19344,50000-65535`, `ip_ttl=4`) и **GameFilter UDP** (`quic_4pda + ACTIVE_GAME`, `ip_ttl=3`), после чего проверяет собранный гибрид на всех 11 целях.

### Быстрая починка YouTube / Discord / Steam / Всё (`п. 2` или `-FixYoutube`, `-FixDiscord`, `-FixSteam`, `-FixAll`)
- **Починить видео YouTube:** определяет живые видеосерверы `*.googlevideo.com` вашего провайдера, перебирает профили (`multisplit`, `multidisorder`, `hostfakesplit`, `ws-hfs`, `ws-disorder`, `ws-fake`, `disabled`), при необходимости проверяет отключение `:ip_id=zero` и сразу активирует рабочий профиль.
- **Починить Discord:** проверяет `discord.com`, `cdn.discordapp.com`, вложения и голосовой `UDP STUN (3478/19302)`, подбирая и применяя рабочую стратегию.
- **Починить Steam:** проверяет 11 доменов Steam и автоматически добавляет нужные в обход или убирает в исключения.
- **Починить ВСЁ сразу:** комплексно восстанавливает Discord, YouTube и Steam в 1 клик.

### Умные списки доменов и IP (`п. 6`)
- Принимает домены, полные URL (`https://...`), IPv4 и CIDR-подсети (`1.2.3.0/24`).
- **Авторазрешение конфликтов:** добавление адреса в обход автоматически удаляет его из исключений (и наоборот).
- **Приоритетный профиль `User_Bypass`:** ваши домены и IP из списка обхода срабатывают выше общих исключений (даже если родительская зона есть в `list-exclude-user.txt`).
- Обновление кураторского списка исключений (`п. 7 -> п. 3`) объединяет его с вашими личными исключениями и уважает ваш список обхода.

### Игры, тесты, пробив и диагностика (`п. 4` и `п. 5`)
- **Обход для игр:** режимы `disabled / tcp / udp / all`, настраиваемые диапазоны портов (с защитой портов Discord), выбор UDP-стратегии (`flowseal`, `quic_ttl3`, `stun_d2`) и быстрая замена активных фейков `ACTIVE_DISCORD_UDP.bin` / `ACTIVE_GAME_UDP.bin`.
- **Тесты:** универсальный тест игр (EU-узлы + порт `:8443` + Cloudflare 87 КБ + UDP STUN `3478/19302` + ICMP), тест Google & `*.googlevideo.com`, пробив любого домена или `IP:порт` (Напрямую vs Обычная vs Игровая с добавлением в обход/исключения в 1 клик).
- **Диагностика (`-Doctor`):** проверка BFE, TCP Timestamps, системного прокси, DoH, `hosts`, конфликтующих служб (`GoodbyeDPI`, `winws1`, AdGuard, Killer, Intel Connectivity, VPN), зависшего `WinDivert` и очистка кэша Discord.
- **Бэкап и восстановление (`п. 7 -> п. 5`):** сохраняет настройки, списки, стратегии, Lua и активные фейки в ZIP-архив в папке `backups\`.

---

## CLI-команды (без интерактивного меню)

Все параметры можно передавать напрямую в `z2flowPC.bat` или `z2flowPC.ps1`:

```powershell
z2flowPC.bat -Auto                        # Автонастройка в 1 клик (гибрид + флаги + YT/DC/Steam)
z2flowPC.bat -FixYoutube                  # Быстрая починка YouTube (*.googlevideo.com)
z2flowPC.bat -FixDiscord                  # Быстрая починка Discord (Web/CDN/Файлы/Голос)
z2flowPC.bat -FixSteam                    # Проверка и автопочинка Steam (11 доменов: обход/исключения)
z2flowPC.bat -FixBoth                     # Комплексная починка YouTube + Discord
z2flowPC.bat -FixAll                      # Комплексная починка YouTube + Discord + Steam
z2flowPC.bat -ProbeFlags                  # Автопроверка флагов провайдера (:ip_id=zero и wssize)
z2flowPC.bat -Apply "general (EXP).bat"   # Сконвертировать и запустить стратегию
z2flowPC.bat -Hybrid                      # Собрать гибрид из 8 популярных стратегий
z2flowPC.bat -Hybrid -HybridMode full     # Собрать гибрид из ВСЕХ стратегий Flowseal
z2flowPC.bat -Status                      # Статус службы, версии zapret2 и параметры
z2flowPC.bat -List                        # Список доступных стратегий
z2flowPC.bat -Games                       # Проверка EU-узлов, высоких портов и UDP STUN
z2flowPC.bat -Google                      # Проверка сервисов Google и *.googlevideo.com
z2flowPC.bat -Probe example.com           # Пробив домена или IP[:порт]
z2flowPC.bat -AddBypass example.ru        # Добавить домен или IP/CIDR в приоритетный обход
z2flowPC.bat -AddExclude 1.2.3.4          # Добавить домен или IP/CIDR в исключения
z2flowPC.bat -UpdateZapret2               # Обновить ядро zapret2 (winws2.exe + WinDivert)
z2flowPC.bat -UpdateFlowseal              # Обновить стратегии, листы, фейки и Lua Flowseal
z2flowPC.bat -UpdateExclude               # Обновить список исключений с GitHub
z2flowPC.bat -UpdateSelf                  # Обновить сам z2flowPC с GitHub
z2flowPC.bat -CleanOthers                 # Закрыть другие сборки zapret/GoodbyeDPI и убрать из автозапуска
z2flowPC.bat -Doctor                      # Диагностика ПК и конфликтов
z2flowPC.bat -Restart                     # Перезапустить службу zapret
z2flowPC.bat -Stop                        # Остановить службу и winws2.exe
z2flowPC.bat -Remove                      # Полностью удалить службу zapret и драйвер WinDivert
z2flowPC.bat -Help                        # Справка по CLI-параметрам
```

---

## Примечание про антивирусы и WinDivert

`winws2.exe` использует официальный подписанный драйвер перехвата пакетов `WinDivert64.sys`. Некоторые антивирусы (включая Защитник Windows) могут ложно срабатывать на инструменты модификации трафика (`WinDivert`). Рекомендуется добавить папку установки (`C:\z2flowPC`) в исключения антивируса и не размещать её внутри OneDrive или путей с кириллицей.

---

## Требования

- Windows 10 / 11 (x64)
- Встроенный PowerShell 5.1+ (дополнительные зависимости не требуются)
- Права Администратора (для установки службы `zapret` и загрузки `WinDivert64.sys`)

---

## Благодарности

- [bol-van/zapret2](https://github.com/bol-van/zapret2) и [bol-van/zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle) — ядро `winws2.exe` и Windows-сборки
- [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) — стратегии, списки, фейки и Lua-скрипты
- [RiderFyCfy/z2flow](https://github.com/RiderFyCfy/z2flow) — версия для роутеров OpenWrt
