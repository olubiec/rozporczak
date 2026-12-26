#!/usr/bin/env python3
"""Montaz trailera z ujec tools/dev/trailer.gd (docs/marketing/TRAILER.md).

  python3 tools/dev/edit_trailer.py <katalog z ujeciami> <katalog wyjsciowy> [sound|wide|tall]

Ujecia to katalogi <nazwa>/f*.png + f.wav z --write-movie i logi <nazwa>.log (CLIP, POS, NOTE).
Tylko twarde ciecia, muzyka i dzwieki z gry. wide = 2560x1440 (x8), tall = 1080x1920 (x11, kadr idzie za zwierzakiem).
"""
import re
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FPS, SR = 60, 48000
BAR_F, BAR_S = 200, 160000  # takt 72 BPM = 3,3333 s
TAKES, OUT = Path(sys.argv[1]), Path(sys.argv[2])
KREM, CIEN = (0xF5, 0xE6, 0xB8), (0x0B, 0x07, 0x09)


class Take:
    def __init__(self, name):
        self.dir = TAKES / name
        log = (TAKES / f"{name}.log").read_text()
        self.start, self.n = map(int, re.search(r"CLIP (\d+) (\d+)", log).groups())
        self.pos = [int(v) for v in re.search(r"POS (.+)", log).group(1).split()]
        self.notes = re.findall(r"NOTE (\w+).*? f(\d+)$", log, re.M)

    def at(self, note):
        return next(int(f) for n, f in self.notes if n == note and int(f) > 0)


def load_audio(path, ch=2):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", str(ch), "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, ch).copy()


# ---- napisy fontem gry
class Font:
    def __init__(self):
        d = ROOT / "assets/fonts"
        self.img = np.asarray(Image.open(d / "pixel_8px.png").convert("RGBA"))[..., 3] > 127
        self.c = {}
        for m in re.finditer(r"char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+) xoffset=(-?\d+) yoffset=(-?\d+) xadvance=(\d+)",
                             (d / "pixel_8px.fnt").read_text()):
            v = list(map(int, m.groups()))
            self.c[v[0]] = v[1:]

    def width(self, s):
        return sum(self.c[ord(ch)][6] for ch in s) - 1

    def render(self, lines, k):
        """RGBA, k = piksele na piksel fontu, cien 1 px w dol i w prawo."""
        w = max(self.width(s) for s in lines) + 1
        m = np.zeros((len(lines) * 11 + 1, w + 1), bool)
        for i, s in enumerate(lines):
            x = (w - self.width(s)) // 2
            for ch in s:
                gx, gy, gw, gh, ox, oy, adv = self.c[ord(ch)]
                m[i * 11 + oy:i * 11 + oy + gh, x + ox:x + ox + gw] |= self.img[gy:gy + gh, gx:gx + gw]
                x += adv
        out = np.zeros(m.shape + (4,), np.uint8)
        sh = np.zeros_like(m)
        for dx, dy in [(1, 0), (0, 1), (1, 1)]:
            sh[dy:, dx:] |= m[:m.shape[0] - dy, :m.shape[1] - dx]
        out[sh] = CIEN + (255,)
        out[m] = KREM + (255,)
        return out.repeat(k, 0).repeat(k, 1)


def paste(dst, src, x, y):
    h, w = src.shape[:2]
    y0, x0 = max(0, -y), max(0, -x)
    y1, x1 = min(h, dst.shape[0] - y), min(w, dst.shape[1] - x)
    if y1 <= y0 or x1 <= x0:
        return
    s = src[y0:y1, x0:x1]
    a = s[..., 3:4].astype(np.uint16)
    d = dst[y + y0:y + y1, x + x0:x + x1]
    d[:] = (s[..., :3] * a + d * (255 - a)) // 255


T = {p.stem: Take(p.stem) for p in TAKES.glob("*.log")}

