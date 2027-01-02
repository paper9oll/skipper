#!/bin/sh

set -eu

bootstrap_image="laravelsail/php84-composer:latest"
skipper_image="ghcr.io/paper9oll/skipper:latest"
raw_base="https://raw.githubusercontent.com/paper9oll/skipper/main"
app_name=${1:-}
sql_server_version=2025
php_version=8.5

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

[ -n "$app_name" ] || fail "Usage: curl -fsSL $raw_base/install.sh | sh -s -- <app-name> [--sql-server 2022] [--php 8.4|8.5]"
case "$app_name" in
    *[!A-Za-z0-9_-]*|-*|_* ) fail "Use a simple app name containing letters, digits, hyphens, or underscores." ;;
esac

shift
sql_server_option_seen=0
php_option_seen=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --sql-server)
            [ "$sql_server_option_seen" -eq 0 ] || fail "--sql-server may only be specified once."
            [ "$#" -ge 2 ] || fail "--sql-server requires a version (2022 or 2025)."
            case "$2" in
                2022|2025) sql_server_version=$2 ;;
                *) fail "Unsupported SQL Server version: $2 (choose 2022 or 2025)." ;;
            esac
            sql_server_option_seen=1
            shift 2
            ;;
        --php)
            [ "$php_option_seen" -eq 0 ] || fail "--php may only be specified once."
            [ "$#" -ge 2 ] || fail "--php requires a version (8.4 or 8.5)."
            case "$2" in
                8.4|8.5) php_version=$2 ;;
                *) fail "Unsupported PHP version: $2 (choose 8.4 or 8.5)." ;;
            esac
            php_option_seen=1
            shift 2
            ;;
        *)
            fail "Unknown option: $1"
            ;;
    esac
done

mssql_pid=EnterpriseDeveloper
if [ "$sql_server_version" = 2022 ]; then
    mssql_pid=Developer
fi

if [ "$php_option_seen" -eq 1 ]; then
    skipper_image="ghcr.io/paper9oll/skipper:php$php_version"
fi

command -v docker >/dev/null 2>&1 || fail "Docker is required."
command -v curl >/dev/null 2>&1 || fail "curl is required."
docker info >/dev/null 2>&1 || fail "Docker is not running."
docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 is required."

case "$(uname -s)" in
    Darwin|Linux) ;;
    *) fail "Run this installer from macOS, Linux, or a compatible Unix shell." ;;
esac

command -v lsof >/dev/null 2>&1 || command -v ss >/dev/null 2>&1 ||
    fail "Port selection needs lsof (macOS) or ss (Linux)."

project_root=$(pwd -P)
project_dir="$project_root/$app_name"
[ ! -e "$project_dir" ] || fail "$project_dir already exists; choose a new app name."

uid=$(id -u)
gid=$(id -g)

port_in_use() {
    port=$1

    if command -v lsof >/dev/null 2>&1; then
        if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
            return 0
        fi
        return 1
    fi

    if ss -H -ltn "sport = :$port" 2>/dev/null | grep -q .; then
        return 0
    fi
    return 1
}

choose_port() {
    for candidate in 80 8000 8080; do
        if ! port_in_use "$candidate"; then
            printf '%s' "$candidate"
            return 0
        fi
    done

    candidate=8081
    while [ "$candidate" -le 8099 ]; do
        if ! port_in_use "$candidate"; then
            printf '%s' "$candidate"
            return 0
        fi
        candidate=$((candidate + 1))
    done

    return 1
}

app_port=$(choose_port) || fail "No available app port found in the configured range."

printf 'Creating Laravel application "%s"...\n' "$app_name"
docker run --rm --pull=missing \
    --user "$uid:$gid" \
    -e HOME=/tmp \
    -e COMPOSER_HOME=/tmp/composer \
    -v "$project_root:/opt" \
    -w /opt \
    "$bootstrap_image" \
    bash -c 'laravel new "$1" --no-interaction' installer "$app_name"

