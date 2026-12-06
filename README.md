# Remnawave Node — VLESS + XHTTP + TLS

Скрипт разворачивает ноду Remnawave с VLESS + XHTTP и TLS через Caddy, настраивает сайт-заглушку на том же домене и готовит профиль для импорта в панель.

Поддерживаемые версии Ubuntu LTS: `22.04` (Jammy), `24.04` (Noble) и `26.04` (Resolute).

## Перед запуском (Prerequisites)

- **VPS с одной из поддерживаемых Ubuntu LTS.** Нужны `python3`, `wget` для команды ниже, интерактивный SSH-сеанс и права root или `sudo`. Каталог `/opt/remnanode` должен отсутствовать.
- **Docker Compose v2.** Если его ещё нет, установщик попробует поставить пакеты Ubuntu из APT или плагин из репозитория Docker при установленном `docker-ce`. Для пакета Ubuntu `docker-compose-v2` нужен компонент `universe`, а на Ubuntu 22.04 также репозиторий `jammy-updates`.
- **Домен ноды.** Например, `node.example.com`. Настройте DNS-запись `A` на публичный IPv4 VPS и/или `AAAA` на его рабочий IPv6.
- **Исходящий IP панели Remnawave.** Подготовьте IPv4 или IPv6, с которого панель подключается к ноде. Установщик запрашивает IP-адрес панели.
- **Ключ ноды `SECRET_KEY`.** Создайте запись ноды в разделе **Nodes** существующей панели Remnawave и скопируйте её ключ. Установщик запросит его со скрытым вводом.
- **Email для ACME.** Подготовьте адрес для настройки выпуска HTTPS-сертификата в Caddy.
- **Свободные TCP-порты и правила firewall.** Порты `80`, `443` и порт API ноды (по умолчанию `2222`) должны быть свободны. В firewall VPS и у провайдера обеспечьте доступ извне к `80` и `443`, а к порту API — только с исходящего IP панели. Если UFW отсутствует, выключен или по умолчанию разрешает входящие подключения, скрипт попросит подтвердить, что доступ к API уже ограничен.

## 1. Скачивание и запуск

Выполните в интерактивном SSH-сеансе на VPS. В меню выберите `1` для установки или `2` для отмены.

```bash
wget -O xhttp-tls-selfsteal-install.sh https://raw.githubusercontent.com/rinxster/remna-xhttps-tls-selfsteal/main/xhttp-tls-selfsteal-install.sh && sudo bash ./xhttp-tls-selfsteal-install.sh
```

## 2. Как работает скрипт

**Что вводить.** Установщик запросит исходящий IPv4 или IPv6 панели, порт API ноды (по умолчанию `2222`), домен ноды, email для ACME и `SECRET_KEY` из панели Remnawave.

**Что получится.** Установщик проверит конфигурацию и запустит Remnawave Node и Caddy через Docker Compose. Caddy обслуживает HTTPS, направляет XHTTP-запросы в Xray через локальный Unix-сокет и показывает сайт-заглушку на остальных путях. Если скачать шаблон сайта не удастся, установщик использует встроенную страницу WATAFA. Если UFW установлен, скрипт добавит правила для веб-портов и доступа панели к API.

В `/opt/remnanode` появятся `docker-compose.yml`, `caddy/Caddyfile`, каталог сайта `site/` и файл `.env` с ключом ноды. Для завершения установки импортируйте `config-profile.json` в **Config Profiles** и настройте ноду, Internal Squad и Host по инструкции из `panel-setup.txt`. Скрипт выводит профиль и инструкцию в терминал.

### Пример ввода

Подставьте свои значения. При вводе `SECRET_KEY` символы в терминале не отображаются.

```text
Выберите действие [1/2]: 1
Введите адрес панели Remnawave (исходящий IPv4 или IPv6): 203.0.113.10
Порт взаимодействия с панелью Remnawave [2222]: 2222
Домен ноды (например node.example.com): node.example.com
Email для ACME: admin@example.com
SECRET_KEY из Remnawave → Nodes:
```

### Пример вывода