# ---- lista montazowa: (ujecie, pierwsza klatka, ile klatek, przesuniecie kadru pionowego)
BREAK_F = 96  # tama peka w 1,6 s
EDL = [
    ("dam", T["dam"].at("breach") - BREAK_F, 400, -14),
    ("nibble", 8, 200, 8),
    ("home", 10, 200, 0),
    ("dig", 6, 200, 12),
    ("pile", 0, 200, -16),
    ("plant", 0, 205, 4),
    ("plant", 300, 195, -6),
    ("climb", 0, 64, 0),
    ("ceiling", 60, 72, 0),
    ("swim", 24, 64, -6),
    ("tun", T["tun"].at("awake") - 165, 200, 0),
    ("young", 10, 200, -14),
    ("dry", 6, 200, 0),
    ("wither", 6, 200, 18),
    ("curl", 44, 200, 0),
    ("source", T["source"].at("source") - 50, 400, 6),
    ("end", 20, 400, -26),
]
FIXED = {"tun": 160, "end": 162}  # kadr pionowy stoi (srodek w px gry)
CAPS = [  # takt, od s, do s, tekst, wiersze w pionie
    (3, 0.35, 3.0, "You are 0.4 mm long.", ["You are", "0.4 mm long."]),
    (4, 0.35, 3.0, "This moss is your whole world.", ["This moss is", "your whole world."]),
    (6, 0.35, 3.0, "Dig. Dam. Let it flow.", ["Dig. Dam.", "Let it flow."]),
    (8, 0.35, 3.0, "Algae grow only where it's wet.", ["Algae grow only", "where it's wet."]),
    (12, 0.35, 3.0, "Then the rain stops.", ["Then the rain", "stops."]),
]
LOGO_F = 16 * BAR_F + 60  # logo wjezdza z gory


def timeline():
    f = 0
    for name, a, n, off in EDL:
        assert a >= 0 and a + n <= T[name].n, (name, a, n, T[name].n)
        yield f, name, a, n, off
        f += n
    assert f == 18 * BAR_F, f


def crop_track(name, a, n, off):
    if name in FIXED:
        return [FIXED[name] - 49] * n
    x = np.array(T[name].pos, float)
    k = 45
    pad = np.pad(x, k, mode="edge")
    sm = np.convolve(np.convolve(pad, np.ones(k) / k, "same"), np.ones(k) / k, "same")[k:-k]
    return [int(np.clip(round(v + off) - 49, 0, 320 - 99)) for v in sm[a:a + n]]


def frames():
    for f, name, a, n, off in timeline():
        tk = T[name]
        cx = crop_track(name, a, n, off)
        for i in range(n):
            im = np.asarray(Image.open(tk.dir / f"f{tk.start + a + i:08d}.png").convert("RGB"))
            yield f + i, name, im, cx[i]


