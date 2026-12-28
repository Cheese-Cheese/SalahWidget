#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> 1/4: Checking install.sh syntax (bash -n)"
bash -n install.sh
echo "PASS: bash -n install.sh"

echo ""
echo "==> 2/4: Linting QML files (qmllint)"
if command -v qmllint >/dev/null 2>&1; then
    qmllint SalahWidget.qml shell.qml
    echo "PASS: qmllint"
else
    echo "SKIP: qmllint not installed"
fi

echo ""
echo "==> 3/4: Running QtTest QML unit tests (qmltestrunner)"
QMLTEST=""
for candidate in /usr/lib/qt6/bin/qmltestrunner qmltestrunner-qt6 qmltestrunner; do
    if command -v "$candidate" >/dev/null 2>&1; then
        QMLTEST="$candidate"
        break
    fi
done
if [[ -n "$QMLTEST" ]]; then
    QT_QPA_PLATFORM=offscreen "$QMLTEST" \
        -input "$ROOT_DIR/tests/tst_salah.qml" \
        -import "$ROOT_DIR/tests/mocks"
    echo "PASS: qmltestrunner ($QMLTEST)"
else
    echo "SKIP: qmltestrunner not installed"
fi

echo ""
echo "==> 4/4: Running sandboxed install.sh round-trip tests"
python3 tests/test_installer.py
echo ""
echo "All regression checks passed!"