printf 'Adding Skipper Compose configuration...\n'
curl -fsSL "$raw_base/docker-compose.yml" -o "$project_dir/docker-compose.yml"
if [ "$sql_server_version" = 2022 ] || [ "$php_option_seen" -eq 1 ]; then
    compose_tmp="$project_dir/docker-compose.yml.tmp"
    if ! sed \
        -e "s|ghcr.io/paper9oll/skipper:latest|$skipper_image|" \
        -e "s|mcr.microsoft.com/mssql/server:2025-latest|mcr.microsoft.com/mssql/server:${sql_server_version}-latest|" \
        -e "s|MSSQL_PID: EnterpriseDeveloper|MSSQL_PID: $mssql_pid|" \
        "$project_dir/docker-compose.yml" >"$compose_tmp"; then
        rm -f "$compose_tmp"
        fail "Could not select the requested images in docker-compose.yml."
    fi
    if ! grep -Fq "$skipper_image" "$compose_tmp" ||
        ! grep -Fq "mcr.microsoft.com/mssql/server:${sql_server_version}-latest" "$compose_tmp" ||
        ! grep -Fq "MSSQL_PID: $mssql_pid" "$compose_tmp"; then
        rm -f "$compose_tmp"
        fail "Could not verify the requested image selection in docker-compose.yml."
    fi
    if [ "$sql_server_version" = 2022 ] &&
        grep -Fq 'mcr.microsoft.com/mssql/server:2025-latest' "$compose_tmp"; then
        rm -f "$compose_tmp"
        fail "Could not verify the requested image selection in docker-compose.yml."
    fi
    mv "$compose_tmp" "$project_dir/docker-compose.yml"
fi

printf 'Adding VS Code Dev Container configuration...\n'
mkdir -p "$project_dir/.devcontainer"
curl -fsSL "$raw_base/.devcontainer/devcontainer.json" -o "$project_dir/.devcontainer/devcontainer.json"

printf 'Configuring Laravel and SQL Server...\n'
docker run --rm \
    --user "$uid:$gid" \
    -e "APP_PORT=$app_port" \
    -e VITE_PORT=5173 \
    -v "$project_dir:/app" \
    -w /app \
    --entrypoint php \
    "$skipper_image" \
    -r '
function key_matches(array $lines, string $key, bool $active_only = false): array {
    $matches = [];
    foreach ($lines as $index => $line) {
        $prefix = $active_only ? "" : "(?:#\\s*)?";
        if (preg_match("/^\\s*" . $prefix . preg_quote($key, "/") . "\\s*=/", $line)) {
            $matches[] = $index;
        }
    }
    return $matches;
}

function key_value(array $lines, string $key): string {
    $matches = key_matches($lines, $key, true);
    if (!$matches) {
        return "";
    }
    $line = $lines[$matches[count($matches) - 1]];
    $value = trim(substr($line, strpos($line, "=") + 1));
    if (strlen($value) >= 2 &&
        (($value[0] === "\"" && substr($value, -1) === "\"") ||
         ($value[0] === "\x27" && substr($value, -1) === "\x27"))) {
        $value = substr($value, 1, -1);
    }
    return $value;
}

function set_key(array &$lines, string $key, string $value, ?string $anchor = null): void {
    $matches = key_matches($lines, $key);
    $line = $key . "=" . $value;
    if ($matches) {
        $first = $matches[0];
        $lines[$first] = $line;
        foreach (array_reverse(array_slice($matches, 1)) as $duplicate) {
            array_splice($lines, $duplicate, 1);
        }
        return;
    }

    if ($anchor !== null) {
        $anchors = key_matches($lines, $anchor);
        if ($anchors) {
            array_splice($lines, $anchors[count($anchors) - 1] + 1, 0, [$line]);
            return;
        }
    }

    if ($lines && end($lines) !== "") {
        $lines[] = "";
    }
    $lines[] = $line;
}

function set_sail_ids(array &$lines): void {
    foreach (["WWWUSER", "WWWGROUP"] as $key) {
        foreach (array_reverse(key_matches($lines, $key)) as $index) {
            array_splice($lines, $index, 1);
        }
    }

    $anchors = key_matches($lines, "BCRYPT_ROUNDS", true);
    if (!$anchors) {
        fwrite(STDERR, "Could not find BCRYPT_ROUNDS in .env.\n");
        exit(1);
    }

    $index = $anchors[count($anchors) - 1] + 1;
    array_splice($lines, $index, 0, ["", "WWWUSER=1000", "WWWGROUP=1000"]);
}

function valid_password(string $password): bool {
    $groups = 0;
    $groups += preg_match("/[A-Z]/", $password) ? 1 : 0;
    $groups += preg_match("/[a-z]/", $password) ? 1 : 0;
    $groups += preg_match("/[0-9]/", $password) ? 1 : 0;
    $groups += preg_match("/[^A-Za-z0-9\\s]/", $password) ? 1 : 0;
    return strlen($password) >= 8 && $groups >= 3 && !preg_match("/\\s/", $password);
}

