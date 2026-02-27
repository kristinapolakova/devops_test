#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/utils.sh"

NGINX_VERSION="1.24.0"
NGINX_URL="http://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz"
WORK_DIR="/build"
ARTIFACTS_DIR="$WORK_DIR/artifacts/release"
NGINX_SRC_DIR="$WORK_DIR/nginx-src-release"

log_info "Начало сборки nginx в режиме Release"

# Подготовка директорий
log_step "1. Подготовка директорий"
mkdir -p "$WORK_DIR" "$ARTIFACTS_DIR"
cd "$WORK_DIR"

# Скачивание исходников
log_step "2. Скачивание исходников nginx"
if [ -f "nginx-${NGINX_VERSION}.tar.gz" ]; then
    log_info "Архив исходников уже существует"
else
    wget -q --show-progress "$NGINX_URL" -O "nginx-${NGINX_VERSION}.tar.gz"
    check_error "Не удалось скачать исходники"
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
log_step "4. Конфигурация сборки с оптимизациями (-O2)"
export CFLAGS="-O2 -m64 -DNDEBUG"
export CXXFLAGS="-O2 -m64 -DNDEBUG"

./configure \
    --prefix=/usr/local/nginx \
    --with-http_ssl_module \
    --with-http_stub_status_module \
    --with-cc-opt="$CFLAGS" \
    --with-ld-opt="-Wl,-rpath,/usr/local/lib" \
    > "$WORK_DIR/configure-release.log" 2>&1

check_error "Ошибка при конфигурации"
log_info "Конфигурация завершена"

# Компиляция
log_step "5. Компиляция nginx"
make -j$(nproc) > "$WORK_DIR/make-release.log" 2>&1
check_error "Ошибка при компиляции"
log_info "Компиляция завершена"

# Установка
log_step "6. Установка в staging директорию"
make install DESTDIR="$ARTIFACTS_DIR" > /dev/null 2>&1
check_error "Ошибка при установке"

# Strip
log_step "7. Удаление отладочной информации (strip)"
NGINX_BINARY="$ARTIFACTS_DIR/usr/local/nginx/sbin/nginx"
if [ -f "$NGINX_BINARY" ]; then
    SIZE_BEFORE=$(du -h "$NGINX_BINARY" | cut -f1)
    log_info "Размер до strip: $SIZE_BEFORE"
    strip "$NGINX_BINARY"
    SIZE_AFTER=$(du -h "$NGINX_BINARY" | cut -f1)
    log_info "Размер после strip: $SIZE_AFTER"
    log_success "Strip выполнен"
else
    log_error "Бинарник не найден"
    exit 1
fi

# Проверка
log_step "8. Проверка собранного бинарника"
$NGINX_BINARY -v 2>&1 | head -1
log_success "Бинарник работает"

# Контрольные суммы
log_step "9. Подсчет контрольных сумм"
cd "$ARTIFACTS_DIR"
find . -type f -exec md5sum {} \; > "$ARTIFACTS_DIR/checksums.md5"

log_success "Сборка nginx в режиме Release завершена"