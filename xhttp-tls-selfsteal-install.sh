#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

die() { printf '%s\n' "$*" >&2; exit 1; }
trap 'printf "Ошибка на строке %s. Проверьте вывод выше. Созданные файлы сохранены.\n" "$LINENO" >&2' ERR

[[ ${1:-} != --help ]] || { printf '%s\n' 'sudo bash xhttp-tls-selfsteal-install.sh — установка на Ubuntu 22.04, 24.04 или 26.04 LTS'; exit 0; }
[[ $# == 0 ]] || die 'Использование: sudo bash install.sh'
[[ $EUID == 0 && -t 0 ]] || die 'Запустите от root в интерактивном SSH-сеансе.'

cat <<'INTRO'
Установщик ноды Remnawave для Ubuntu 22.04, 24.04 и 26.04 LTS

Настроит VLESS + XHTTP, запустит Caddy для HTTPS и установит случайную страницу-заглушку.
Добавит правила UFW, если он установлен, и подготовит JSON и настройки для панели Remnawave.

1 — Запустить установку
2 — Отменить
INTRO
while true; do
    read -rp 'Выберите действие [1/2]: ' action || action=2
    case $action in
        1) break ;;
        2)
            printf '%s\n' 'Установка отменена.'
            exit 0
            ;;
        *) printf '%s\n' 'Введите 1 или 2.' ;;
    esac
done

. /etc/os-release
case "${ID:-}:${VERSION_ID:-}" in
    ubuntu:22.04|ubuntu:24.04|ubuntu:26.04) ;;
    *) die 'Поддерживаются Ubuntu 22.04, 24.04 и 26.04 LTS.' ;;
esac
stack=/opt/remnanode
[[ ! -e $stack && ! -L $stack ]] || die "$stack уже существует. Используйте чистую ноду или продолжите настройку существующей вручную."

read -rp 'Введите адрес панели Remnawave (исходящий IPv4 или IPv6): ' panel_ip
command -v python3 >/dev/null || die 'Для проверки IP-адреса панели нужен пакет python3.'
[[ $panel_ip =~ ^[0-9A-Fa-f:.]+$ ]] &&
    python3 -c 'from ipaddress import ip_address; import sys; sys.exit(ip_address(sys.argv[1]).is_unspecified)' "$panel_ip" 2>/dev/null ||
    die 'Введите конкретный IPv4 или IPv6 панели, с которого она подключается к ноде.'
