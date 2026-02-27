FROM ubuntu:22.04

# Отключаем интерактивные диалоги при установке пакетов
ENV DEBIAN_FRONTEND=noninteractive

# Устанавливаем все необходимые инструменты:
# - build-essential: компиляторы gcc/g++, make
# - curl/wget: для скачивания исходников
# - libpcre3-dev, libssl-dev, zlib1g-dev: зависимости nginx
# - checkinstall: для создания deb пакетов
# - lcov/gcovr: для анализа покрытия кода
# - ccache: для ускорения повторных сборок
# - git
RUN apt-get update && apt-get install -y \
    build-essential \   
    curl \
    wget \
    libpcre3-dev \
    libssl-dev \
    zlib1g-dev \
    checkinstall \
    lcov \
    gcovr \
    ccache \
    git \
    bc \
    && rm -rf /var/lib/apt/lists/*

# Настраиваем ccache - он будет перехватывать вызовы компилятора
# и кэшировать объектные файлы
ENV PATH="/usr/lib/ccache:$PATH"
ENV CCACHE_DIR=/ccache
ENV CCACHE_MAXSIZE=5G

# Создаем рабочую директорию для сборки
WORKDIR /build

# Команда по умолчанию - запускаем bash
CMD ["/bin/bash"]