# z2flowPC v1.1.0 — Flowseal + bol-van/zapret2 Manager для Windows

Консольный менеджер, конструктор гибридных стратегий и автообновлятор ядра [bol-van/zapret2](https://github.com/bol-van/zapret2) (`winws2.exe`) с полной поддержкой стратегий, списков, фейков и Lua-скриптов [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) для Windows 10/11 (x64).

Является ПК-аналогом роутерного [z2flow](https://github.com/RiderFyCfy/z2flow): единая логика меню (6 разделов), единый формат гибридных стратегий, приоритетные списки обхода/исключений без конфликтов, улучшенный профиль YouTube `ws-hfs` и проверка обновлений `zapret2` без лимитов GitHub API.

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

## Главное меню (7 компактных разделов)

```text
 1. Автоматическая настройка (в 1 клик: zapret2 + подбор лучшей)
 2. Управление службой и выбор стратегии (Flowseal / Гибрид)
 3. Быстрая починка: YouTube / Discord / Оба
 4. Тесты, сборка своей гибридной стратегии и диагностика
 5. Настройки обхода и игр (GameFilter, IPSet, YouTube, Фейки)
 6. Мои домены и IP (список обхода и список исключений)
 7. Сервис и обновления (ядро zapret2, Flowseal, бэкап, z2flowPC)
 0. Выход
```

---

## Ключевые возможности

### Проверка и обновление ядра `zapret2` (`bol-van/zapret2`)
- Автоматически определяет точную локальную версию `winws2.exe` (напрямую из бинарника) и сравнивает её с последним релизом [bol-van/zapret2](https://github.com/bol-van/zapret2/releases/latest) через HTTP-редирект (**без лимитов GitHub API**).
- При выходе новой версии показывает уведомление прямо в шапке главного меню.
- Обновление в 1 клик (`п. 6 -> п. 1` или `-UpdateZapret2`): безопасно останавливает службу и драйвер `WinDivert`, скачивает официальные `winws2.exe`, `WinDivert.dll`, `WinDivert64.sys`, `cygwin1.dll` и базовые Lua-скрипты из [bol-van/zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle), проверяет PE-заголовок, обновляет файлы и восстанавливает службу.
- Отдельно обновляет стратегии, листы, `.bin`-фейки и Lua-помощники из [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) одним ZIP-архивом (`п. 6 -> п. 2`), не затирая ваши `custom*.bat` и `ACTIVE_*.bin`.

### Конструктор своей гибридной стратегии (`custom (HYBRID BEST).bat`)
- Во время бенчмарка проверяет 9 целей (`YT`, `YT-Img`, `Discord`, `DC-CDN`, `DC-Files`, `CF-87KB`, `PortWatch`, `EU`, `Ya.ru`) и считает баллы/задержку отдельно для 3 групп: **YouTube/Google**, **Discord** и **Сайты/CDN/Игры**.
- Собирает единую стратегию `custom (HYBRID BEST).bat` из лучших блоков каждого направления, добавляет оптимизированный профиль **Discord Voice** (`19294-19344,50000-65535`, `ip_ttl=4`) и **GameFilter UDP** (`quic_4pda + ACTIVE_GAME`, `ip_ttl=3`), после чего проверяет собранный гибрид на всех 9 целях.

### Быстрая починка YouTube / Discord / Оба (`п. 3` или `-FixYoutube`, `-FixDiscord`, `-FixBoth`)
- **Починить YouTube:** определяет живые видеосерверы `*.googlevideo.com` вашего провайдера, перебирает профили (`multidisorder`, `multisplit`, `hostfakesplit`, `ws-hfs`, `ws-disorder`, `ws-fake`, `disabled`), останавливается при 100% прохождении и сразу активирует рабочий профиль.
- **Починить Discord:** проверяет `discord.com`, `cdn.discordapp.com`, вложения и голосовой `UDP STUN (3478/19302)`, подбирая и применяя рабочую стратегию.
- **Починить Оба:** комплексно восстанавливает и Discord, и YouTube в 1 клик.

### Профиль YouTube / `*.googlevideo.com` (`multidisorder` + `Youtube_Quic_Drop`)
- По умолчанию используется чистый `multidisorder:pos=1,midsld` без `:ip_id=zero` и без `wssize` + точечный сброс проблемного YouTube QUIC (`Youtube_Quic_Drop`).
- Доступны также режимы `multisplit`, `hostfakesplit`, `ws-hfs`, `ws-disorder`, `ws-disorder2`, `ws-fake` и `disabled`.

### Умные списки доменов и IP (`п. 5`)
- Принимает домены, полные URL (`https://...`), IPv4 и CIDR-подсети (`1.2.3.0/24`).
- **Авторазрешение конфликтов:** добавление адреса в обход автоматически удаляет его из исключений (и наоборот).
- **Приоритетный профиль `User_Bypass`:** ваши домены и IP из списка обхода срабатывают выше общих исключений (даже если родительская зона есть в `list-exclude-user.txt`).
- Обновление кураторского списка исключений (`п. 6 -> п. 3`) объединяет его с вашими личными исключениями и уважает ваш список обхода.

### Игры, тесты, пробив и диагностика (`п. 3` и `п. 4`)
- **GameFilter:** режимы `disabled / tcp / udp / all`, настраиваемые диапазоны портов (с защитой портов Discord), выбор UDP-стратегии (`flowseal`, `quic_ttl3`, `stun_d2`) и быстрая замена активных фейков `ACTIVE_DISCORD_UDP.bin` / `ACTIVE_GAME_UDP.bin`.
- **Тесты:** универсальный тест игр (EU-узлы + порт `:8443` + Cloudflare 87 КБ + UDP STUN `3478/19302` + ICMP), тест Google & `*.googlevideo.com`, пробив любого домена или `IP:порт` (Напрямую vs Обычная vs Игровая с добавлением в обход/исключения в 1 клик).
- **Диагностика (`-Doctor`):** проверка BFE, TCP Timestamps, системного прокси, DoH, `hosts`, конфликтующих служб (`GoodbyeDPI`, `winws1`, AdGuard, Killer, Intel Connectivity, VPN), зависшего `WinDivert` и очистка кэша Discord.
- **Бэкап и восстановление (`п. 6 -> п. 5`):** сохраняет настройки, списки, стратегии, Lua и активные фейки в ZIP-архив в папке `backups\`.

---

## CLI-команды (без интерактивного меню)

Все параметры можно передавать напрямую в `z2flowPC.bat` или `z2flowPC.ps1`:

```powershell
z2flowPC.bat -Auto                        # Полная автонастройка в 1 клик
z2flowPC.bat -FixYoutube                  # Быстрая починка YouTube (*.googlevideo.com)
z2flowPC.bat -FixDiscord                  # Быстрая починка Discord (Web/CDN/Файлы/Голос)
z2flowPC.bat -FixBoth                     # Комплексная починка YouTube + Discord (оба)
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
