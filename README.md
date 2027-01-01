<p align="center">
  <img src="./logo.jpg" alt="xfree-toolbox" width="240" />
</p>

<h1 align="center">xfree-toolbox</h1>

<p align="center">Установщик и пакеты для роутера на OpenWrt 24 и 25+.</p>

## О проекте

`xfree-toolbox` — модульный инструментарий поверх штатного OpenWrt для централизованного управления политиками маршрутизации, VPN-туннелями, шифрованным DNS и диагностикой сети.

На стандартном OpenWrt разделение трафика между несколькими каналами и туннелями требует ручной настройки и согласования разрозненных конфигов (`dnsmasq`, `fw4`/`nftables`, `ip rule`, `https-dns-proxy`, VPN-интерфейсов и `cron`). `xfree-toolbox` объединяет эти компоненты в единой веб-панели **LuCI → Службы → xfree-toolbox** *(основной и рекомендуемый интерфейс)* и переносимых профилях конфигурации, упрощая настройку, диагностику и сохранение параметров при обновлениях. Для аварийного восстановления по SSH предусмотрено консольное меню `xft`.

### Основные возможности

- **Политика маршрутизации (PBR):** распределение трафика по спискам доменов, подсетям и устройствам локальной сети между несколькими сетевыми и VPN-интерфейсами (`dnsmasq nftset` + `fw4`).
- **Управление VPN-интерфейсами:** настройка, импорт и автовосстановление клиентских туннелей (WireGuard / AmneziaWG / Cloudflare WARP), а также входящий VPN-сервер для удалённого доступа к локальной сети с управлением пирами.
- **DNS и DoH-стек:** настройка нескольких инстансов шифрованного DNS (`https-dns-proxy`), привязка резолвинга выбранных зон к нужному интерфейсу и защита от DNS-утечек (`noresolv`).
- **Мониторинг и отказоустойчивость:** периодическая проверка доступности uplink и туннелей (`connectivity-watch`), поддержка резервных 4G/LTE USB-модемов, управление LED-индикацией и фоновой очередью задач.
- **Диагностика и обслуживание:** трассировка пути трафика по слоям (DNS / VPN / WAN), проверка резолверов, просмотр логов и ротируемое резервное копирование профилей.

## Установка (без шаблона)

Подключитесь к роутеру по SSH и выполните:

```sh
wget -O /tmp/install-from-cloud.sh 'https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/install-from-cloud.sh' && \
chmod +x /tmp/install-from-cloud.sh && \
sh /tmp/install-from-cloud.sh
```

**Как работает:** ставит сам `xfree-toolbox`, веб-панель **LuCI → Службы → xfree-toolbox** *(основной и рекомендуемый интерфейс управления)* и аварийное консольное меню `xft`. Текущие настройки сети, VPN и DNS на роутере не меняются — профиль можно настроить позже в LuCI.

> Флаг `--menu` (через `ssh -t`) запускает консольное меню `xft` — используйте его для аварийного восстановления по SSH или если веб-интерфейс недоступен. Если на роутере нет LuCI — добавьте `--no-luci`.

## Установка с готовым шаблоном

Ставит `xfree-toolbox` и сразу настраивает готовый профиль (WARP + Proton VPN + zapret + DoH):

**1. WARP + Proton (Нидерланды) — `warp-proton-nl`** *(базовый вариант)*:

```sh
wget -O /tmp/install-from-cloud.sh 'https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/install-from-cloud.sh' && \
chmod +x /tmp/install-from-cloud.sh && \
sh /tmp/install-from-cloud.sh --apply-template warp-proton-nl
```

**2. WARP + Proton (США) — `warp-proton-us`** *(если нужен выход Proton через US)*:

```sh
wget -O /tmp/install-from-cloud.sh 'https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/install-from-cloud.sh' && \
chmod +x /tmp/install-from-cloud.sh && \
sh /tmp/install-from-cloud.sh --apply-template warp-proton-us
```

### Как распределяется трафик в шаблонах

