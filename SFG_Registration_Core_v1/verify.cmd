@echo off
setlocal EnableExtensions
cd /d "%~dp0"

if not exist ".venv\Scripts\python.exe" (
  echo [SFG] Missing primary environment. Run setup.cmd.
  exit /b 1
)
if not exist ".venv-ocr\Scripts\python.exe" (
  echo [SFG] Missing OCR environment. Run setup.cmd.
  exit /b 1
)

set "PYTHONPATH=%CD%\src;%CD%\internal\biometric-core\src"
set "PADDLEOCR_LANG=en"
set "PADDLEOCR_MODEL_DIR=%CD%\.paddleocr-models"
set "PADDLE_PDX_CACHE_HOME=%PADDLEOCR_MODEL_DIR%"
set "PADDLE_PDX_MODEL_SOURCE=bos"
set "PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK=True"
set "SFG_RUN_REAL_OCR=1"

".venv\Scripts\python.exe" "tools\verify_dependencies.py" "internal\biometric-core\requirements-biometric-core.lock.txt" || exit /b 1
".venv-ocr\Scripts\python.exe" "tools\verify_dependencies.py" "requirements-ocr.lock.txt" || exit /b 1
".venv\Scripts\python.exe" "tools\verify_mother.py" || exit /b 1
".venv\Scripts\python.exe" "tools\verify_contract.py" || exit /b 1
".venv\Scripts\python.exe" "tools\verify_models.py" || exit /b 1
".venv-ocr\Scripts\python.exe" "tools\verify_paddle.py" || exit /b 1
".venv\Scripts\python.exe" -m pytest -q "internal\biometric-core\tests" || exit /b 1
".venv\Scripts\python.exe" -m pytest -q "tests" || exit /b 1

echo [SFG] VERIFY PASS: mother, OCR, privacy, facade, models, dependencies, and contract.
exit /b 0
