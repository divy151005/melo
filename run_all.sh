#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

flutter create . --project-name melo --platforms=android,ios
flutter pub get
flutter test
flutter run