| Направление | Что идёт туда |
|-------------|---------------|
| **WARP** *(Cloudflare, не RU)* | Выбранные зарубежные веб-сервисы и платформы (включая сервисы Meta) |
| **Proton VPN** *(NL или US)* | AI-сервисы (ChatGPT, Claude, Gemini, Cursor, Copilot, Grok и др.), Telegram, Spotify, Netflix, JetBrains, Notion и ресурсы с выбором региона выхода |
| **zapret** *(прямой канал с обработкой пакетов)* | YouTube, Discord, Roblox и др. напрямую через WAN без нагрузки на VPN-туннели |
| **Напрямую (WAN)** | Весь остальной трафик (российские и локальные ресурсы) |

DNS-запросы работают через шифрованный DoH (`https-dns-proxy`) с привязкой резолвинга к нужным интерфейсам.

Подробное описание туннелей **WARP**, **Proton**, всех 5 режимов **WARP MASQUE** и профилей системы — в руководстве [**VPN и профили**](./VPN-AND-PROFILES.md).

## В каком случае какая команда (если toolbox уже установлен)

| Сценарий | Интерфейс / команда | Как будет работать |
|----------|--------------------|--------------------|
| **Создать профиль впервые** | `sh /root/xfree-toolbox/system/install-from-cloud.sh --apply-template warp-proton-nl` | Создаёт профиль из шаблона, генерирует ключи WARP/Proton и применяет конфигурацию. Если профиль уже существует — не перезаписывает его. |
| **Обновить пакет и списки** | `sh /root/xfree-toolbox/system/install-from-cloud.sh --apply-mode sync` | Обновляет `xfree-toolbox` и списки доменов активного профиля; **живые VPN-ключи и `config/` интерфейсов сохраняются**. Для смены шаблона добавьте `--apply-template <id>`. |
| **Пересоздать профиль целиком** | `sh /root/xfree-toolbox/system/install-from-cloud.sh --apply-template warp-proton-nl --force` | Полностью перезаписывает профиль из шаблона (включая конфиги интерфейсов) и применяет заново. |
| **Повседневное управление (рекомендуется)** | **LuCI → Службы → xfree-toolbox** | Основной веб-интерфейс: профили, маршруты, VPN, DNS, `zapret`, диагностика и обновления. |
| **Аварийное меню по SSH** | `xft` | Упрощённое консольное меню для аварийного восстановления (починка DNS/сети, перезапуск сервисов) и базовой настройки, когда LuCI недоступен. |

> Для сохранения профиля под своим именем добавьте `--apply-profile <name>`. Если `xfree-toolbox` ещё не установлен, эти же флаги передаются после `wget` в `/tmp/install-from-cloud.sh`.

## Каналы обновлений (`stable` и `beta`)

Репозиторий публикует два канала пакетов:

- **`stable`** *(ветка `main`, по умолчанию)* — стабильные релизы.
- **`beta`** *(ветка `beta`)* — тестовые сборки для предварительной проверки новых версий.

**Свежая установка сразу из `beta`** *(если нужен готовый профиль, добавьте `--apply-template warp-proton-nl`)*:

```sh
wget -O /tmp/install-from-cloud.sh 'https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/install-from-cloud.sh' && \
chmod +x /tmp/install-from-cloud.sh && \
XFREE_APK_FEED_CHANNEL=beta sh /tmp/install-from-cloud.sh
```

**Переключение канала на уже установленном роутере** *(либо в **LuCI → Службы → xfree-toolbox → Обновления**)*:

```sh
# Перейти на beta и обновиться
/root/xfree-toolbox/system/apk-feed.sh channel beta
apk upgrade xfree-toolbox luci-app-xfree-toolbox

# Вернуться на stable
/root/xfree-toolbox/system/apk-feed.sh channel stable
```

---

- **Фид `apk`:** https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/packages.adb
- **Ключ подписи:** https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/xfree-toolbox.pub
- **Контрольные суммы:** https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/SHA256SUMS
- **Проверки релиза:** https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/beta/RELEASE_CHECKS.txt (версия: `0.4.25+8`, `verify-all`: `passed`, `e2e`: `not-run`)
- **Вопросы и баг-репорты:** https://github.com/XFree/xfree-toolbox-releases/issues
