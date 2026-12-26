"""Rust hesap motoru koprusu (ctypes).

Tum fizik hesaplari (M1-M6 + dogalgaz <=50 mbar) YALNIZCA
`isi-kaybi-engine` crate'inden gecer. Bu dosyada hesap formulu yoktur.

C ABI sozlesmesi: UTF-8 JSON girer, UTF-8 JSON doner; donen isaretci
`isi_kaybi_free_string` ile serbest birakilir.
"""

from __future__ import annotations

import ctypes
import json
import os
import threading
from pathlib import Path
from typing import Any

MAX_PAYLOAD_BYTES = 256 * 1024

ROOT = Path(__file__).resolve().parents[1]  # v2/
_CANDIDATES = [
    ROOT / "engine" / "target" / "release" / "isi_kaybi_engine.dll",
    ROOT / "engine" / "target" / "release" / "libisi_kaybi_engine.so",
    Path("D:/rust/target/release/isi_kaybi_engine.dll"),
    ROOT / "engine" / "target" / "debug" / "isi_kaybi_engine.dll",
]


class RustEngineError(RuntimeError):
    def __init__(self, error_code: str, message: str, http_status: int = 422) -> None:
        super().__init__(f"{error_code}: {message}")
        self.error_code = error_code
        self.message = message
        self.http_status = http_status

    def as_detail(self) -> dict[str, Any]:
        return {
            "code": self.error_code,
            "detail": self.message,
            "http_status": self.http_status,
        }


class RustBridge:
    def __init__(self, library_path: str | Path | None = None) -> None:
        path = Path(library_path) if library_path else self._discover()
        self.path = path
        self._lock = threading.Lock()
        self._lib = ctypes.CDLL(str(path))
        self._lib.isi_kaybi_calculate_project_json.argtypes = [ctypes.c_char_p]
        self._lib.isi_kaybi_calculate_project_json.restype = ctypes.c_void_p
        self._lib.isi_kaybi_run_tool_json.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
        self._lib.isi_kaybi_run_tool_json.restype = ctypes.c_void_p
        self._lib.isi_kaybi_u_value_json.argtypes = [ctypes.c_char_p]
        self._lib.isi_kaybi_u_value_json.restype = ctypes.c_void_p
        self._lib.isi_kaybi_reference_json.argtypes = []
        self._lib.isi_kaybi_reference_json.restype = ctypes.c_void_p
        self._lib.isi_kaybi_free_string.argtypes = [ctypes.c_void_p]
        self._lib.isi_kaybi_free_string.restype = None

    @staticmethod
    def _discover() -> Path:
        override = os.environ.get("ISI_ENGINE_LIB")
        if override:
            return Path(override)
        for candidate in _CANDIDATES:
            if candidate.exists():
                return candidate
        raise FileNotFoundError(
            "isi_kaybi_engine kutuphanesi bulunamadi; "
            "`cargo build --release` calistirin veya ISI_ENGINE_LIB ayarlayin."
        )

    def _consume(self, ptr: int | None) -> dict[str, Any]:
        if not ptr:
            raise RustEngineError("ENGINE_NULL", "Motor bos yanit dondurdu.")
        try:
            raw = ctypes.string_at(ptr).decode("utf-8")
        finally:
            self._lib.isi_kaybi_free_string(ptr)
        payload = json.loads(raw)
        if not payload.get("ok"):
            error = payload.get("error") or {}
            raise RustEngineError(
                error.get("error_code", "ENGINE_ERROR"),
                error.get("message", "Motor hatasi."),
                int(error.get("http_status", 422)),
            )
        return payload.get("data")

    def _call(self, function, *args: bytes) -> dict[str, Any]:
        with self._lock:
            return self._consume(function(*args))

    def calculate_project(self, payload: dict[str, Any]) -> dict[str, Any]:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        if len(body) > MAX_PAYLOAD_BYTES:
            raise RustEngineError(
                "PAYLOAD_TOO_LARGE", "Girdi 256 KB sinirini asiyor.", 413
            )
        return self._call(self._lib.isi_kaybi_calculate_project_json, body)

    def run_tool(self, tool: str, payload: dict[str, Any]) -> dict[str, Any]:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        if len(body) > MAX_PAYLOAD_BYTES:
            raise RustEngineError(
                "PAYLOAD_TOO_LARGE", "Girdi 256 KB sinirini asiyor.", 413
            )
        return self._call(
            self._lib.isi_kaybi_run_tool_json, tool.encode("utf-8"), body
        )

    def u_value(self, payload: dict[str, Any]) -> dict[str, Any]:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        if len(body) > MAX_PAYLOAD_BYTES:
            raise RustEngineError(
                "PAYLOAD_TOO_LARGE", "Girdi 256 KB sinirini asiyor.", 413
            )
        return self._call(self._lib.isi_kaybi_u_value_json, body)

    def reference(self) -> dict[str, Any]:
        with self._lock:
            return self._consume(self._lib.isi_kaybi_reference_json())


_bridge: RustBridge | None = None
_bridge_lock = threading.Lock()


def get_bridge() -> RustBridge:
    global _bridge
    if _bridge is None:
        with _bridge_lock:
            if _bridge is None:
                _bridge = RustBridge()
    return _bridge


def calculate_project(payload: dict[str, Any]) -> dict[str, Any]:
    return get_bridge().calculate_project(payload)


def run_tool(tool: str, payload: dict[str, Any]) -> dict[str, Any]:
    return get_bridge().run_tool(tool, payload)


def u_value(payload: dict[str, Any]) -> dict[str, Any]:
    """Katmanli yapi elemani K/U hesabi (256 KB siniriyla)."""
    return get_bridge().u_value(payload)


def reference() -> dict[str, Any]:
    return get_bridge().reference()
