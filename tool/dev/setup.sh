#!/usr/bin/env bash
# 새 컨테이너에서 한 번: Flutter(aab.yml 과 같은 버전) · 파이썬 꾸러미. 이미 있으면 건너뛴다.
set -eu; . "$(dirname "$0")/env.sh"
V=$(sed -n 's/.*FLUTTER_VERSION: "\(.*\)"/\1/p' "$R/.github/workflows/aab.yml" | head -1)
if [ ! -x "$SDK/bin/flutter" ]; then
  mkdir -p "$(dirname "$SDK")"
  curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${V}-stable.tar.xz" | tar xJ -C "$(dirname "$SDK")"
  git config --global --add safe.directory "$SDK"
fi
python3 -c "import PIL, numpy, scipy" 2>/dev/null || pip install -q pillow numpy scipy
command -v ffmpeg >/dev/null || echo "ffmpeg 없음: 영상 · 소리를 만들 때만 필요 (apt-get install -y ffmpeg)"
cd "$R"; flutter --version 2>/dev/null | grep -m1 "^Flutter"; flutter pub get >/dev/null && echo "준비 끝"
