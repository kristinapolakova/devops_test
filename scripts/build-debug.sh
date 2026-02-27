#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/utils.sh"

NGINX_VERSION="1.24.0"
NGINX_URL="http://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz"
WORK_DIR="/build"
ARTIFACTS_DIR="$WORK_DIR/artifacts/debug"
NGINX_SRC_DIR="$WORK_DIR/nginx-src-debug"

log_info "Начало сборки nginx в режиме Debug"

# Подготовка директорий
log_step "1. Подготовка директорий"
mkdir -p "$WORK_DIR" "$ARTIFACTS_DIR"
cd "$WORK_DIR"

# Скачивание исходников
log_step "2. Скачивание исходников nginx"
if [ ! -f "nginx-${NGINX_VERSION}.tar.gz" ]; then
    wget -q --show-progress "$NGINX_URL" -O "nginx-${NGINX_VERSION}.tar.gz"
fi

# Распаковка
log_step "3. Распаковка исходников"
if [ -d "$NGINX_SRC_DIR" ]; then
    rm -rf "$NGINX_SRC_DIR"
fi
tar -xzf "nginx-${NGINX_VERSION}.tar.gz"
mv "nginx-${NGINX_VERSION}" "$NGINX_SRC_DIR"
cd "$NGINX_SRC_DIR"

# Конфигурация
log_step "4. Конфигурация с отладочной информацией"
export CFLAGS="-O0 -g -m64"
export CXXFLAGS="-O0 -g -m64"

./configure \
    --prefix=/usr/local/nginx \
    --with-http_ssl_module \
    --with-http_stub_status_module \
    --with-debug \
    --with-cc-opt="$CFLAGS" \
    --with-ld-opt="-Wl,-rpath,/usr/local/lib" \
    > "$WORK_DIR/configure-debug.log" 2>&1

check_error "Ошибка при конфигурации"
log_info "Конфигурация завершена"

# Компиляция
log_step "5. Компиляция nginx"
make -j$(nproc) > "$WORK_DIR/make-debug.log" 2>&1
check_error "Ошибка при компиляции"
log_info "Компиляция завершена"

# Установка
log_step "6. Установка в staging директорию"
make install DESTDIR="$ARTIFACTS_DIR" > /dev/null 2>&1
check_error "Ошибка при установке"

# Проверка
log_step "7. Проверка собранного бинарника"
NGINX_BINARY="$ARTIFACTS_DIR/usr/local/nginx/sbin/nginx"
if [ -f "$NGINX_BINARY" ]; then
    SIZE=$(du -h "$NGINX_BINARY" | cut -f1)
    log_info "Размер бинарника: $SIZE"
    $NGINX_BINARY -v 2>&1 | head -1
    log_success "Бинарник работает"
else
    log_error "Бинарник не найден"
    exit 1
fi

log_success "Сборка nginx в режиме Debug завершена"