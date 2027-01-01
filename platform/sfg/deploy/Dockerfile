# Build from platform/sfg. Supply the four verified models at run time.
FROM python:3.12-slim-bookworm
WORKDIR /sfg
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN apt-get update && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*
COPY api/requirements.txt api/requirements-biometric.txt ./api/
RUN python -m pip install --no-cache-dir -r api/requirements.txt -r api/requirements-biometric.txt
# Keep .env, .runtime, tests, cached bytecode and model payloads out of layers.
COPY api/*.py ./api/
COPY api/repositories/*.py ./api/repositories/
COPY api/routers/*.py ./api/routers/
COPY api/services/*.py ./api/services/
COPY biometric/config/registration-core.example.json ./biometric/config/
COPY biometric/src/sfg_registration_core/*.py ./biometric/src/sfg_registration_core/
COPY biometric/internal/biometric-core/src/sfg_biometric_core/*.py ./biometric/internal/biometric-core/src/sfg_biometric_core/
ARG SFG_UID=10001
RUN chmod -R a+rX api biometric && mkdir -p api/.runtime \
    && chown "$SFG_UID:$SFG_UID" api/.runtime && chmod 700 api/.runtime
USER ${SFG_UID}:${SFG_UID}
EXPOSE 8765
CMD ["python", "-m", "uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "8765", "--workers", "1", "--no-access-log"]
