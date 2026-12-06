# Remnawave Node — VLESS + XHTTP + TLS

## 1. Скачивание и запуск

Выполните в интерактивном SSH-сеансе на VPS с Ubuntu 24.04. В меню выберите `1` для установки или `2` для отмены.

```bash
wget -O xhttp-tls-selfsteal-install.sh https://raw.githubusercontent.com/rinxster/remna-xhttps-tls-selfsteal/main/xhttp-tls-selfsteal-install.sh && sudo bash ./xhttp-tls-selfsteal-install.sh
```

## 2. Как работает скрипт

**Что подготовить.** Нужны Ubuntu 24.04 с `python3`, права root или `sudo`, домен с DNS-записью на VPS и созданная нода в панели Remnawave. Каталог `/opt/remnanode` должен отсутствовать. Порты TCP `80`, `443` и порт API должны быть свободны. Разрешите входящие подключения на `80` и `443`, а доступ к API ограничьте IP-адресом панели.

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

Фрагмент вывода после запуска контейнеров. Тег inbound строится из первой части домена, а путь для Host генерируется при установке и выводится в инструкции.

```text
Профиль для импорта: /opt/remnanode/config-profile.json
Настройки панели: /opt/remnanode/panel-setup.txt

Remnawave 3.4.4

Config Profiles → Create. Вставьте содержимое /opt/remnanode/config-profile.json.
Nodes → откройте ноду, ключ которой ввели при установке.
Адрес ноды: node.example.com
Порт API: 2222
Назначьте новый Config Profile, активируйте inbound node_VLESS_XHTTP_TLS_SELFSTEAL.
Добавьте inbound в Internal Squad тестового пользователя.
```
