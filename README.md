# Skipper

Skipper is a FrankenPHP-based development image for Laravel with Microsoft SQL Server drivers.

## Installation and setup

### Method 1

> [!NOTE]
> This method creates a new Laravel application and sets up Skipper without requiring PHP or Composer to be installed on your host machine. If you already have a Laravel application, use Method 2 instead.

#### 1. Skipper installer

Create a fresh Laravel application and start Skipper by running this from the directory where you want the project created:

```sh
curl -fsSL https://raw.githubusercontent.com/paper9oll/skipper/main/install.sh | sh -s -- my-app
```

Replace `my-app` with the name of the new project.

The installer uses PHP 8.5 and SQL Server 2025 by default. Add `--php 8.4` after the project name to use PHP 8.4, or `--sql-server 2022` to use SQL Server 2022. Both options can be used together:

```sh
curl -fsSL https://raw.githubusercontent.com/paper9oll/skipper/main/install.sh | sh -s -- my-app --php 8.4 --sql-server 2022
```

> [!NOTE]
> Changing an initialized SQL Server 2025 volume to SQL Server 2022 isn't a supported in-place downgrade and may make the existing data inaccessible. Please decide carefully if you want to use the `--sql-server 2022` option for a fresh install.

#### 2. Docker Compose (Optional)

The Skipper installer uses the rolling `:latest` tag, which runs PHP 8.5. To pin the image to a specific version, stop the stack and change to use `:php8.4` or `:php8.5`.

> [!NOTE]
> The SQL Server image is AMD64-only. Keep `platform: linux/amd64` in the Compose file, regardless of your host's CPU architecture. It runs natively on AMD64 and through emulation on ARM64; removing it may prevent SQL Server from starting on ARM64.

#### 3. Configure `.env` (Optional)

Configure the application connection:

```env
APP_PORT=80
VITE_PORT=5173
```

- Set `APP_PORT` to another port if port 80 is already in use on your host.
- Set `VITE_PORT` to another port if port 5173 is already in use on your host.

Configure the container user IDs:

```env
WWWUSER=1000
WWWGROUP=1000
```

- Set `WWWUSER` to the values of `id -u` on your host.
- Set `WWWGROUP` to the values of `id -g` on your host.

> [!TIP]
> Run `id -u` and `id -g` on your host's terminal to get the values.

Configure the SQL Server connection:

```env
DB_PORT=1433
DB_DATABASE=laravel
DB_USERNAME=laravel
DB_PASSWORD=YOUR-EXISTING-STRONG-PASSWORD
DB_ENCRYPT=yes
DB_TRUST_SERVER_CERTIFICATE=true
```

- Update `DB_PASSWORD` to a strong password you want to use to log in to the database.
- Set `DB_PORT` to another port if port 1433 is already in use on your host.
- Set `DB_DATABASE` to your preferred database name.
- Set `DB_USERNAME` to your preferred username.

