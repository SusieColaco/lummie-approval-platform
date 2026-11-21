"""Verificação da instalação: mostra, em linguagem simples, o que está faltando."""

from __future__ import annotations

import importlib.metadata
import importlib.util
import platform
import shutil
import ssl
import subprocess
import sys
import urllib.request
from dataclasses import dataclass
from pathlib import Path

from .core import COOKIES_DEFAULT, DEFAULT_OUTPUT_DIR, find_js_runtimes


@dataclass
class Check:
    name: str
    ok: bool
    detail: str
    hint: str = ""
    severity: str = "error"  # "error" quebra a ferramenta; "warn" só limita algum recurso

    def to_dict(self) -> dict:
        return {"name": self.name, "ok": self.ok, "detail": self.detail, "hint": self.hint, "severity": self.severity}


def _version_of(dist: str) -> str | None:
    try:
        return importlib.metadata.version(dist)
    except importlib.metadata.PackageNotFoundError:
        return None


def _tool_version(path: str) -> str:
    try:
        out = subprocess.run([path, "-version"], capture_output=True, text=True, timeout=10).stdout
        return out.splitlines()[0] if out else path
    except Exception:  # noqa: BLE001
        return path


def _ssl_context() -> ssl.SSLContext:
    try:
        import certifi
        return ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        return ssl.create_default_context()


def _reach(name: str, url: str) -> Check:
    try:
        req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=8, context=_ssl_context()) as resp:
            return Check(f"Acesso ao {name}", True, f"respondeu {resp.status}", severity="warn")
    except urllib.error.HTTPError as exc:  # respondeu, então a rede chega lá
        return Check(f"Acesso ao {name}", True, f"respondeu {exc.code}", severity="warn")
    except Exception as exc:  # noqa: BLE001
        reason = str(getattr(exc, "reason", exc))[:140]
        hint = "Confira a internet, VPN ou firewall."
        if "CERTIFICATE" in reason.upper():
            hint = "Falha de certificado. No Mac, rode Install Certificates.command da pasta do Python ou use brew install python."
        return Check(f"Acesso ao {name}", False, reason, hint, severity="warn")


def run_checks(network: bool = True) -> list[Check]:
    checks: list[Check] = []

    v = sys.version_info
    checks.append(Check("Python", v >= (3, 10), f"{v.major}.{v.minor}.{v.micro} ({platform.system()})",
                        "Precisa do Python 3.10 ou mais novo. Mac: brew install python. Windows: winget install Python.Python.3.12."))

    for tool in ("ffmpeg", "ffprobe"):
        path = shutil.which(tool)
        checks.append(Check(tool, bool(path), _tool_version(path) if path else "não encontrado",
                            "Mac: brew install ffmpeg. Windows: winget install Gyan.FFmpeg e reinicie o computador."))

    ytdlp = _version_of("yt-dlp")
    checks.append(Check("yt-dlp", bool(ytdlp), ytdlp or "não instalado",
                        "Rode o start de novo, ou: pip install -U \"yt-dlp[default,deno]\"."))

    ejs = _version_of("yt-dlp-ejs")
    checks.append(Check("Scripts do YouTube (yt-dlp-ejs)", bool(ejs), ejs or "não instalado",
                        "Sem isso o YouTube falha. Rode o start de novo, ou: pip install -U \"yt-dlp[default,deno]\".",
                        severity="warn"))

    runtimes = find_js_runtimes()
    checks.append(Check("Executor de JavaScript (Deno ou Node)", bool(runtimes),
                        ", ".join(f"{k}: {v['path']}" for k, v in runtimes.items()) or "não encontrado",
                        "Sem isso o YouTube falha. Rode o start de novo para instalar o Deno, ou instale o Node.js.",
                        severity="warn"))

    has_whisper = importlib.util.find_spec("faster_whisper") is not None
    checks.append(Check("Transcrição (faster-whisper)", has_whisper, _version_of("faster-whisper") or "não instalado",
                        "Sem isso não dá para transcrever. Rode o start de novo, ou: pip install faster-whisper.",
                        severity="warn"))

    try:
        out = Path(DEFAULT_OUTPUT_DIR)
        out.mkdir(parents=True, exist_ok=True)
        probe = out / ".lummie_write_test"
        probe.write_text("ok")
        probe.unlink()
        checks.append(Check("Pasta de downloads", True, str(out)))
    except OSError as exc:
        checks.append(Check("Pasta de downloads", False, f"{DEFAULT_OUTPUT_DIR}: {exc}",
                            "Escolha outra pasta com a variável LUMMIE_DL_OUT."))

    if COOKIES_DEFAULT.exists():
        checks.append(Check("cookies.txt", True, str(COOKIES_DEFAULT), severity="warn"))

    if network:
        for name, url in (("YouTube", "https://www.youtube.com/"),
                          ("Instagram", "https://www.instagram.com/"),
                          ("TikTok", "https://www.tiktok.com/")):
            checks.append(_reach(name, url))
    return checks


def print_report(checks: list[Check], brief: bool = False) -> int:
    """Imprime o relatório. Retorna 1 se algo que quebra a ferramenta falhou."""
    bad = [c for c in checks if not c.ok]
    shown = bad if brief else checks
    if brief and not bad:
        return 0
    if brief:
        print("\nAtenção: a verificação encontrou problemas.")
    for c in shown:
        mark = "ok " if c.ok else ("ERRO" if c.severity == "error" else "AVISO")
        print(f"  [{mark:5}] {c.name}: {c.detail}")
        if not c.ok and c.hint:
            print(f"          -> {c.hint}")
    print()
    return 1 if any(c.severity == "error" for c in bad) else 0
