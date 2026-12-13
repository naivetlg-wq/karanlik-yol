import numpy as np, wave
from scipy.signal import butter, sosfilt
SR = 44100
rng = np.random.default_rng(3)
def bp(x, lo, hi, o=4): return sosfilt(butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def lp(x, f, o=4): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def env(n, a, d):  # attack sn, decay sabiti sn
    t = np.arange(n) / SR
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / d)
def save(name, x, peak=0.9):
    x = x / (np.abs(x).max() + 1e-9) * peak
    f = np.zeros(int(0.01*SR)); x = np.concatenate([x, f])
    w = wave.open(name, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()

def crash(dur, heavy, seed):
    r = np.random.default_rng(seed); n = int(dur * SR); t = np.arange(n) / SR
    out = np.zeros(n)
    # 1) gövde darbesi: alçak, kısa
    f = 95 * np.exp(-t * 6) + 38
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.002, 0.16 if heavy else 0.09)
    out += thump * 1.0
    # 2) sac ezilmesi: ardışık, düzensiz çıtırtı patlamaları
    crunch = np.zeros(n)
    k = 0.0
    while k < (0.45 if heavy else 0.18):
        i = int(k * SR); L = int(r.uniform(0.01, 0.05) * SR)
        if i + L < n:
            crunch[i:i+L] += r.standard_normal(L) * np.exp(-np.arange(L) / (L * 0.3)) * r.uniform(0.3, 1.0) * np.exp(-k * 5)
        k += r.uniform(0.008, 0.035)
    out += lp(hp(crunch, 250), 3800) * (0.9 if heavy else 0.6)
    # 3) metal rezonans (inharmonik, sönümlü)
    for fr in r.uniform(180, 1400, 7 if heavy else 4):
        out += np.sin(2 * np.pi * fr * t + r.uniform(0, 6)) * env(n, 0.001, r.uniform(0.08, 0.35 if heavy else 0.15)) * r.uniform(0.05, 0.16)
    # 4) plastik/cam kırıntıları (sadece sert çarpmada)
    if heavy:
        sh = np.zeros(n)
        for _ in range(45):
            i = int(r.uniform(0.03, dur * 0.85) * SR); L = int(r.uniform(0.002, 0.012) * SR)
            if i + L < n:
                sh[i:i+L] += r.standard_normal(L) * np.exp(-np.arange(L) / (L * 0.25)) * r.uniform(0.1, 0.5) * np.exp(-(i / SR) * 3)
        out += hp(sh, 3500) * 0.5
    # 5) ilk temas "çat"
    L = int(0.012 * SR); out[:L] += hp(r.standard_normal(L), 1500) * np.exp(-np.arange(L) / (L * 0.2)) * 0.8
    # araç içinden duyulur: hafif boğuk
    out = lp(out, 7000, 2)
    fade = np.ones(n); m = int(0.15 * SR); fade[-m:] = np.linspace(1, 0, m)
    return out * fade

save("crash.wav", crash(1.3, True, 5))
save("crash_light.wav", crash(0.5, False, 9), 0.75)

# Silecek: ıslak camda lastiğin tek süpürmesi + motor uğultusu + dönüşte hafif "tık"
def wiper(dur=0.62, seed=4):
    r = np.random.default_rng(seed); n = int(dur * SR); t = np.arange(n) / SR
    pos = 0.5 - 0.5 * np.cos(np.pi * t / dur)            # süpürme hızı ortada en yüksek
    speed = np.gradient(pos) * SR
    speed /= speed.max()
    noise = r.standard_normal(n)
    swish = bp(noise, 700, 3200, 2) * (0.25 + speed) * 0.5
    # lastiğin cama sürtünmesinden gelen hafif titreşim (squeak değil, yumuşak)
    chatter = np.sin(2 * np.pi * (520 + 60 * speed) * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 37 * t)) * speed * 0.04
    motor = (np.sin(2 * np.pi * 95 * t) + 0.5 * np.sin(2 * np.pi * 190 * t) + 0.25 * np.sin(2 * np.pi * 285 * t)) * 0.06
    motor = lp(motor + bp(noise, 60, 400, 2) * 0.05, 600)
    x = swish + chatter + motor
    # sonda bıçağın dönüşü: yumuşak tık
    L = int(0.03 * SR); i = n - L - int(0.01 * SR)
    x[i:i+L] += lp(r.standard_normal(L), 1800) * np.exp(-np.arange(L) / (L * 0.15)) * 0.35
    a = int(0.03 * SR); x[:a] *= np.linspace(0, 1, a)
    return lp(x, 6000, 2)
save("wiper.wav", wiper(), 0.7)