> [!WARNING]
> **Password is required.** Stop the stack before updating `DB_PASSWORD`. Changing `DB_ROOT_PASSWORD` in `.env` does not change the `sa` password stored in an initialized SQL Server volume. To change that password, follow [Microsoft's instructions](https://learn.microsoft.com/en-us/sql/linux/install-upgrade/quickstart-install-docker?view=sql-server-ver17&tabs=cli&pivots=cs1-bash#change-the-system-administrator-password-1).

#### 4. Laravel Sail (Optional)

Install [Laravel Sail](https://laravel.com/php/docs/sail) by running:

```sh
docker compose exec laravel.test composer require laravel/sail --dev
```

You can also set up a shell alias in your shell configuration file to run Sail commands more easily.

Add this alias to `~/.zshrc` or `~/.bashrc`:

```sh
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'
```

Reload the file for your shell (`source ~/.zshrc` or `source ~/.bashrc`), or open a new terminal.

> [!NOTE]
> Use `php artisan sail:add` to add optional services to this Compose setup. Sail's CLI can also manage the stack and run commands in the app container. Keep `laravel.test` pointed at the Skipper image.

> [!WARNING]
> Don't run `php artisan sail:install` with this setup. It publishes Sail's default Compose configuration and updates `.env`, which can conflict with the Skipper Compose file and settings in this guide.

#### 5. Managing the stack

The installer starts the stack automatically once setup is complete.

To start the stack manually, run this from the Laravel project root:

```sh
docker compose up -d
```

> [!NOTE]
> If you installed Sail, run `./vendor/bin/sail up -d` instead. If you also configured the alias above, you can use `sail up -d`.

To stop the stack, run this from the Laravel project root:

```sh
docker compose down
```

> [!NOTE]
> If you installed Sail, run `./vendor/bin/sail down` instead. If you also configured the alias above, you can use `sail down`.

### Method 2

> [!NOTE]
> This method is for an existing Laravel application and requires PHP and Composer to be installed on your host machine. If you haven't created one yet, follow the [Laravel installation guide](https://laravel.com/php/docs/installation#creating-a-laravel-project) and run the steps below from your Laravel project's root directory. Alternatively, skip these steps and use the Skipper installer above to create a new application without installing PHP or Composer on your host machine.

#### 1. Laravel Octane

Install [Laravel Octane](https://laravel.com/php/docs/octane) by running:

```sh
composer require laravel/octane --dev
```

> [!NOTE]
> Laravel Octane is required to integrate the Laravel application with Skipper's FrankenPHP runtime.

> [!WARNING]
> Only install Octane as a Composer dependency. Don't run `php artisan octane:install` or manually start an Octane server; Skipper manages the server setup and startup.

#### 2. Docker Compose

Download [docker-compose.yml](https://raw.githubusercontent.com/paper9oll/skipper/main/docker-compose.yml) by running:

```sh
curl -fsSL https://raw.githubusercontent.com/paper9oll/skipper/main/docker-compose.yml -o docker-compose.yml
```

Alternatively, download the file in your browser and save it to your Laravel project.

The Skipper image uses the rolling `:latest` tag, which runs PHP 8.5. To pin the image to a specific version, use `:php8.4` or `:php8.5`.

The SQL Server image uses the `:2025-latest` tag, which runs SQL Server 2025. To use SQL Server 2022, use `:2022-latest` and set `MSSQL_PID` to `Developer`.

> [!NOTE]
> The SQL Server image is AMD64-only. Keep `platform: linux/amd64` in the Compose file, regardless of your host's CPU architecture. It runs natively on AMD64 and through emulation on ARM64; removing it may prevent SQL Server from starting on ARM64.

> [!WARNING]
> If you are using SQL Server 2022 with an initialized database volume, changing the tag to `:2025-latest` alone does not upgrade the initialized volume. To upgrade to SQL Server 2025, follow [Microsoft's instructions](https://learn.microsoft.com/en-us/sql/linux/containers/deploy?view=sql-server-ver17#upgrade-sql-server-in-containers).

#### 3. Configure `.env`

Configure the application connection by updating the `.env` file with the following:

```env
APP_PORT=80
VITE_PORT=5173
```

- Set `APP_PORT` to another port if port 80 is already in use on your host.
- Optionally, set `VITE_PORT` to another port if port 5173 is already in use on your host.

Configure the container user IDs by updating the `.env` with the following:

```env
WWWUSER=1000
WWWGROUP=1000
```

- Set `WWWUSER` to the values of `id -u` on your host.
- Set `WWWGROUP` to the values of `id -g` on your host.

> [!TIP]
> Run `id -u` and `id -g` on your host's terminal to get the values.

Configure the SQL Server connection by replacing the database settings in the `.env` file with the following:

```env
DB_PORT=1433
DB_DATABASE=laravel
DB_USERNAME=laravel
DB_PASSWORD=
DB_ROOT_PASSWORD=
DB_ENCRYPT=yes
DB_TRUST_SERVER_CERTIFICATE=true
```

- Set `DB_PASSWORD` to a strong password you want to use to log in to the database.
- Set `DB_ROOT_PASSWORD` to a strong password you want to use for the root user.
- Optionally, set `DB_PORT` to another port if port 1433 is already in use on your host.
- Optionally, set `DB_DATABASE` to your preferred database name.
- Optionally, set `DB_USERNAME` to your preferred username.

> [!WARNING]
> **Password is required.** Set `DB_PASSWORD` and `DB_ROOT_PASSWORD` before starting the stack; neither can be left empty. Changing `DB_ROOT_PASSWORD` in `.env` does not change the `sa` password stored in an initialized SQL Server volume. To change that password, follow [Microsoft's instructions](https://learn.microsoft.com/en-us/sql/linux/install-upgrade/quickstart-install-docker?view=sql-server-ver17&tabs=cli&pivots=cs1-bash#change-the-system-administrator-password-1).

#### 4. Configure `config/database.php`

Update `config/database.php` by uncommenting the following lines in the `sqlsrv` connection to make `DB_ENCRYPT` and `DB_TRUST_SERVER_CERTIFICATE` take effect:

```php
'encrypt' => env('DB_ENCRYPT', 'yes'),
'trust_server_certificate' => env('DB_TRUST_SERVER_CERTIFICATE', 'false'),
```

#### 5. Laravel Sail (Optional)

Install [Laravel Sail](https://laravel.com/php/docs/sail) by running:

```sh
docker compose exec laravel.test composer require laravel/sail --dev
```

You can also set up a shell alias in your shell configuration file to run Sail commands more easily.

Add this alias to `~/.zshrc` or `~/.bashrc`:

```sh
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'
```

Reload the file for your shell (`source ~/.zshrc` or `source ~/.bashrc`), or open a new terminal.

> [!NOTE]
> Use `php artisan sail:add` to add optional services to this Compose setup. Sail's CLI can also manage the stack and run commands in the app container. Keep `laravel.test` pointed at the Skipper image.

> [!WARNING]
> Don't run `php artisan sail:install` with this setup. It publishes Sail's default Compose configuration and updates `.env`, which can conflict with the Skipper Compose file and settings in this guide.

#### 6. Start the stack

From the root of your Laravel project, run:

```sh
docker compose up -d
```

> [!NOTE]
> If you installed Sail, run `./vendor/bin/sail up -d` instead. If you also configured the alias above, you can use `sail up -d`.

## License

This project is licensed under [MIT](LICENSE) and is provided without warranty.

### Third-Party Notices

This project includes third-party components that are subject to their own copyright and license terms. These terms are documented in [Third-Party Notices](THIRD_PARTY_NOTICES.md).
