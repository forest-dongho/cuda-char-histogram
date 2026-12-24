#!/usr/bin/env python3
import os

SIZES = {
    "4KB": 4 * 1024,
    "16KB": 16 * 1024,
    "64KB": 64 * 1024,
    "256KB": 256 * 1024,
    "1MB": 1024**2,
    "4MB": 4 * 1024**2,
    "16MB": 16 * 1024**2,
    "64MB": 64 * 1024**2,
    "256MB": 256 * 1024**2,
    "1GB": 1024**3,
    "1.5GB": int(1.5 * 1024**3),
    "1.6GB": int(1.6 * 1024**3),
}

OUT_DIR = "data_uniform"
os.makedirs(OUT_DIR, exist_ok=True)

for label, size in SIZES.items():
    path = os.path.join(OUT_DIR, f"uniform_{label}.txt")
    if os.path.exists(path) and os.path.getsize(path) == size:
        print(f"{path} già esiste, salto.")
        continue
    with open(path, "wb") as f:
        remaining = size
        chunk = 64 * 1024 * 1024  # scrive a blocchi di 64MB per non saturare la RAM sui file grandi
        while remaining > 0:
            n = min(chunk, remaining)
            f.write(os.urandom(n))
            remaining -= n
    print(f"Creato {path}: {size:,} byte")