def video(kind, audio, dst):
    font = Font()
    logo = np.asarray(Image.open(ROOT / "assets/sprites/ui/kit/logo.png").convert("RGBA"))
    caps = []
    for bar, t0, t1, wide, tall in CAPS:
        a = (bar - 1) * BAR_F
        img = font.render([wide], 2) if kind != "tall" else font.render(tall, 10)
        caps.append((a + int(t0 * FPS), a + int(t1 * FPS), img))
    if kind == "tall":
        logo = logo.repeat(4, 0).repeat(4, 1)
        size, vf = "1080x1920", "null"
    else:
        size, vf = "320x180", "scale=2560:1440:flags=neighbor"
    enc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", size, "-r", str(FPS), "-i", "-",
                            "-i", str(audio), "-vf", vf + ",scale=out_color_matrix=bt709:out_range=tv:flags=neighbor,format=yuv420p",
                            "-c:v", "libx264", "-preset", "veryfast", "-crf", "15", "-colorspace", "bt709", "-color_primaries", "bt709",
                            "-color_trc", "bt709", "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart", "-shortest", str(dst)],
                           stdin=subprocess.PIPE)
    for f, name, im, cx in frames():
        if kind == "tall":
            c = im[4:179, cx:cx + 99].repeat(11, 0).repeat(11, 1)[:1920, 4:1084].copy()
        else:
            c = im.copy()
        W = c.shape[1]
        for a, b, img in caps:
            if a <= f < b:
                paste(c, img, (W - img.shape[1]) // 2, 300 if kind == "tall" else 22)
        if f >= LOGO_F:
            t = min(1.0, (f - LOGO_F) / 40.0)
            e = 1.0 - (1.0 - t) ** 3
            k = 4 if kind == "tall" else 1
            top = 330 if kind == "tall" else 24
            y = int(round((-logo.shape[0] + (top + logo.shape[0]) * e) / k)) * k
            paste(c, logo, (W - logo.shape[1]) // 2, y)
        enc.stdin.write(c.tobytes())
    enc.stdin.close()
    assert enc.wait() == 0


def db(v):
    return 10 ** (v / 20)


def sound(dst):
    n = 18 * BAR_S
    sfx, mus = np.zeros((n, 2), np.float32), np.zeros((n, 2), np.float32)
    ed = int(0.006 * SR)
    for f, name, a, cnt, _ in timeline():
        tk = T[name]
        src = load_audio(tk.dir / "f.wav")
        s0 = (tk.start + a) * SR // FPS
        seg = src[s0:s0 + cnt * SR // FPS].copy()
        seg[:ed] *= np.linspace(0, 1, ed)[:, None]
        seg[-ed:] *= np.linspace(1, 0, ed)[:, None]
        p = f * SR // FPS
        sfx[p:p + len(seg)] += seg
        print(f"{name:8s} f{f:4d} sfx peak {20 * np.log10(np.abs(seg).max() + 1e-6):6.1f} rms {20 * np.log10(np.sqrt((seg ** 2).mean()) + 1e-6):6.1f}")

    M = ROOT / "assets/audio/music"

    def layer(name, bar, file_bar, bars, gain, fade_in=0.02, fade_out=0.02):
        src = load_audio(M / f"{name}.ogg")
        L = len(src)
        s0, cnt = int((file_bar - 1) * BAR_S), int(bars * BAR_S)
        seg = src[np.arange(s0, s0 + cnt) % L] if name.startswith("mus_") else src[s0:s0 + cnt]
        seg = seg * db(gain)
        i, o = int(fade_in * SR), int(fade_out * SR)
        seg[:i] *= np.linspace(0, 1, i)[:, None]
        seg[-o:] *= np.linspace(1, 0, o)[:, None]
        p = int((bar - 1) * BAR_S)
        seg = seg[:n - p]
        mus[p:p + len(seg)] += seg

    layer("mus_base", 2, 32, 1, 0.0, 0.8)      # ostatni takt petli prowadzi do taktu 1 pliku
    layer("mus_base", 3, 1, 10, 0.0, 0.004, 3.0)
    layer("mus_explore_a", 5, 3, 8, -2.0, 0.4, 3.0)
    layer("sting_morning", 8, 1, 2, -9.0)
    layer("mus_drought", 13, 9, 1.64, -2.0, 0.05, 0.7)  # koniec taktu 14 bez muzyki
    stab = (14 * BAR_F + 50) / BAR_F
    layer("sting_source", 1 + stab, 1, 2.4, 0.0)
    layer("mus_title", 17, 1, 2, -3.0, 0.004, 0.6)
    b = int(BREAK_F / FPS * SR)
    sfx[b - SR // 10:b] *= 0.05  # 0,1 s ciszy przed peknieciem tamy
    mix = sfx * db(SFX_DB) + mus
    mix[-int(0.5 * SR):] *= np.linspace(1, 0, int(0.5 * SR))[:, None]
    raw = OUT / "mix_raw.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-c:a", "pcm_f32le", str(raw)],
                   input=mix.astype(np.float32).tobytes(), check=True)
    lufs = loud(raw)
    gain = -14.0 - lufs
    for _ in range(3):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-af",
                        f"volume={gain}dB,aresample=192000,alimiter=limit={db(-1.3)}:attack=5:release=80:level=false,aresample={SR}",
                        "-c:a", "pcm_s24le", str(dst)], check=True)
        got = loud(dst)
        gain += -14.0 - got
    print("LUFS", lufs, "->", loud(dst))


def loud(p):
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(p), "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    print("  peak", re.findall(r"Peak:\s+(-?[\d.]+)", e)[-1])
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", e)[-1])


SFX_DB = 6.0  # dzwieki z gry wzgledem muzyki
if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    what = sys.argv[3] if len(sys.argv) > 3 else "sound"
    if what == "sound":
        sound(OUT / "mix.wav")
    else:
        video(what, OUT / "mix.wav", OUT / f"mossbear_trailer_{'9x16' if what == 'tall' else '16x9'}.mp4")
