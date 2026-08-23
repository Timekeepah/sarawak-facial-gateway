@echo off
setlocal EnableExtensions
cd /d "%~dp0"

echo [SFG] Setting up the one-unit registration base package...
if not exist ".venv\Scripts\python.exe" py -3.10 -m venv ".venv" || exit /b 1
if not exist ".venv-ocr\Scripts\python.exe" py -3.10 -m venv ".venv-ocr" || exit /b 1

".venv\Scripts\python.exe" -m pip install --upgrade pip==26.2.1 || exit /b 1
".venv\Scripts\python.exe" -m pip install -r "internal\biometric-core\requirements-biometric-core.lock.txt" || exit /b 1
".venv-ocr\Scripts\python.exe" -m pip install --upgrade pip==26.2.1 || exit /b 1
".venv-ocr\Scripts\python.exe" -m pip install -r "requirements-ocr.lock.txt" || exit /b 1

set "PYTHONPATH=%CD%\src;%CD%\internal\biometric-core\src"
".venv\Scripts\python.exe" "tools\acquire_biometric_models.py" || exit /b 1

set "PADDLEOCR_LANG=en"
set "PADDLEOCR_MODEL_DIR=%CD%\.paddleocr-models"
set "PADDLE_PDX_CACHE_HOME=%PADDLEOCR_MODEL_DIR%"
set "PADDLE_PDX_MODEL_SOURCE=bos"
set "PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK=True"
".venv-ocr\Scripts\python.exe" "tools\initialize_ocr_models.py" || exit /b 1

call verify.cmd || exit /b 1
echo [SFG] Registration base package is ready.
exit /b 0
