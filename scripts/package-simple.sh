#!/bin/bash

set -e

BUILD_TYPE="$1"
ARTIFACTS_DIR="$2"
WORK_DIR="/build"

# Получаем ревизию
REVISION_FILE="$WORK_DIR/.revision_counter"
if [ -f "$REVISION_FILE" ]; then
    REVISION=$(cat "$REVISION_FILE")
    REVISION=$(printf "r%04d" $REVISION)
else
    REVISION="r0001"
fi

echo "Создание архива для сборки: $BUILD_TYPE, ревизия: $REVISION"

# Создаем имя архива
ARCHIVE_NAME="nginx_${REVISION}_${BUILD_TYPE}.tar.gz"
ARCHIVE_PATH="$WORK_DIR/artifacts/$ARCHIVE_NAME"

# Проверяем, что директория с артефактами существует
if [ ! -d "$ARTIFACTS_DIR" ]; then
    echo "ОШИБКА: Директория $ARTIFACTS_DIR не найдена"
    exit 1
fi

# Переходим в директорию с артефактами и создаем архив
cd "$ARTIFACTS_DIR"
tar -czf "$ARCHIVE_PATH" .

echo "Архив создан: $ARCHIVE_PATH"
echo "Размер: $(du -h "$ARCHIVE_PATH" | cut -f1)"
echo "Содержимое архива:"
tar -tzf "$ARCHIVE_PATH" | head -5