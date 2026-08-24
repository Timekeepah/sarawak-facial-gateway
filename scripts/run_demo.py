"""Run the canonical SFG platform and kiosk stack from the main project only."""

from __future__ import annotations

import os
import shutil
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / ".env.local"
PLATFORM_ROOT = ROOT / "platform" / "sfg"
PLATFORM_WEB = PLATFORM_ROOT / "web"
PLATFORM_WEB_ENV = PLATFORM_WEB / ".env.local"
PLATFORM_PYTHON = PLATFORM_ROOT / ".venv-main" / "Scripts" / "python.exe"
KIOSK_WEB = ROOT / "kiosk" / "web"
KIOSK_PYTHON = ROOT / "kiosk" / "service" / ".venv" / "Scripts" / "python.exe"

PLATFORM_API_URL = "http://127.0.0.1:8000"
PLATFORM_URL = "http://127.0.0.1:5500"
KIOSK_API_URL = "http://127.0.0.1:8100"
KIOSK_URL = "http://127.0.0.1:5173/?kiosk_id=SFG-KIOSK-001"
PORTS = (8000, 5500, 8100, 5173)


class LauncherError(RuntimeError):
    pass


@dataclass(frozen=True, slots=True)
class ServiceSpec:
    name: str
    command: tuple[str, ...]
    cwd: Path
    environment: dict[str, str]


@dataclass(slots=True)
class RunningService:
    name: str
    process: subprocess.Popen


def npm_command(*arguments: str) -> tuple[str, ...]:
    npm = shutil.which("npm")
    if not npm:
        raise LauncherError("Node.js/npm was not found.")
    if os.name == "nt":
        return (os.environ.get("COMSPEC", "cmd.exe"), "/c", npm, *arguments)
    return (npm, *arguments)


def load_kiosk_environment() -> dict[str, str]:
    if not ENV_FILE.is_file():
        raise LauncherError(f"{ENV_FILE} is missing.")
    environment = os.environ.copy()
    for raw in ENV_FILE.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        environment[key.strip()] = value.strip()
    environment["PYTHONPATH"] = os.pathsep.join(
        str(path)
        for path in (
            ROOT / "kiosk" / "service",
            ROOT / "biometric-core" / "src",
            ROOT / "SFG_Registration_Core_v1" / "src",
        )
    )
    environment["PYTHONDONTWRITEBYTECODE"] = "1"
    environment["PYTHONUNBUFFERED"] = "1"
    if not environment.get("BIOMETRIC_TEMPLATE_ENCRYPTION_KEY"):
        raise LauncherError("BIOMETRIC_TEMPLATE_ENCRYPTION_KEY is missing.")
    return environment


def load_platform_environment() -> dict[str, str]:
    """Give the API the browser-safe Supabase identity configuration."""

    environment = os.environ.copy()
    if PLATFORM_WEB_ENV.is_file():
        browser_config: dict[str, str] = {}
        for raw in PLATFORM_WEB_ENV.read_text(encoding="utf-8").splitlines():
            line = raw.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            browser_config[key.strip()] = value.strip()
        if browser_config.get("VITE_SUPABASE_URL"):
            environment["SUPABASE_URL"] = browser_config["VITE_SUPABASE_URL"]
        if browser_config.get("VITE_SUPABASE_PUBLISHABLE_KEY"):
            environment["SUPABASE_PUBLISHABLE_KEY"] = browser_config[
                "VITE_SUPABASE_PUBLISHABLE_KEY"
            ]
    environment["PYTHONDONTWRITEBYTECODE"] = "1"
    environment["PYTHONUNBUFFERED"] = "1"
    return environment


