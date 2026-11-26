#!/usr/bin/env python3
"""Cópia de segurança diária das reservas (corre no GitLab, agendado).

- Descarrega todas as reservas para copias/reservas-AAAA-MM-DD.csv (fica guardado no GitLab).
- Como faz um pedido por dia, também evita que o Supabase gratuito pause o projeto por inatividade.

Só usa a biblioteca padrão do Python.
"""
import csv
import datetime as dt
import json
import pathlib
import re
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent


def config():
    text = (ROOT / "public" / "config.js").read_text(encoding="utf-8")
    get = lambda k: (re.search(rf'{k}\s*:\s*"([^"]*)"', text) or [None, ""])[1]
    url, key = get("supabaseUrl"), get("supabaseKey")
    if not url.startswith("https://") or not key or "COLAR-AQUI" in key:
        sys.exit("public/config.js ainda não está preenchido.")
    return url.rstrip("/"), key


def call(method, url, key):
    headers = {"apikey": key, "Accept": "application/json"}
    if not key.startswith("sb_"):  # chaves antigas (anon JWT) também vão no Authorization
        headers["Authorization"] = f"Bearer {key}"
    req = urllib.request.Request(url, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {url.split('?')[0]} falhou: {e.code} {e.read().decode('utf-8', 'replace')[:300]}")


def main():
    url, key = config()
    rows, page = [], 1000
    while True:
        chunk = call("GET", f"{url}/rest/v1/reservas?select=*&order=data,inicio,id&limit={page}&offset={len(rows)}",
                     key)
        rows += chunk
        if len(chunk) < page:
            break
    out = ROOT / "copias"
    out.mkdir(exist_ok=True)
    path = out / f"reservas-{dt.date.today().isoformat()}.csv"
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["id", "data", "equipamento", "inicio", "fim", "utilizador", "nota", "criado"])
        for r in rows:
            w.writerow([r["id"], r["data"], r["equipamento"], r["inicio"], r["fim"], r["utilizador"], r["nota"], r["criado"]])
    print(f"OK: {len(rows)} reservas guardadas em {path.relative_to(ROOT)}")
    if not rows:
        print("Aviso: 0 reservas (normal se ainda ninguém reservou).")


if __name__ == "__main__":
    main()
