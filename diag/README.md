# Клиентская диагностика для Windows (`xfree-client-diag.ps1`)

Зачем нужна: на стандартном роутере OpenWrt (без `python3`/`socat`) нельзя отправить полноценный UDP STUN-запрос с самого роутера — вместо этого там работает честный статус `NFQWS_DRYRUN` / `UNVERIFIED_DATAPLANE`. На Windows-ПК PowerShell 5.1+ уже содержит `.NET` UDP-сокеты (`UdpClient`), поэтому этот скрипт:

- не требует установки Python, Go или сторонних `.exe`;
- проверяет реальный **UDP STUN** (`stun.l.google.com:19302`, `stun.cloudflare.com:3478`) прямо с ПК через ваш роутер;
- проверяет DNS/HTTPS до **Epic Games, Fortnite и доменов творческих карт**;
- находит запущенные конфликтующие программы (`winws`, `winws2`, `goodbyedpi`, `fnport`, `WARP`, `AmneziaVPN`, `WireGuard`, `OpenVPN`) и активные DNS адаптера;
- делает **безопасную выжимку** из `%LOCALAPPDATA%\FortniteGame\Saved\Logs\FortniteGame.log` (автоматически вырезает токены, `AUTH_PASSWORD`, `eg1~`, `eyJ`, `AccountId`/`PUID`, имя пользователя в пути) и извлекает IP/порты игровых серверов (`9000–9999`, `15000–15999`, `5222`, `5795`, `6250`);
- по желанию выполняет серию из 30 UDP-пакетов к указанному `-TargetIp` и `-TargetPort`.

## Запуск

1. Скопируйте [xfree-client-diag.ps1](xfree-client-diag.ps1) на ПК сына (например, на Рабочий стол).
2. После ошибки `#5` в Fortnite откройте PowerShell и выполните:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1"
   ```
3. На Рабочем столе появится файл **`xfree-client-diag.json`** — отправьте его для разбора.

Точечная UDP-проба конкретного сервера из отчёта (опционально):
```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\xfree-client-diag.ps1" -TargetIp 18.156.228.153 -TargetPort 9016
```
