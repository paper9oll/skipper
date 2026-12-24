# Skipper

Skipper is a FrankenPHP-based development image for Laravel with Microsoft SQL Server drivers.

## Installation and setup

> [!NOTE]
> Start with an existing Laravel application. If you haven't created one yet, follow the [Laravel installation guide](https://laravel.com/php/docs/installation#creating-a-laravel-project). Run the steps below from your Laravel project's root directory.

### 1. Laravel Octane

Install [Laravel Octane](https://laravel.com/php/docs/octane) by running:

```sh
composer require laravel/octane --dev
```

> [!NOTE]
> Laravel Octane is required to integrate the Laravel application with Skipper’s FrankenPHP runtime.

> [!WARNING]
> Only install Octane as a Composer dependency. Don't run `php artisan octane:install` or manually start an Octane server; Skipper manages the server setup and startup.

### 2. Docker Compose

Download [docker-compose.yml](https://raw.githubusercontent.com/paper9oll/laravel-skipper/main/docker-compose.yml) by running:

```sh
curl -fsSL https://raw.githubusercontent.com/paper9oll/laravel-skipper/main/docker-compose.yml -o docker-compose.yml
```

Alternatively, download the file in your browser and save it to your Laravel project.

The Skipper image uses the rolling `:latest` tag, which runs PHP 8.5. To pin the image to a specific version, use `:php8.4` or `:php8.5`.

### 3. Configure `.env`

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

- Set `DB_PASSWORD` to the password you want to use to log in to the database.
- Set `DB_ROOT_PASSWORD` to the password you want to use for the root user.
- Optionally, set `DB_PORT` to another port if port 1433 is already in use on your host.
- Optionally, set `DB_DATABASE` to your preferred database name.
- Optionally, set `DB_USERNAME` to your preferred username.

> [!WARNING]
> **Password is required.** Set `DB_PASSWORD` and `DB_ROOT_PASSWORD` before starting the stack; neither can be left empty. Changing `DB_ROOT_PASSWORD` in `.env` does not change the `sa` password stored in an initialized SQL Server volume. To change that password, follow [Microsoft's instructions](https://learn.microsoft.com/en-us/sql/linux/install-upgrade/quickstart-install-docker?view=sql-server-ver17#change-the-system-administrator-password).

### 4. Configure `config/database.php`

Update `config/database.php` by uncommenting the following lines in the `sqlsrv` connection to make `DB_ENCRYPT` and `DB_TRUST_SERVER_CERTIFICATE` take effect:

```php
'encrypt' => env('DB_ENCRYPT', 'yes'),
'trust_server_certificate' => env('DB_TRUST_SERVER_CERTIFICATE', 'false'),
```

### 5. Laravel Sail (Optional)

Install [Laravel Sail](https://laravel.com/php/docs/sail) by running:

```sh
composer require laravel/sail --dev
```

You can also set up a shell alias to run Sail commands more easily:

```sh
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'
```

> [!NOTE]
> Use `php artisan sail:add` to add optional services to this Compose setup. Sail's CLI can also manage the stack and run commands in the app container. Keep `laravel.test` pointed at the Skipper image.

> [!WARNING]
> Don't run `php artisan sail:install` with this setup. It publishes Sail's default Compose configuration and updates `.env`, which can conflict with the Skipper Compose file and settings in this guide.

### 6. Start the stack

From the root of your Laravel project, run:

```sh
docker compose up -d
```

> [!NOTE]
> If you installed Sail, run `./vendor/bin/sail up -d` instead. If you also configured the alias above, you can use `sail up -d`.

## License

This project is licensed under [MIT](LICENSE) and is provided without warranty.