def service_specs(kiosk_environment: dict[str, str]) -> tuple[ServiceSpec, ...]:
    platform_environment = load_platform_environment()
    platform_web_environment = {
        **platform_environment,
        "VITE_DATA_MODE": "supabase",
        "VITE_API_BASE_URL": PLATFORM_API_URL,
    }
    kiosk_web_environment = os.environ.copy()
    return (
        ServiceSpec(
            "Platform API",
            (str(PLATFORM_PYTHON), "-m", "uvicorn", "api.main:app", "--host", "127.0.0.1", "--port", "8000"),
            PLATFORM_ROOT,
            platform_environment,
        ),
        ServiceSpec("Platform web", npm_command("run", "dev"), PLATFORM_WEB, platform_web_environment),
        ServiceSpec(
            "Kiosk API",
            (str(KIOSK_PYTHON), "-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", "8100"),
            ROOT,
            kiosk_environment,
        ),
        ServiceSpec("Kiosk web", npm_command("run", "dev"), KIOSK_WEB, kiosk_web_environment),
    )


def ensure_layout() -> None:
    required = (PLATFORM_PYTHON, KIOSK_PYTHON, PLATFORM_WEB / "package.json", KIOSK_WEB / "package.json")
    missing = [str(path) for path in required if not path.exists()]
    if missing:
        raise LauncherError("Missing runtime path(s): " + ", ".join(missing))


def port_open(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.25)
        return sock.connect_ex(("127.0.0.1", port)) == 0


def ensure_ports_free() -> None:
    busy = [str(port) for port in PORTS if port_open(port)]
    if busy:
        raise LauncherError("Close the existing server(s) on port(s): " + ", ".join(busy))


def http_status(url: str) -> int | None:
    try:
        with urllib.request.urlopen(url, timeout=1) as response:
            return response.status
    except urllib.error.HTTPError as error:
        return error.code
    except (OSError, urllib.error.URLError):
        return None


def ready() -> bool:
    return (
        http_status(f"{PLATFORM_API_URL}/health") == 200
        and http_status(f"{KIOSK_API_URL}/health") == 204
        and port_open(5500)
        and port_open(5173)
    )


def start_services(specs: tuple[ServiceSpec, ...]) -> list[RunningService]:
    options = {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt" else {"start_new_session": True}
    running: list[RunningService] = []
    try:
        for spec in specs:
            print(f"[SFG] Starting {spec.name}...", flush=True)
            process = subprocess.Popen(spec.command, cwd=spec.cwd, env=spec.environment, **options)
            running.append(RunningService(spec.name, process))
    except Exception:
        stop_services(running)
        raise
    return running


def wait_ready(services: list[RunningService], timeout_seconds: float = 90) -> None:
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline:
        stopped = [service.name for service in services if service.process.poll() is not None]
        if stopped:
            raise LauncherError("Service stopped during startup: " + ", ".join(stopped))
        if ready():
            return
        time.sleep(0.5)
    raise LauncherError("The SFG stack did not become ready within 90 seconds.")


def stop_services(services: list[RunningService]) -> None:
    for service in services:
        if service.process.poll() is not None:
            continue
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/PID", str(service.process.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )
        else:
            service.process.terminate()


def monitor(services: list[RunningService]) -> int:
    while True:
        for service in services:
            code = service.process.poll()
            if code is not None:
                print(f"[SFG] {service.name} stopped with exit code {code}.", flush=True)
                return code or 1
        time.sleep(0.5)


def main() -> int:
    services: list[RunningService] = []
    try:
        ensure_layout()
        ensure_ports_free()
        specs = service_specs(load_kiosk_environment())
        services = start_services(specs)
        wait_ready(services)
        print(
            "\nSFG main stack is ready:\n"
            f"  Platform:     {PLATFORM_URL}\n"
            f"  Kiosk:        {KIOSK_URL}\n"
            f"  Platform API: {PLATFORM_API_URL}/health\n"
            f"  Kiosk API:    {KIOSK_API_URL}/health\n"
            "\nPress Ctrl+C once to stop everything.\n",
            flush=True,
        )
        return monitor(services)
    except KeyboardInterrupt:
        return 0
    except LauncherError as error:
        print(f"[SFG] Could not start: {error}", file=sys.stderr, flush=True)
        return 1
    finally:
        stop_services(services)


if __name__ == "__main__":
    raise SystemExit(main())
