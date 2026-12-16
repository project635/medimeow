#!/usr/bin/env python3
"""Generate the Panacea Ventoy theme background (1920x1080 dark, teal accent).
One-shot asset generator — run locally, output committed to config/theme/."""
import cairocffi as cairo
import math

W, H = 1920, 1080
surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
ctx = cairo.Context(surface)

# --- Base vertical gradient: near-black -> deep slate ---
grad = cairo.LinearGradient(0, 0, 0, H)
grad.add_color_stop_rgb(0.0, 0.043, 0.055, 0.082)   # #0b0e15
grad.add_color_stop_rgb(1.0, 0.075, 0.094, 0.133)   # #131822
ctx.set_source(grad)
ctx.rectangle(0, 0, W, H)
ctx.fill()

# --- Faint diagonal "circuit" lines for subtle texture ---
ctx.set_line_width(1.0)
ctx.set_source_rgba(0.31, 0.82, 0.77, 0.04)          # teal, very low alpha
for i in range(-H, W, 90):
    ctx.move_to(i, 0)
    ctx.line_to(i + H, H)
ctx.stroke()

# --- Soft teal radial glow behind the menu area (left-center) ---
glow = cairo.RadialGradient(W * 0.30, H * 0.45, 0, W * 0.30, H * 0.45, W * 0.45)
glow.add_color_stop_rgba(0.0, 0.31, 0.82, 0.77, 0.10)
glow.add_color_stop_rgba(1.0, 0.31, 0.82, 0.77, 0.0)
ctx.set_source(glow)
ctx.rectangle(0, 0, W, H)
ctx.fill()

# --- Medical cross + pulse motif (top-right), understated ---
cx, cy, s = W * 0.86, H * 0.16, 54
ctx.set_source_rgba(0.31, 0.82, 0.77, 0.85)
# vertical bar
ctx.rectangle(cx - s * 0.22, cy - s * 0.6, s * 0.44, s * 1.2)
# horizontal bar
ctx.rectangle(cx - s * 0.6, cy - s * 0.22, s * 1.2, s * 0.44)
ctx.fill()
# pulse line trailing left from the cross
ctx.set_line_width(3.0)
ctx.set_source_rgba(0.31, 0.82, 0.77, 0.55)
pts = [(cx - 90, cy), (cx - 150, cy), (cx - 180, cy - 34),
       (cx - 210, cy + 40), (cx - 240, cy), (cx - 340, cy)]
ctx.move_to(*pts[0])
for p in pts[1:]:
    ctx.line_to(*p)
ctx.stroke()

# --- Wordmark ---
ctx.select_font_face("sans-serif", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
ctx.set_font_size(58)
ctx.set_source_rgb(0.90, 0.93, 0.96)
ctx.move_to(W * 0.20 * 0.0 + 120, H * 0.90)
ctx.show_text("PANACEA")
ctx.set_font_size(22)
ctx.set_source_rgba(0.63, 0.69, 0.76, 0.9)
ctx.move_to(124, H * 0.90 + 34)
ctx.show_text("Bootable Technician Toolkit")

surface.write_to_png("config/theme/background.png")
print("wrote config/theme/background.png")
