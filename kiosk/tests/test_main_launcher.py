from __future__ import annotations

import importlib.util
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[2]
LAUNCHER = ROOT / "scripts" / "run_demo.py"


def _load_launcher():
    spec = importlib.util.spec_from_file_location("sfg_main_demo_launcher", LAUNCHER)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def test_launcher_uses_only_main_project_roots():
    launcher = _load_launcher()
    plans = launcher.service_specs({})

    assert launcher.ROOT == ROOT
    assert launcher.PLATFORM_ROOT == ROOT / "platform" / "sfg"
    assert launcher.KIOSK_WEB == ROOT / "kiosk" / "web"
    assert launcher.PLATFORM_PYTHON == ROOT / "platform" / "sfg" / ".venv-main" / "Scripts" / "python.exe"
    assert launcher.KIOSK_PYTHON == ROOT / "kiosk" / "service" / ".venv" / "Scripts" / "python.exe"
    assert [plan.name for plan in plans] == ["Platform API", "Platform web", "Kiosk API", "Kiosk web"]
    assert all(plan.cwd == ROOT or ROOT in plan.cwd.parents for plan in plans)
    assert all("Sarawak Facial Gateway-final-demo" not in str(plan.command) for plan in plans)
    assert all("Sarawak Facial Gateway-kiosk-v1" not in str(plan.command) for plan in plans)