function make_password(): string {
    $sets = [
        "ABCDEFGHJKLMNPQRSTUVWXYZ",
        "abcdefghijkmnopqrstuvwxyz",
        "23456789",
        "!@%_-+=",
    ];
    $alphabet = implode("", $sets);
    $characters = [];
    foreach ($sets as $set) {
        $characters[] = $set[random_int(0, strlen($set) - 1)];
    }
    while (count($characters) < 32) {
        $characters[] = $alphabet[random_int(0, strlen($alphabet) - 1)];
    }
    for ($index = count($characters) - 1; $index > 0; $index--) {
        $other = random_int(0, $index);
        [$characters[$index], $characters[$other]] = [$characters[$other], $characters[$index]];
    }
    return implode("", $characters);
}

$env_path = ".env";
$lines = file($env_path, FILE_IGNORE_NEW_LINES);
if ($lines === false) {
    fwrite(STDERR, "Could not read .env.\n");
    exit(1);
}

$db_password = key_value($lines, "DB_PASSWORD");
if ($db_password === "") {
    $db_password = make_password();
} elseif (!valid_password($db_password)) {
    fwrite(STDERR, "DB_PASSWORD is set but does not satisfy SQL Server password requirements.\n");
    exit(1);
}

$root_password = key_value($lines, "DB_ROOT_PASSWORD");
if ($root_password === "") {
    $root_password = make_password();
} elseif (!valid_password($root_password)) {
    fwrite(STDERR, "DB_ROOT_PASSWORD is set but does not satisfy SQL Server password requirements.\n");
    exit(1);
}

$port = getenv("APP_PORT");
$app_url = key_value($lines, "APP_URL");
if ($app_url === "" || preg_match("#^https?://localhost(?::[0-9]+)?$#", $app_url)) {
    set_key($lines, "APP_URL", "http://localhost:" . $port);
}

set_key($lines, "APP_PORT", $port, "APP_URL");
set_key($lines, "VITE_PORT", getenv("VITE_PORT"), "VITE_APP_NAME");
set_sail_ids($lines);
set_key($lines, "DB_CONNECTION", "sqlsrv");
set_key($lines, "DB_PORT", key_value($lines, "DB_PORT") ?: "1433");
set_key($lines, "DB_DATABASE", key_value($lines, "DB_DATABASE") ?: "laravel");
set_key($lines, "DB_USERNAME", key_value($lines, "DB_USERNAME") ?: "laravel");
set_key($lines, "DB_PASSWORD", $db_password);
set_key($lines, "DB_ROOT_PASSWORD", $root_password, "DB_PASSWORD");
set_key($lines, "DB_ENCRYPT", "yes", "DB_ROOT_PASSWORD");
set_key($lines, "DB_TRUST_SERVER_CERTIFICATE", "true", "DB_ENCRYPT");

if (key_value($lines, "APP_KEY") === "") {
    fwrite(STDERR, "Laravel did not generate APP_KEY during project creation.\n");
    exit(1);
}

$config_path = "config/database.php";
$config = file_get_contents($config_path);
if ($config === false) {
    fwrite(STDERR, "Could not read config/database.php.\n");
    exit(1);
}
$config = preg_replace(
    "/^(\\s*)\\/\\/\\s*(\x27encrypt\x27\\s*=>\\s*env\\(\x27DB_ENCRYPT\x27,\\s*\x27yes\x27\\),)$/m",
    "$1$2",
    $config,
    1,
    $encrypt_count
);
$config = preg_replace(
    "/^(\\s*)\\/\\/\\s*(\x27trust_server_certificate\x27\\s*=>\\s*env\\(\x27DB_TRUST_SERVER_CERTIFICATE\x27,\\s*\x27false\x27\\),)$/m",
    "$1$2",
    $config,
    1,
    $trust_count
);
if ($encrypt_count !== 1 || $trust_count !== 1) {
    fwrite(STDERR, "Could not enable SQL Server TLS settings in config/database.php.\n");
    exit(1);
}

if (file_put_contents($env_path, implode(PHP_EOL, $lines) . PHP_EOL) === false ||
    file_put_contents($config_path, $config) === false) {
    fwrite(STDERR, "Could not write Laravel configuration.\n");
    exit(1);
}
'

cd "$project_dir"

printf 'Installing Laravel Octane and building frontend assets...\n'
docker compose run --rm --no-deps \
    --entrypoint composer laravel.test require --dev laravel/octane </dev/null
docker compose run --rm --no-deps --entrypoint npm laravel.test install </dev/null
docker compose run --rm --no-deps --entrypoint npm laravel.test run build </dev/null

printf 'Starting SQL Server and waiting for it to become healthy...\n'
docker compose up -d sqlsrv
sqlsrv_id=$(docker compose ps -q sqlsrv)
[ -n "$sqlsrv_id" ] || fail "SQL Server container was not created."

