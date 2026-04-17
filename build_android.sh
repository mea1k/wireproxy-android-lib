#!/usr/bin/env bash
#
# build_android.sh — кросс-компиляция wireproxy-awg в libwireproxy.so для Android arm64.
#
# Требования:
#   1. Go >= 1.21 (должен быть в PATH)
#   2. Android NDK (r25+)  — задайте переменную ANDROID_NDK_HOME
#   3. Linux или macOS хост для кросс-компиляции
#
# Использование:
#   export ANDROID_NDK_HOME=/path/to/android-ndk-r26d
#   bash build_android.sh
#
set -euo pipefail

# ---------- настройки ----------
MIN_SDK_VERSION="${MIN_SDK_VERSION:-21}"
OUTPUT="${OUTPUT:-libwireproxy.so}"
# -------------------------------

if [ -z "${ANDROID_NDK_HOME:-}" ]; then
  echo "❌  Переменная ANDROID_NDK_HOME не задана."
  echo "    Пример: export ANDROID_NDK_HOME=\$HOME/Android/Sdk/ndk/26.3.11579264"
  exit 1
fi

# Определяем хост-ОС
HOST_OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$HOST_OS" in
  linux*)  HOST_TAG="linux-x86_64"   ;;
  darwin*) HOST_TAG="darwin-x86_64"  ;;
  *)       echo "❌  Неподдерживаемая хост-ОС: $HOST_OS"; exit 1 ;;
esac

TOOLCHAIN="${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/${HOST_TAG}"
CC="${TOOLCHAIN}/bin/aarch64-linux-android${MIN_SDK_VERSION}-clang"

if [ ! -x "$CC" ]; then
  echo "❌  Компилятор не найден: $CC"
  echo "    Убедитесь, что NDK установлен и MIN_SDK_VERSION=${MIN_SDK_VERSION} корректна."
  exit 1
fi

echo "🔧  CC            = ${CC}"
echo "🔧  GOOS          = android"
echo "🔧  GOARCH        = arm64"
echo "🔧  CGO_ENABLED   = 1"
echo "🔧  buildmode     = c-shared"
echo "🔧  output        = ${OUTPUT}"
echo ""

CGO_ENABLED=1 \
GOOS=android \
GOARCH=arm64 \
CC="$CC" \
go build \
  -buildmode=c-shared \
  -trimpath \
  -ldflags="-s -w" \
  -o "${OUTPUT}" \
  ./cmd/wireproxy

echo ""
echo "✅  Готово! Файл: $(realpath "${OUTPUT}")"
echo "    Размер: $(du -h "${OUTPUT}" | cut -f1)"
echo ""
echo "Файлы, которые нужно положить в приложение:"
echo "  - ${OUTPUT}          (собственно библиотека)"
echo "  - libwireproxy.h     (автоматически сгенерированный заголовок, можно не использовать)"
