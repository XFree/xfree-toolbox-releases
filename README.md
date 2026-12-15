# xfree-singbox OpenWrt APK feed

- **Версия:** `1.14.9-r1`
- **Ветка артефактов:** `singbox` (отдельно от `main` с основным `noarch` фидом `xfree-toolbox`)
- **Архитектуры:** aarch64_cortex-a53 x86_64

## Подключение на OpenWrt 25+

```sh
arch="$(apk --print-arch)"
echo "https://raw.githubusercontent.com/XFree/xfree-toolbox-releases/singbox/${arch}/packages.adb" > /etc/apk/repositories.d/xfree-singbox.list
apk update
apk add xfree-singbox-lite
```

Для VLESS/Reality замените пакет на `xfree-singbox-vless` или `xfree-singbox-vless-tun`.