healthy=0
attempt=0
while [ "$attempt" -lt 150 ]; do
    status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}missing{{end}}' "$sqlsrv_id" 2>/dev/null || printf 'missing')
    if [ "$status" = healthy ]; then
        healthy=1
        break
    fi
    if [ "$status" = unhealthy ] || [ "$status" = missing ]; then
        docker compose logs --tail=60 sqlsrv >&2
        fail "SQL Server did not become healthy."
    fi
    attempt=$((attempt + 1))
    sleep 2
done
[ "$healthy" -eq 1 ] || {
    docker compose logs --tail=60 sqlsrv >&2
    fail "Timed out waiting for SQL Server to become healthy."
}

printf 'Running Laravel migrations against SQL Server...\n'
docker compose run --rm --no-deps \
    --entrypoint /usr/local/bin/start-container \
    laravel.test php artisan migrate --force </dev/null

printf 'Starting the Skipper application...\n'
compose_log=$(mktemp)
trap 'rm -f "$compose_log"' 0 HUP INT TERM
tried_ports=" $app_port "

while :; do
    if docker compose up -d >"$compose_log" 2>&1; then
        cat "$compose_log"
        break
    fi

    cat "$compose_log" >&2
    if ! grep -Eqi 'port is already allocated|address already in use|failed to bind|bind for .* failed' "$compose_log"; then
        fail "Docker Compose could not start the application; see the error above."
    fi
    if ! grep -Eq "[: ]${app_port}([: ]|$)" "$compose_log"; then
        fail "Docker Compose reported a port conflict, but not for the app port; see the error above."
    fi

    next_port=
    for candidate in 80 8000 8080; do
        case "$tried_ports" in *" $candidate "*) continue ;; esac
        if ! port_in_use "$candidate"; then
            next_port=$candidate
            break
        fi
    done
    if [ -z "$next_port" ]; then
        candidate=8081
        while [ "$candidate" -le 8099 ]; do
            case "$tried_ports" in
                *" $candidate "*) candidate=$((candidate + 1)); continue ;;
            esac
            if ! port_in_use "$candidate"; then
                next_port=$candidate
                break
            fi
            candidate=$((candidate + 1))
        done
    fi
    [ -n "$next_port" ] || fail "No fallback app port is available."
    tried_ports="$tried_ports $next_port"
    previous_port=$app_port
    app_port=$next_port

    docker run --rm \
        --user "$uid:$gid" \
        -e "APP_PORT=$app_port" \
        -e "PREVIOUS_APP_PORT=$previous_port" \
        -v "$project_dir:/app" \
        -w /app \
        --entrypoint php \
        "$skipper_image" \
        -r '
$lines = file(".env", FILE_IGNORE_NEW_LINES);
if ($lines === false) {
    fwrite(STDERR, "Could not read .env.\n");
    exit(1);
}
$updated = false;
$previous = getenv("PREVIOUS_APP_PORT");
foreach ($lines as &$line) {
    if (preg_match("/^\\s*(?:#\\s*)?APP_PORT\\s*=/", $line)) {
        $line = "APP_PORT=" . getenv("APP_PORT");
        $updated = true;
        continue;
    }
    if (preg_match("/^\\s*APP_URL\\s*=/", $line)) {
        $current = trim(substr($line, strpos($line, "=") + 1));
        if ($current === "http://localhost:" . $previous || $current === "http://localhost") {
            $line = "APP_URL=http://localhost:" . getenv("APP_PORT");
        }
    }
}
unset($line);
if (!$updated || file_put_contents(".env", implode(PHP_EOL, $lines) . PHP_EOL) === false) {
    fwrite(STDERR, "Could not update APP_PORT in .env.\n");
    exit(1);
}
'
done

healthy=0
attempt=0
app_id=$(docker compose ps -q laravel.test)
while [ -n "$app_id" ] && [ "$attempt" -lt 45 ]; do
    status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}missing{{end}}' "$app_id" 2>/dev/null || printf 'missing')
    if [ "$status" = healthy ]; then
        healthy=1
        break
    fi
    if [ "$status" = unhealthy ] || [ "$status" = missing ]; then
        docker compose logs --tail=60 laravel.test >&2
        fail "The Laravel application did not become healthy."
    fi
    attempt=$((attempt + 1))
    sleep 2
done
[ "$healthy" -eq 1 ] || {
    docker compose logs --tail=60 laravel.test >&2
    fail "Timed out waiting for the Laravel application to become healthy."
}

printf '\nLaravel app is available at http://localhost:%s\n' "$app_port"
printf 'Generated database credentials are stored in %s/.env\n' "$project_dir"
