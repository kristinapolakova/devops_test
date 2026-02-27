#!/bin/bash

# Запуск: ./build_pipeline.sh {release|debug|coverage}

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

source "$SCRIPT_DIR/scripts/utils.sh"

DOCKER_IMAGE="nginx-builder:latest"
WORK_DIR="$SCRIPT_DIR"
HISTORY_DIR="$WORK_DIR/history"

mkdir -p "$HISTORY_DIR"

show_help() {
    echo "Использование: $0 {release|debug|coverage}"
    echo ""
    echo "Типы сборки:"
    echo "  release  - сборка с оптимизациями и strip"
    echo "  debug    - сборка с отладочной информацией"
    echo "  coverage - сборка с анализом покрытия кода"
    echo ""
    echo "Пример:"
    echo "  $0 release"
}

if [ $# -ne 1 ]; then
    log_error "Неверное количество аргументов"
    show_help
    exit 1
fi

BUILD_TYPE="$1"
if [[ ! "$BUILD_TYPE" =~ ^(release|debug|coverage)$ ]]; then
    log_error "Неверный тип сборки: $BUILD_TYPE"
    show_help
    exit 1
fi

# Проверка Docker образа
log_step "1. Проверка Docker образа"
if check_docker_image "$DOCKER_IMAGE"; then
    log_info "Docker образ $DOCKER_IMAGE уже существует"
else
    log_info "Docker образ $DOCKER_IMAGE не найден, начинаем сборку..."
    docker build -t "$DOCKER_IMAGE" -f "$WORK_DIR/Dockerfile" "$WORK_DIR"
    check_error "Не удалось собрать Docker образ"
    log_success "Docker образ успешно собран"
fi

# Подготовка окружения
log_step "2. Подготовка окружения для сборки"

if ! docker volume inspect ccache-volume >/dev/null 2>&1; then
    docker volume create ccache-volume
    log_info "Создан Docker volume для ccache"
fi

REVISION=$(get_next_revision "$WORK_DIR" 2>/dev/null)
log_info "Номер ревизии для этой сборки: $REVISION"

# Запуск сборки в Docker
log_step "3. Запуск сборки типа '$BUILD_TYPE' в Docker контейнере"

docker run --rm \
    -v "$WORK_DIR:/build" \
    -v ccache-volume:/ccache \
    -e CCACHE_DIR=/ccache \
    -e CCACHE_MAXSIZE=5G \
    -w /build \
    "$DOCKER_IMAGE" \
    bash -c "
        set -e
        export PATH=/usr/lib/ccache:\$PATH
        echo '[КОНТЕЙНЕР] Запуск сборки nginx...'
        
        if [ -f \"scripts/build-${BUILD_TYPE}.sh\" ]; then
            bash \"scripts/build-${BUILD_TYPE}.sh\"
        else
            echo '[КОНТЕЙНЕР] ОШИБКА: скрипт scripts/build-${BUILD_TYPE}.sh не найден'
            exit 1
        fi
        
        # СОЗДАЕМ АРХИВ ВМЕСТО DEB ПАКЕТА
        if [ -f \"scripts/package-simple.sh\" ]; then
            echo '[КОНТЕЙНЕР] Создание архива...'
            bash \"scripts/package-simple.sh\" \"${BUILD_TYPE}\" \"/build/artifacts/${BUILD_TYPE}\"
        fi
    "

BUILD_RESULT=$?
if [ $BUILD_RESULT -ne 0 ]; then
    log_error "Сборка завершилась с ошибкой (код: $BUILD_RESULT)"
    exit $BUILD_RESULT
fi

# Создание отчета
log_step "4. Создание отчета о сборке"

COVERAGE_VALUE="null"
if [ "$BUILD_TYPE" = "coverage" ]; then
    LATEST_COVERAGE_DIR=$(ls -dt "$WORK_DIR/reports/coverage_"* 2>/dev/null | head -1)
    if [ -n "$LATEST_COVERAGE_DIR" ] && [ -f "$LATEST_COVERAGE_DIR/html/index.html" ]; then
        COVERAGE_VALUE=$(grep -oP 'Lines:</td><td class="headerCovTableEntry">\K[0-9.]+' \
                         "$LATEST_COVERAGE_DIR/html/index.html" | head -1)
        if [ -z "$COVERAGE_VALUE" ]; then
            COVERAGE_VALUE="null"
        fi
    fi
fi

REPORT_FILE=$(create_build_report "$HISTORY_DIR" "$REVISION" "$BUILD_TYPE" "$COVERAGE_VALUE")

log_success "КОНВЕЙЕР СБОРКИ УСПЕШНО ЗАВЕРШЕН"
log_info "Тип сборки:     $BUILD_TYPE"
log_info "Ревизия:        $REVISION"
if [ "$COVERAGE_VALUE" != "null" ]; then
    log_info "Покрытие:       $COVERAGE_VALUE%"
fi
log_info "Отчет:          $REPORT_FILE"
log_info "Артефакты:      $WORK_DIR/artifacts/$BUILD_TYPE/"
log_info "Архивы:         $WORK_DIR/artifacts/"