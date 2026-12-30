#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
cache=${ASR_CACHE:-$(mktemp -d)}
mkdir -p "$cache" Vendor/PrayerASR Tide/EnglishASR
fetch_asr_package() {
  if [ ! -f "$cache/$1" ]; then
    curl -fsSL "https://github.com/k2-fsa/sherpa-onnx/releases/download/$2" -o "$cache/$1"
  fi
  echo "$3  $cache/$1" | shasum -a 256 --check
  tar -xjf "$cache/$1" -C "$cache"
}
fetch_asr_package ios.tar.bz2 v1.12.23/sherpa-onnx-v1.12.23-ios.tar.bz2 c52065609a118a7e5f1a2880cfb63e75ef72c980e9e3e3f375dfc250d172d68b
fetch_asr_package model.tar.bz2 asr-models/sherpa-onnx-streaming-zipformer-en-2023-06-26.tar.bz2 639e25b578e9e997131402199419c13a941f8e4e198e2da1ce57dbf5cf401282
for arch in ios-arm64 ios-arm64_x86_64-simulator; do
  dest=Vendor/PrayerASR/$arch
  mkdir -p "$dest"
  cp "$cache/build-ios/sherpa-onnx.xcframework/$arch/libsherpa-onnx.a" "$dest/"
  cp "$cache/build-ios/ios-onnxruntime/1.17.1/onnxruntime.xcframework/$arch/onnxruntime.a" "$dest/libonnxruntime.a"
done
cp "$cache/build-ios/sherpa-onnx.xcframework/ios-arm64/Headers/sherpa-onnx/c-api/c-api.h" Vendor/PrayerASR/
model="$cache/sherpa-onnx-streaming-zipformer-en-2023-06-26"
cp "$model"/{tokens.txt,README.md} Tide/EnglishASR/
for part in encoder decoder joiner; do
  cp "$model"/"$part"-*.int8.onnx "Tide/EnglishASR/$part.onnx"
done