Ниже имитация успешного сеанса с уже установленными Docker Compose и OpenSSL и активным UFW. Имена контейнеров, выбранный шаблон и сгенерированный путь будут отличаться.

```text
Установщик ноды Remnawave для Ubuntu 22.04, 24.04 и 26.04 LTS

Настроит VLESS + XHTTP, запустит Caddy для HTTPS и установит случайную страницу-заглушку.
Добавит правила UFW, если он установлен, и подготовит JSON и настройки для панели Remnawave.

1 — Запустить установку
2 — Отменить
Выберите действие [1/2]: 1
Введите адрес панели Remnawave (исходящий IPv4 или IPv6): 203.0.113.10
Порт взаимодействия с панелью Remnawave [2222]:
Домен ноды (например node.example.com): node.example.com
Email для ACME: admin@example.com
SECRET_KEY из Remnawave → Nodes:

Список открытых портов
Status: active

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW       Anywhere
80/tcp                     ALLOW       Anywhere
443/tcp                    ALLOW       Anywhere
2222/tcp                   ALLOW       203.0.113.10
22/tcp (v6)                ALLOW       Anywhere (v6)
80/tcp (v6)                ALLOW       Anywhere (v6)
443/tcp (v6)               ALLOW       Anywhere (v6)
Если у VPS включён сетевой экран провайдера, разрешите входящие TCP 80 и 443, а TCP 2222 разрешите с IP 203.0.113.10.
Использую встроенную страницу WATAFA.
Valid configuration
NAME                    IMAGE                   SERVICE     STATUS
remnanode-caddy-1       caddy:2.11.3            caddy       Up 1 second
remnanode-remnanode-1   remnawave/node:latest   remnanode   Up 1 second

Профиль для импорта: /opt/remnanode/config-profile.json
Настройки панели: /opt/remnanode/panel-setup.txt

Remnawave 3.4.4

Config Profiles → Create. Вставьте содержимое /opt/remnanode/config-profile.json.
Nodes → откройте ноду, ключ которой ввели при установке.
Адрес ноды: node.example.com
Порт API: 2222
Назначьте новый Config Profile, активируйте inbound node_VLESS_XHTTP_TLS_SELFSTEAL.
Добавьте inbound в Internal Squad тестового пользователя.

Hosts → Create. Выберите тот же профиль и inbound.
Remark: node.example.com
Address: node.example.com
Port: 443
Advanced / Host Overrides:
  Security Layer: TLS
  Path: /api/0123456789abcdef0123456789abcdef0123456789abcdef
  SNI и HTTP Host (если доступны): node.example.com
  ALPN (если доступно): h2
Транспорт XHTTP и mode auto наследуются из профиля. Flow оставьте пустым.

На ноде проверьте сокет и сайт:
  cd /opt/remnanode
  ss -lx | grep -F '/dev/shm/remnawave-xhttp.socket'
  curl -I --http2 https://node.example.com/

Обновите подписку тестового пользователя. В записи VLESS проверьте
type=xhttp, security=tls и внешний Path. Затем подключитесь клиентом.
При ошибке: docker compose logs --since=5m --tail=100 caddy remnanode

Скопируйте JSON между строками ---- в Remnawave → Config Profiles.
----
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "tag": "node_VLESS_XHTTP_TLS_SELFSTEAL",
      "listen": "/dev/shm/remnawave-xhttp.socket,0660",
      "protocol": "vless",
      "settings": {
        "clients": [],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "xhttp",
        "security": "none",
        "xhttpSettings": {
          "mode": "auto",
          "path": "/_rw_xhttp_internal"
        }
      }
    }
  ],
  "outbounds": [
    {
      "tag": "DIRECT",
      "protocol": "freedom"
    },
    {
      "tag": "BLOCK",
      "protocol": "blackhole"
    }
  ],
  "routing": {
    "domainStrategy": "IPOnDemand",
    "rules": [
      {
        "type": "field",
        "ip": [
          "geoip:private"
        ],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "domain": [
          "geosite:private"
        ],
        "outboundTag": "BLOCK"
      }
    ]
  }
}
----
```
