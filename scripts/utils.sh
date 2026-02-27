#!/bin/bash

# utils.sh - Вспомогательные функции

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

# Получение следующей ревизии
get_next_revision() {
    local counter_file="$1/.revision_counter"
    local revision=1
    
    if [ -f "$counter_file" ]; then
        revision=$(($(cat "$counter_file") + 1))
        echo "Предыдущая ревизия: $(cat "$counter_file")" >&2
    else
        echo "Первый запуск, начальная ревизия: 1" >&2
    fi
    
    echo $revision > "$counter_file"
    printf "r%04d" $revision
}

# Создание отчета о сборке
create_build_report() {
    local history_dir="$1"
    local revision="$2"
    local build_type="$3"
    local coverage="$4"
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local report_file="$history_dir/build_report_${timestamp}.txt"
    
    cat > "$report_file" << EOF
{
    "run_id": "${timestamp}",
    "revision": "${revision}",
    "build_type": "${build_type}",
    "coverage": ${coverage:-null},
    "timestamp": "$(date -Iseconds)"
}
EOF
    
    log_info "Отчет о сборке сохранен: $report_file"
    echo "$report_file"
}

# Проверка наличия Docker образа
check_docker_image() {
    local image_name="$1"
    if [[ "$(docker images -q $image_name 2> /dev/null)" == "" ]]; then
        return 1
    else
        return 0
    fi
}

check_error() {
    if [ $? -ne 0 ]; then
        log_error "$1"
        exit 1
    fi
}