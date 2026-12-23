#!/usr/bin/env python3
"""Generate the Panacea splash art (navy base, teal accent).

One-shot asset generator — run locally, outputs committed to the repo:
  * config/theme/background.png   1920x1080 PNG — the Ventoy/GRUB boot-menu splash
  * config/winpe.jpg              1920x1080 JPG — the WinPE background, copied into
                                  boot.wim at \\Windows\\System32\\winpe.jpg by
                                  03-build-winpe.ps1

Both share one design so GRUB -> WinPE read as the same product. Navy base keeps
the teal PANACEA accent for brand continuity; the WinPE console (DarkBlue) sits on
top of winpe.jpg once the menu loads, so the splash is mainly seen during boot.
"""
import cairocffi as cairo
from PIL import Image

W, H = 1920, 1080

# --- Palette (navy base, teal accent) --------------------------------------
NAVY_TOP    = (0.027, 0.055, 0.110)   # #070e1c  near-black navy
NAVY_BOTTOM = (0.086, 0.149, 0.278)   # #162647  deep navy
TEAL        = (0.31, 0.82, 0.77)      # #4fd1c5  brand accent (matches ventoy_color)
INK         = (0.90, 0.93, 0.96)      # #e6edf5  wordmark
SUB         = (0.63, 0.69, 0.76)      # #a0afc2  subtitle

surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
ctx = cairo.Context(surface)

# --- Base vertical gradient: near-black navy -> deep navy ---
grad = cairo.LinearGradient(0, 0, 0, H)
grad.add_color_stop_rgb(0.0, *NAVY_TOP)
grad.add_color_stop_rgb(1.0, *NAVY_BOTTOM)
ctx.set_source(grad)
ctx.rectangle(0, 0, W, H)
ctx.fill()

# --- Faint diagonal "circuit" lines for subtle texture ---
ctx.set_line_width(1.0)
ctx.set_source_rgba(TEAL[0], TEAL[1], TEAL[2], 0.045)
for i in range(-H, W, 90):
    ctx.move_to(i, 0)
    ctx.line_to(i + H, H)
ctx.stroke()

# --- Soft teal radial glow behind the menu area (left-center) ---
glow = cairo.RadialGradient(W * 0.30, H * 0.45, 0, W * 0.30, H * 0.45, W * 0.45)
glow.add_color_stop_rgba(0.0, TEAL[0], TEAL[1], TEAL[2], 0.12)
glow.add_color_stop_rgba(1.0, TEAL[0], TEAL[1], TEAL[2], 0.0)
ctx.set_source(glow)
ctx.rectangle(0, 0, W, H)
ctx.fill()

# --- Medical cross + pulse motif (top-right), understated ---
cx, cy, s = W * 0.86, H * 0.16, 54
ctx.set_source_rgba(TEAL[0], TEAL[1], TEAL[2], 0.85)
ctx.rectangle(cx - s * 0.22, cy - s * 0.6, s * 0.44, s * 1.2)   # vertical bar
ctx.rectangle(cx - s * 0.6, cy - s * 0.22, s * 1.2, s * 0.44)   # horizontal bar
ctx.fill()
# pulse line trailing left from the cross
ctx.set_line_width(3.0)
ctx.set_source_rgba(TEAL[0], TEAL[1], TEAL[2], 0.55)
pts = [(cx - 90, cy), (cx - 150, cy), (cx - 180, cy - 34),
       (cx - 210, cy + 40), (cx - 240, cy), (cx - 340, cy)]
ctx.move_to(*pts[0])
for p in pts[1:]:
    ctx.line_to(*p)
ctx.stroke()

# --- Wordmark ---
ctx.select_font_face("sans-serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
ctx.set_font_size(58)
ctx.set_source_rgb(*INK)
ctx.move_to(120, H * 0.90)
ctx.show_text("PANACEA")
ctx.set_font_size(22)
ctx.set_source_rgba(SUB[0], SUB[1], SUB[2], 0.9)
ctx.move_to(124, H * 0.90 + 34)
ctx.show_text("Bootable Technician Toolkit")

# --- Write GRUB splash (PNG) ---
surface.write_to_png("config/theme/background.png")
print("wrote config/theme/background.png")

# --- Write WinPE splash (JPG) from the same surface ---
# ARGB32 is pre-multiplied BGRA in memory; convert via Pillow to a clean RGB JPG.
buf = surface.get_data()
img = Image.frombuffer("RGBA", (W, H), bytes(buf), "raw", "BGRA", 0, 1).convert("RGB")
img.save("config/winpe.jpg", "JPEG", quality=90)
print("wrote config/winpe.jpg")