read -rp 'Порт взаимодействия с панелью Remnawave [2222]: ' node_port
node_port=${node_port:-2222}
[[ $node_port =~ ^[0-9]{1,5}$ ]] || die 'Порт ноды должен быть числом от 1 до 65535.'
node_port=$((10#$node_port))
(( node_port >= 1 && node_port <= 65535 )) || die 'Порт ноды должен быть числом от 1 до 65535.'
(( node_port != 80 && node_port != 443 )) || die 'TCP 80 и 443 используются Caddy. Выберите другой порт для ноды.'

for port in 80 443 "$node_port"; do
    [[ -z $(ss -H -ltn "sport = :$port") ]] || die "TCP-порт $port уже занят."
done

read -rp 'Домен ноды (например node.example.com): ' domain
domain=${domain,,}
[[ $domain =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ && ${#domain} -le 253 ]] || die 'Некорректное доменное имя.'
read -rp 'Email для ACME: ' email
[[ $email =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die 'Некорректный email.'
read -rsp 'SECRET_KEY из Remnawave → Nodes: ' secret
printf '\n'
[[ $secret =~ ^[A-Za-z0-9_+/=-]+$ ]] || die 'Ожидается ключ ноды в формате Base64 без пробелов.'

ufw_status=
if command -v ufw >/dev/null; then
    ufw_status=$(LC_ALL=C ufw status verbose)
fi
if [[ $ufw_status != 'Status: active'* ||
      ( $ufw_status != *'Default: deny (incoming)'* && $ufw_status != *'Default: reject (incoming)'* ) ]]; then
    printf 'Ограничьте входящий TCP %s адресом %s в действующем сетевом экране.\n' "$node_port" "$panel_ip"
    read -rp 'Доступ к порту ограничен адресом панели? Введите yes: ' ready
    [[ $ready == yes ]] || die 'Сначала настройте фильтрацию входящих подключений к API ноды.'
fi

if ! docker compose version >/dev/null 2>&1 || ! command -v openssl >/dev/null; then
    apt-get update
    packages=(openssl)
    if ! docker compose version >/dev/null 2>&1; then
        if dpkg-query -W -f='${db:Status-Status}' docker-ce 2>/dev/null | grep -qx installed; then
            packages+=(docker-compose-plugin)
        elif command -v docker >/dev/null && ! dpkg-query -W -f='${db:Status-Status}' docker.io 2>/dev/null | grep -qx installed; then
            die 'Docker установлен вне пакета docker.io. Добавьте Compose для текущей установки.'
        else
            packages+=(docker.io docker-compose-v2)
        fi
    fi
    if ! apt-get install -y "${packages[@]}"; then
        die 'Не удалось установить зависимости. Для docker-compose-v2 проверьте репозиторий universe и обновления вашего выпуска (например, jammy-updates на 22.04). Для docker-compose-plugin нужен репозиторий Docker.'
    fi
fi
docker compose version >/dev/null
docker info --format '{{.ServerVersion}}' >/dev/null

if [[ -n $ufw_status ]]; then
    ufw allow 80/tcp >/dev/null
    ufw allow 443/tcp >/dev/null
    ufw allow from "$panel_ip" to any port "$node_port" proto tcp >/dev/null
    printf '\nСписок открытых портов\n'
    ufw status
else
    printf '%s\n' 'UFW отсутствует. Если на сервере есть другой сетевой экран, разрешите в нём входящие TCP 80 и 443.'
fi
printf 'Если у VPS включён сетевой экран провайдера, разрешите входящие TCP 80 и 443, а TCP %s разрешите с IP %s.\n' "$node_port" "$panel_ip"

public_path="/api/$(openssl rand -hex 24)"
socket=/dev/shm/remnawave-xhttp.socket
internal_path=/_rw_xhttp_internal
tag="${domain%%.*}_VLESS_XHTTP_TLS_SELFSTEAL"

mkdir -m 0700 -- "$stack"
cd "$stack"
install -d -m 0755 caddy
printf 'SECRET_KEY=%s\n' "$secret" > .env
unset secret
cat > docker-compose.yml <<YAML
services:
  remnanode:
    image: remnawave/node:latest
    restart: unless-stopped
    network_mode: host
    cap_add: [NET_ADMIN]
    environment:
      NODE_PORT: "$node_port"
      SECRET_KEY: "\${SECRET_KEY:?Set SECRET_KEY in .env}"
    volumes:
      - /dev/shm:/dev/shm
  caddy:
    image: caddy:2.11.3
    restart: unless-stopped
    network_mode: host
    volumes:
      - ./caddy/Caddyfile:/etc/caddy/Caddyfile:ro
      - ./site:/srv/site:ro
      - /dev/shm:/dev/shm
      - caddy_data:/data
      - caddy_config:/config
volumes:
  caddy_data:
  caddy_config:
YAML
cat > caddy/Caddyfile <<EOF
{
	email $email
}

$domain {
	@xhttp path $public_path $public_path/*
	handle @xhttp {
		uri replace $public_path $internal_path
		reverse_proxy unix/$socket {
			flush_interval -1
			transport http {
				versions h2c
			}
		}
	}
	handle {
		root * /srv/site
		try_files {path} /index.html
		file_server
	}
}
EOF
if template_name=$(python3 - <<'PYTHON'
import io
import os
import random
import shutil
import sys
from pathlib import Path, PurePosixPath
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import BadZipFile, ZipFile

revision = "9b7bf10ac3148f4dc6e72e784900d89e8356bc55"
url = f"https://codeload.github.com/DigneZzZ/remnawave-scripts/zip/{revision}"
root = PurePosixPath(f"remnawave-scripts-{revision}")
templates = root / "sni-templates"
size_limit = 32 * 1024 * 1024
os.umask(0o022)

try:
    with urlopen(url, timeout=15) as response:
        data = response.read(size_limit + 1)
    if len(data) > size_limit:
        raise ValueError("Архив шаблонов превышает допустимый размер.")

    with ZipFile(io.BytesIO(data)) as archive:
        members = {PurePosixPath(entry.filename): entry for entry in archive.infolist() if not entry.is_dir()}
        choices = sorted(path.parent for path in members if path.name == "index.html" and path.parent.parent == templates)
        if not choices:
            raise ValueError("В архиве отсутствуют шаблоны с index.html.")
        selected = random.choice(choices)
        files = [(path.relative_to(selected), entry) for path, entry in members.items() if path.is_relative_to(selected)]
        if sum(entry.file_size for _, entry in files) > size_limit:
            raise ValueError("Выбранный шаблон превышает допустимый размер.")

        with TemporaryDirectory(prefix=".site-", dir=".") as temporary:
            stage = Path(temporary) / "site"
            stage.mkdir()
            for path, entry in files:
                if ".." in path.parts or "\\" in path.as_posix():
                    raise ValueError("В архиве обнаружен недопустимый путь.")
                target = stage / path
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(entry) as source, target.open("xb") as output:
                    shutil.copyfileobj(source, output)
            (stage / "LICENSE").write_bytes(archive.read(str(root / "LICENSE")))
            stage.rename("site")
except (BadZipFile, KeyError, OSError, ValueError) as error:
    sys.exit(f"Ошибка загрузки шаблона с GitHub: {error}")

print(selected.name)
PYTHON
); then
    printf 'Установлен шаблон сайта из sni-templates: %s\n' "$template_name"
else
    printf '%s\n' 'Использую встроенную страницу WATAFA.'
    install -d -m 0755 site
    cat > site/index.html <<'HTML'
<!doctype html>
<html lang="ru">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="description" content="WATAFA — независимое digital-агентство. Дизайн, сайты и контент.">
  <title>WATAFA — digital-агентство</title>
  <style>
    * { box-sizing: border-box; }
    body { margin: 0; font: 1rem/1.6 system-ui, sans-serif; background: #11131a; color: #f3f1eb; }
    header, main, footer { width: min(68rem, 100% - 3rem); margin-inline: auto; }
    header { padding-block: 1.5rem; border-bottom: 1px solid #383b47; letter-spacing: .2em; font-weight: 800; }
    .hero { padding-block: clamp(4rem, 12vw, 9rem); }
    .label { color: #c9fb78; font-size: .875rem; font-weight: 650; }
    h1 { margin: .5rem 0 1.25rem; max-width: 14ch; font-size: clamp(2.35rem, 7vw, 5.5rem); line-height: 1.04; letter-spacing: -.045em; }
    .intro { max-width: 36rem; color: #b9bdca; }
    .services { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 15rem), 1fr)); gap: 1rem; }
    article { padding: 1.4rem; border: 1px solid #383b47; border-radius: 1rem; background: #191c25; }
    article h3 { margin-top: 0; }
    article p { margin-bottom: 0; color: #b9bdca; }
    footer { margin-top: 4rem; padding-block: 1.5rem; border-top: 1px solid #383b47; color: #b9bdca; }
  </style>
</head>
<body>
  <header>WATAFA</header>
  <main>
    <section class="hero">
      <p class="label">Независимое digital-агентство</p>
      <h1>Дизайн, сайты и контент для брендов</h1>
      <p class="intro">Помогаем сформулировать идею, придать ей визуальный характер и запустить проект в интернете.</p>
    </section>
    <section aria-labelledby="services">
      <h2 id="services">Чем занимаемся</h2>
      <div class="services">
        <article><h3>Айдентика</h3><p>Логотип, типографика и визуальные правила для повседневной работы с брендом.</p></article>
        <article><h3>Веб-дизайн</h3><p>Посадочные страницы и сайты с понятной структурой и адаптивной вёрсткой.</p></article>
        <article><h3>Контент</h3><p>Тексты для сайтов и визуальные материалы для цифровых каналов.</p></article>
      </div>
    </section>
  </main>
  <footer>© WATAFA</footer>
</body>
</html>
HTML
    chmod 0644 site/index.html
fi

cat > config-profile.json <<EOF
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "tag": "$tag",
      "listen": "$socket,0660",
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
          "path": "$internal_path"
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
        "ip": ["geoip:private"],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "domain": ["geosite:private"],
        "outboundTag": "BLOCK"
      }
    ]
  }
}
EOF
cat > panel-setup.txt <<EOF
Remnawave 3.4.4

Config Profiles → Create. Вставьте содержимое $stack/config-profile.json.
Nodes → откройте ноду, ключ которой ввели при установке.
Адрес ноды: $domain
Порт API: $node_port
Назначьте новый Config Profile, активируйте inbound $tag.
Добавьте inbound в Internal Squad тестового пользователя.

Hosts → Create. Выберите тот же профиль и inbound.
Remark: $domain
Address: $domain
Port: 443
Advanced / Host Overrides:
  Security Layer: TLS
  Path: $public_path
  SNI и HTTP Host (если доступны): $domain
  ALPN (если доступно): h2
Транспорт XHTTP и mode auto наследуются из профиля. Flow оставьте пустым.

На ноде проверьте сокет и сайт:
  cd $stack
  ss -lx | grep -F '$socket'
  curl -I --http2 https://$domain/

Обновите подписку тестового пользователя. В записи VLESS проверьте
type=xhttp, security=tls и внешний Path. Затем подключитесь клиентом.
При ошибке: docker compose logs --since=5m --tail=100 caddy remnanode
EOF

docker compose config --quiet
docker compose run --rm --no-deps caddy caddy validate --config /etc/caddy/Caddyfile
docker compose up -d
docker compose ps
printf '\nПрофиль для импорта: %s/config-profile.json\nНастройки панели: %s/panel-setup.txt\n\n' "$stack" "$stack"
cat panel-setup.txt

printf '\nСкопируйте JSON между строками ---- в Remnawave → Config Profiles.\n----\n'
if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} ]]; then
    printf '\033[33m'
    cat config-profile.json
    printf '\033[0m'
else
    cat config-profile.json
fi
printf '%s\n' '----'
