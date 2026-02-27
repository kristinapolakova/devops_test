#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/utils.sh"

NGINX_VERSION="1.24.0"
NGINX_URL="http://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz"
WORK_DIR="/build"
ARTIFACTS_DIR="$WORK_DIR/artifacts/coverage"
REPORTS_DIR="$WORK_DIR/reports"
HISTORY_DIR="$WORK_DIR/history"
NGINX_SRC_DIR="$WORK_DIR/nginx-src-coverage"

log_info "Начало сборки nginx в режиме Coverage"

# Подготовка директорий
log_step "1. Подготовка директорий"
mkdir -p "$WORK_DIR" "$ARTIFACTS_DIR" "$REPORTS_DIR" "$HISTORY_DIR"
cd "$WORK_DIR"

# Скачивание исходников
log_step "2. Скачивание исходников"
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

# Конфигурация для coverage
log_step "4. Конфигурация с поддержкой gcov/lcov"
export CFLAGS="-O0 -g -fprofile-arcs -ftest-coverage -m64"
export CXXFLAGS="-O0 -g -fprofile-arcs -ftest-coverage -m64"
export LDFLAGS="-fprofile-arcs"

./configure \
    --prefix=/usr/local/nginx \
    --with-http_ssl_module \
    --with-http_stub_status_module \
    --with-cc-opt="$CFLAGS" \
    --with-ld-opt="-fprofile-arcs -Wl,-rpath,/usr/local/lib" \
    > "$WORK_DIR/configure-coverage.log" 2>&1

check_error "Ошибка при конфигурации"
log_info "Конфигурация завершена"

# Компиляция
log_step "5. Компиляция"
make -j$(nproc) > "$WORK_DIR/make-coverage.log" 2>&1
check_error "Ошибка при компиляции"

# Установка
log_step "6. Установка"
make install DESTDIR="$ARTIFACTS_DIR" > /dev/null 2>&1
check_error "Ошибка при установке"

# Запуск теста
log_step "7. Запуск интеграционного теста (nginx -v)"
NGINX_BINARY="$ARTIFACTS_DIR/usr/local/nginx/sbin/nginx"
if [ -f "$NGINX_BINARY" ]; then
    $NGINX_BINARY -v 2>&1 | head -1
    log_info "Тест выполнен"
else
    log_error "Бинарник не найден"
    exit 1
fi

# Сбор покрытия
log_step "8. Сбор покрытия кода"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
COVERAGE_REPORT_DIR="$REPORTS_DIR/coverage_$TIMESTAMP"
mkdir -p "$COVERAGE_REPORT_DIR"

lcov --capture \
     --directory "$NGINX_SRC_DIR" \
     --output-file "$COVERAGE_REPORT_DIR/coverage.info" \
     --rc lcov_branch_coverage=1 \
     2>/dev/null || log_warn "lcov capture с предупреждениями"

genhtml "$COVERAGE_REPORT_DIR/coverage.info" \
        --output-directory "$COVERAGE_REPORT_DIR/html" \
        --rc lcov_branch_coverage=1 \
        2>/dev/null || log_warn "genhtml с предупреждениями"

log_info "Отчет сохранен в: $COVERAGE_REPORT_DIR/html"

# Извлечение процента покрытия
log_step "9. Анализ процента покрытия"
COVERAGE_PERCENT="null"
if [ -f "$COVERAGE_REPORT_DIR/html/index.html" ]; then
    COVERAGE_PERCENT=$(grep -oP 'Lines:</td><td class="headerCovTableEntry">\K[0-9.]+' \
                       "$COVERAGE_REPORT_DIR/html/index.html" | head -1)
    if [ -n "$COVERAGE_PERCENT" ]; then
        log_info "Покрытие линий: $COVERAGE_PERCENT%"
    fi
fi

# Сравнение с предыдущим запуском
log_step "10. Сравнение с предыдущим запуском"
PREVIOUS_REPORT=$(ls -t "$HISTORY_DIR"/build_report_*.txt 2>/dev/null | head -1)

if [ -n "$PREVIOUS_REPORT" ]; then
    PREV_COVERAGE=$(grep -oP '"coverage": \K[0-9.]+' "$PREVIOUS_REPORT" | head -1)
    if [ -n "$PREV_COVERAGE" ] && [ "$PREV_COVERAGE" != "null" ]; then
        log_info "Предыдущее покрытие: $PREV_COVERAGE%"
        log_info "Текущее покрытие: $COVERAGE_PERCENT%"
        
        if (( $(echo "$COVERAGE_PERCENT < $PREV_COVERAGE" | bc -l) )); then
            log_error "Покрытие уменьшилось! Прерываем сборку"
            exit 1
        else
            log_success "Покрытие не уменьшилось"
        fi
    fi
fi

log_success "Сборка nginx в режиме Coverage завершена"