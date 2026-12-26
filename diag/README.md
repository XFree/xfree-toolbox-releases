# Клиентская диагностика для Windows (`xfree-client-diag.ps1`)

Переносимый PowerShell-скрипт для диагностики сетевых сбоев (Fortnite, Discord Voice / WebRTC, сервисы Epic Games и творческие карты) прямо с клиентского ПК под Windows 10/11 — без установки Python, Go или сторонних `.exe`.

## Зачем нужна
На стандартном роутере OpenWrt без `python3`/`socat`/`ucode-mod-socket` нельзя отправить полноценный UDP STUN-запрос с самого роутера (возвращается честный статус `NFQWS_DRYRUN` / `UNVERIFIED_DATAPLANE`). На Windows PowerShell 5.1+ уже есть встроенные `.NET` UDP-сокеты (`UdpClient`), поэтому утилита:

- проверяет реальный **UDP STUN** (`stun.l.google.com:19302`, `stun.cloudflare.com:3478`) прямо с ПК через ваш роутер (`loss%`, `min/avg/max RTT`);
- проверяет DNS и HTTPS до **Epic Games, Fortnite, доменов творческих карт и Discord API**;
- выявляет запущенные на ПК конфликтующие утилиты (`winws`, `winws2`, `goodbyedpi`, `fnport`, `matchroute`, `WARP`, `AmneziaVPN`, `WireGuard`, `OpenVPN`) и активные DNS сетевого адаптера;
- делает **безопасную выжимку** из `%LOCALAPPDATA%\FortniteGame\Saved\Logs\FortniteGame.log` (автоматически вырезает токены, `AUTH_PASSWORD`, `AUTH_LOGIN`, `eg1~`, `eyJ`, `AccountId`/`PUID`, имя пользователя в `C:\Users\...`) и извлекает IP/порты игровых серверов (`9000–9999`, `15000–15999`, `5222`, `5795`, `6250`);
- по желанию выполняет серию из 30 UDP-пакетов к указанным `-TargetIp` и `-TargetPort`.

## Быстрый запуск (одной командой)

После воспроизведения проблемы (например, ошибки `#5` в Fortnite) откройте PowerShell и выполните:

```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/main/diag/xfree-client-diag.ps1" -OutFile "$env:USERPROFILE\Desktop\xfree-client-diag.ps1"; powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1"
```

На Рабочем столе появится файл **`xfree-client-diag.json`** — передайте его для разбора.

## Ручной запуск

1. Скачайте [xfree-client-diag.ps1](https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/main/diag/xfree-client-diag.ps1) (например, на Рабочий стол).
2. После воспроизведения проблемы откройте PowerShell и выполните:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1"
   ```
3. Отправьте полученный файл **`xfree-client-diag.json`** с Рабочего стола для разбора.

## Точечная UDP-проба конкретного сервера (опционально)

Если в отчёте `xfree-client-diag.json` появился игровой адрес `ip:port`, можно дополнительно прогнать серию из 30 UDP-пакетов:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1" -TargetIp <IP> -TargetPort <PORT>
```

Пример:
```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1" -TargetIp 18.156.228.153 -TargetPort 9016
```

## Параметры

| Параметр | По умолчанию | Назначение |
| :--- | :--- | :--- |
| `-OutFile` | `%USERPROFILE%\Desktop\xfree-client-diag.json` | Путь для сохранения JSON-отчёта |
| `-TargetIp` | пусто | IP игрового сервера для 30-пакетной UDP-пробы |
| `-TargetPort` | `0` | UDP-порт игрового сервера |
| `-StunCount` | `5` | Количество STUN-пакетов на каждый сервер |
| `-TimeoutMs` | `2000` | Таймаут ожидания STUN-ответа, мс |

## Приватность

Скрипт не отправляет данные в интернет — всё сохраняется локально в JSON-файл. Из строк `FortniteGame.log` вырезаются пароли, токены авторизации, идентификаторы аккаунта и имя пользователя в локальных путях Windows. Перед публикацией отчёта в открытых источниках всё равно рекомендуется быстро просмотреть поле `logExcerpts`.

## Нужен ли полный архив логов?

В большинстве случаев одного файла `xfree-client-diag.json` достаточно — он уже содержит замеры STUN UDP, DNS/HTTPS, список игровых адресов `ip:port` и последние очищенные строки ошибок. Полный архив (`Fortnite_Logs_Clean.zip`) требуется только при сбоях до лобби (EOS / логин / лаунчер) или при публикации логов в профильном обсуждении GitHub.
