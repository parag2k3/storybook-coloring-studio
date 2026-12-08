#!/usr/bin/env python3
"""
Generate 19 toddler-friendly (ages 2-4) storybook coloring pages as crisp
transparent-background PNGs (1280x800) with thick, closed black outlines,
plus assets/pages/manifest.json.

Technique:
- Draw at 2x supersampled resolution (2560x1600) on a pure white background.
- Every shape is filled with white and stroked with thick black (#000000),
  so foreground elements cleanly occlude background lines (just like a real
  printed coloring book).
- Downsample with LANCZOS to 1280x800, then convert luminance to alpha:
  pure white becomes transparent (alpha=0) and black lines become rich
  storybook ink (#231F20) with smooth anti-aliased edges.
"""

import json
import math
import os
from collections import deque
from PIL import Image, ImageDraw

OUT_W, OUT_H = 1280, 800
SS = 2
W, H = OUT_W * SS, OUT_H * SS
SW = 18  # Stroke width at 2x -> 9px crisp line at 1280x800
SW_THIN = 12  # Detail stroke width at 2x -> 6px at 1280x800
INK = (0, 0, 0)
WHITE = (255, 255, 255)
INK_RGB = (35, 31, 32)  # Warm storybook charcoal-black #231F20


def new_canvas():
    img = Image.new("RGB", (W, H), WHITE)
    draw = ImageDraw.Draw(img)
    return img, draw


def ellipse(draw, cx, cy, rx, ry, fill=WHITE, width=SW):
    draw.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill, outline=INK, width=width)


def circle(draw, cx, cy, r, fill=WHITE, width=SW):
    ellipse(draw, cx, cy, r, r, fill=fill, width=width)


def rrect(draw, x1, y1, x2, y2, radius=40, fill=WHITE, width=SW):
    draw.rounded_rectangle([x1, y1, x2, y2], radius=radius, fill=fill, outline=INK, width=width)


def poly(draw, pts, fill=WHITE, width=SW):
    draw.polygon(pts, fill=fill, outline=INK)
    # PIL polygon outline is 1px; draw thick closed polyline + round joins
    n = len(pts)
    for i in range(n):
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        draw.line([p1, p2], fill=INK, width=width)
        r = width // 2
        draw.ellipse([p1[0] - r, p1[1] - r, p1[0] + r, p1[1] + r], fill=INK)


def thick_line(draw, p1, p2, width=SW):
    draw.line([p1, p2], fill=INK, width=width)
    r = width // 2
    for p in (p1, p2):
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=INK)


def smile(draw, cx, cy, rx, ry, start=15, end=165, width=SW_THIN):
    draw.arc([cx - rx, cy - ry, cx + rx, cy + ry], start=start, end=end, fill=INK, width=width)


def eye(draw, cx, cy, r=24):
    circle(draw, cx, cy, r, fill=INK, width=4)
    circle(draw, cx - r * 0.3, cy - r * 0.3, max(6, int(r * 0.32)), fill=WHITE, width=2)


def cloud(draw, cx, cy, scale=1.0):
    s = scale
    # Fill white interior first without outlines so puffs merge into one fillable cloud
    puffs = [
        (cx - 110 * s, cy + 20 * s, 72 * s),
        (cx - 40 * s, cy - 28 * s, 88 * s),
        (cx + 55 * s, cy - 18 * s, 82 * s),
        (cx + 125 * s, cy + 24 * s, 68 * s),
    ]
    # Outer black silhouettes
    for px, py, pr in puffs:
        r = pr + SW
        draw.ellipse([px - r, py - r, px + r, py + r], fill=INK)
    draw.rounded_rectangle(
        [cx - 165 * s - SW, cy + 10 * s - SW, cx + 175 * s + SW, cy + 88 * s + SW],
        radius=int(45 * s),
        fill=INK,
    )
    # Inner white fills
    for px, py, pr in puffs:
        draw.ellipse([px - pr, py - pr, px + pr, py + pr], fill=WHITE)
    draw.rounded_rectangle(
        [cx - 165 * s, cy + 10 * s, cx + 175 * s, cy + 88 * s],
        radius=int(42 * s),
        fill=WHITE,
    )


def star_poly(cx, cy, r_outer, r_inner, points=5, rot=-math.pi / 2):
    pts = []
    for i in range(points * 2):
        ang = rot + i * math.pi / points
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    return pts


def sun_with_rays(draw, cx, cy, r=115, ray_len=55, num_rays=10):
    for i in range(num_rays):
        ang = i * 2 * math.pi / num_rays
        p1 = (cx + math.cos(ang) * (r + 18), cy + math.sin(ang) * (r + 18))
        p2 = (cx + math.cos(ang) * (r + 18 + ray_len), cy + math.sin(ang) * (r + 18 + ray_len))
        thick_line(draw, p1, p2, width=SW)
    circle(draw, cx, cy, r)


def flower(draw, cx, cy, petal_r=42, center_r=36, petals=6):
    for i in range(petals):
        ang = i * 2 * math.pi / petals
        px = cx + math.cos(ang) * (center_r + petal_r * 0.65)
        py = cy + math.sin(ang) * (center_r + petal_r * 0.65)
        circle(draw, px, py, petal_r)
    circle(draw, cx, cy, center_r)


def ground_hill(draw, y_base=1260, hill_h=120):
    # Gentle rolling horizon across the bottom
    pts = [(-40, H + 40), (-40, y_base)]
    steps = 40
    for i in range(steps + 1):
        x = -40 + (W + 80) * i / steps
        y = y_base - math.sin(i / steps * math.pi) * hill_h
        pts.append((x, y))
    pts.append((W + 40, H + 40))
    poly(draw, pts)


# ---------------------------------------------------------------------------
# ANIMALS (4)
# ---------------------------------------------------------------------------

def draw_cat():
    img, d = new_canvas()
    ground_hill(d, 1340, 40)
    # Tail curling on right
    rrect(d, 1520, 860, 1860, 960, radius=48)
    circle(d, 1840, 860, 56)
    # Body
    ellipse(d, 1280, 1080, 330, 300)
    # Belly patch
    ellipse(d, 1280, 1130, 170, 175)
    # Paws
    ellipse(d, 1080, 1340, 105, 72)
    ellipse(d, 1480, 1340, 105, 72)
    # Ears (behind head)
    poly(d, [(950, 540), (1010, 230), (1200, 410)])
    poly(d, [(1610, 540), (1550, 230), (1360, 410)])
    poly(d, [(995, 500), (1032, 315), (1150, 425)], width=SW_THIN)
    poly(d, [(1565, 500), (1528, 315), (1410, 425)], width=SW_THIN)
    # Head
    ellipse(d, 1280, 590, 330, 275)
    # Collar + bell
    rrect(d, 1080, 825, 1480, 895, radius=32)
    circle(d, 1280, 910, 48)
    # Face
    eye(d, 1150, 540, 28)
    eye(d, 1410, 540, 28)
    poly(d, [(1245, 625), (1315, 625), (1280, 670)], width=SW_THIN)
    smile(d, 1235, 670, 48, 36, 10, 170)
    smile(d, 1325, 670, 48, 36, 10, 170)
    # Whiskers
    for dy in (-35, 0, 35):
        thick_line(d, (880, 620 + dy), (1040, 635 + dy // 2), width=SW_THIN)
        thick_line(d, (1680, 620 + dy), (1520, 635 + dy // 2), width=SW_THIN)
    # Yarn ball beside cat
    circle(d, 640, 1270, 125)
    smile(d, 640, 1270, 95, 60, 200, 340)
    smile(d, 640, 1270, 95, 60, 20, 160)
    return img


def draw_dinosaur():
    img, d = new_canvas()
    ground_hill(d, 1320, 50)
    cloud(d, 560, 270, 0.85)
    sun_with_rays(d, 2120, 260, 100, 45, 8)
    # Back plates
    for px, py, r in [(1050, 650, 65), (1210, 580, 72), (1390, 600, 72), (1550, 680, 65), (1710, 820, 55)]:
        circle(d, px, py, r)
    # Tail
    poly(d, [(1540, 920), (2080, 1050), (1600, 1180)])
    # Legs (back & front)
    rrect(d, 1020, 1090, 1190, 1365, radius=50)
    rrect(d, 1410, 1090, 1580, 1365, radius=50)
    # Body
    ellipse(d, 1310, 940, 390, 280)
    # Belly stripes/spots
    circle(d, 1260, 920, 62)
    circle(d, 1430, 880, 48)
    circle(d, 1470, 1020, 42)
    # Neck
    poly(d, [(860, 870), (770, 430), (1020, 450), (1120, 880)])
    # Head
    ellipse(d, 800, 440, 240, 175)
    eye(d, 740, 405, 26)
    smile(d, 745, 485, 115, 65, 15, 155)
    # Little nostrils
    circle(d, 625, 420, 12, fill=INK, width=2)
    # Egg on ground
    ellipse(d, 2060, 1250, 90, 120)
    poly(d, [(1975, 1245), (2020, 1215), (2060, 1255), (2105, 1215), (2145, 1245), (2105, 1275), (2060, 1235), (2020, 1275)], width=SW_THIN)
    return img


def draw_elephant():
    img, d = new_canvas()
    ground_hill(d, 1330, 45)
    # Little tail
    thick_line(d, (1760, 930), (1900, 1060), width=SW)
    ellipse(d, 1920, 1085, 42, 28)
    # Legs
    rrect(d, 1040, 1060, 1230, 1370, radius=48)
    rrect(d, 1510, 1060, 1700, 1370, radius=48)
    # Toenails
    for lx in (1085, 1145, 1555, 1615):
        circle(d, lx, 1345, 22)
    # Body
    ellipse(d, 1380, 920, 420, 310)
    # Big floppy ear
    ellipse(d, 1180, 680, 220, 265)
    ellipse(d, 1185, 690, 145, 185, width=SW_THIN)
    # Head
    circle(d, 930, 650, 250)
    # Trunk curving up happily
    poly(d, [(720, 680), (540, 740), (490, 600), (580, 560), (630, 650), (740, 590)])
    # Water drops from trunk
    for wx, wy in [(470, 440), (560, 370), (650, 430)]:
        ellipse(d, wx, wy, 28, 42)
    # Face
    eye(d, 855, 595, 26)
    smile(d, 850, 725, 70, 42, 15, 150)
    # Little blanket on back
    rrect(d, 1260, 615, 1560, 820, radius=36)
    poly(d, star_poly(1410, 718, 62, 28))
    return img


def draw_butterfly():
    img, d = new_canvas()
    # Decorative flowers at bottom corners
    flower(d, 360, 1300, 50, 42)
    flower(d, 2200, 1300, 50, 42)
    # Upper wings
    ellipse(d, 860, 570, 410, 310)
    ellipse(d, 1700, 570, 410, 310)
    # Lower wings
    ellipse(d, 930, 1020, 310, 260)
    ellipse(d, 1630, 1020, 310, 260)
    # Big bold patterns inside wings (easy for 2-4yo to fill!)
    circle(d, 800, 530, 145)
    circle(d, 1760, 530, 145)
    circle(d, 910, 1030, 105)
    circle(d, 1650, 1030, 105)
    circle(d, 640, 690, 65)
    circle(d, 1920, 690, 65)
    # Antennae
    thick_line(d, (1240, 380), (1120, 200), width=SW)
    thick_line(d, (1320, 380), (1440, 200), width=SW)
    circle(d, 1110, 185, 42)
    circle(d, 1450, 185, 42)
    # Body segments
    ellipse(d, 1280, 910, 110, 350)
    thick_line(d, (1182, 790), (1378, 790), width=SW_THIN)
    thick_line(d, (1175, 920), (1385, 920), width=SW_THIN)
    thick_line(d, (1190, 1050), (1370, 1050), width=SW_THIN)
    # Head
    circle(d, 1280, 470, 135)
    eye(d, 1230, 450, 22)
    eye(d, 1330, 450, 22)
    smile(d, 1280, 495, 58, 36, 15, 165)
    return img


# ---------------------------------------------------------------------------
# VEHICLES (3)
# ---------------------------------------------------------------------------

def draw_fire_truck():
    img, d = new_canvas()
    # Road
    rrect(d, -40, 1300, W + 40, H + 40, radius=0)
    cloud(d, 500, 260, 0.85)
    cloud(d, 2040, 280, 0.8)
    # Ladder on top
    rrect(d, 560, 460, 1740, 565, radius=24)
    for rx in range(680, 1680, 160):
        thick_line(d, (rx, 465), (rx, 560), width=SW_THIN)
    # Flashing siren light on cab roof
    rrect(d, 1820, 490, 1960, 610, radius=38)
    # Main truck body
    rrect(d, 480, 610, 1680, 1210, radius=45)
    # Cab
    rrect(d, 1650, 610, 2140, 1210, radius=55)
    # Cab window
    rrect(d, 1730, 690, 2050, 940, radius=32)
    # Side compartment panels
    rrect(d, 580, 720, 1020, 1070, radius=26)
    rrect(d, 1110, 720, 1550, 1070, radius=26)
    # Headlight & bumper
    rrect(d, 2080, 1010, 2170, 1110, radius=20)
    rrect(d, 430, 1140, 2190, 1235, radius=30)
    # Big chunky wheels
    for wx in (860, 1840):
        circle(d, wx, 1230, 175)
        circle(d, wx, 1230, 92)
        circle(d, wx, 1230, 34)
    return img


def draw_train():
    img, d = new_canvas()
    # Track
    rrect(d, -40, 1330, W + 40, H + 40, radius=0)
    # Steam puffs
    circle(d, 740, 360, 70)
    circle(d, 910, 280, 92)
    circle(d, 1120, 240, 110)
    # Smokestack
    poly(d, [(660, 710), (620, 480), (830, 480), (790, 710)])
    # Boiler
    rrect(d, 520, 700, 1360, 1180, radius=55)
    # Cowcatcher front
    poly(d, [(520, 980), (310, 1210), (520, 1210)])
    # Cab
    rrect(d, 1280, 490, 1760, 1180, radius=36)
    # Cab roof
    rrect(d, 1220, 430, 1820, 515, radius=28)
    # Cab window
    rrect(d, 1365, 575, 1675, 840, radius=28)
    # Coupling + mini coal car
    rrect(d, 1760, 1050, 1870, 1110, radius=14)
    rrect(d, 1860, 780, 2320, 1180, radius=36)
    # Boiler stripes
    rrect(d, 870, 700, 1010, 1180, radius=0)
    # Wheels
    for wx, wr in [(740, 145), (1100, 145), (1520, 185), (2090, 145)]:
        circle(d, wx, 1215, wr)
        circle(d, wx, 1215, int(wr * 0.52))
    return img


def draw_airplane():
    img, d = new_canvas()
    cloud(d, 460, 310, 0.9)
    cloud(d, 2060, 290, 0.95)
    cloud(d, 680, 1290, 1.0)
    cloud(d, 1950, 1260, 0.85)
    # Top wing (behind fuselage)
    poly(d, [(1060, 620), (1260, 290), (1540, 290), (1380, 620)])
    # Tail fin
    poly(d, [(1720, 700), (1950, 420), (2130, 420), (2020, 740)])
    # Fuselage
    ellipse(d, 1260, 780, 760, 225)
    # Nose cone
    ellipse(d, 540, 780, 90, 115)
    # Propeller blades
    ellipse(d, 430, 560, 46, 175)
    ellipse(d, 430, 1000, 46, 175)
    circle(d, 430, 780, 56)
    # Cockpit & round passenger windows
    rrect(d, 740, 645, 980, 810, radius=42)
    for wx in (1140, 1340, 1540):
        circle(d, wx, 740, 68)
    # Bottom wing (in front of fuselage)
    poly(d, [(980, 880), (1360, 880), (1540, 1250), (1210, 1250)])
    return img


# ---------------------------------------------------------------------------
# OUTSIDE / NATURE (3)
# ---------------------------------------------------------------------------

def draw_sunny_park():
    img, d = new_canvas()
    ground_hill(d, 1150, 140)
    sun_with_rays(d, 2120, 270, 125, 58, 10)
    cloud(d, 560, 270, 0.95)
    # Tree trunk
    rrect(d, 640, 730, 840, 1230, radius=28)
    # Big puffy tree crown (merged white + black outline)
    puffs = [(560, 640, 190), (740, 490, 220), (920, 640, 190), (740, 720, 190)]
    for px, py, pr in puffs:
        d.ellipse([px - pr - SW, py - pr - SW, px + pr + SW, py + pr + SW], fill=INK)
    for px, py, pr in puffs:
        d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=WHITE)
    # Apples in tree
    for ax, ay in [(610, 640), (760, 520), (880, 660)]:
        circle(d, ax, ay, 48)
    # Park bench on right
    rrect(d, 1460, 960, 2060, 1080, radius=22)
    rrect(d, 1440, 1110, 2080, 1190, radius=22)
    rrect(d, 1520, 1190, 1590, 1320, radius=14)
    rrect(d, 1930, 1190, 2000, 1320, radius=14)
    # Flowers
    flower(d, 380, 1290, 40, 34)
    flower(d, 1180, 1320, 40, 34)
    return img


def draw_farm_barn():
    img, d = new_canvas()
    ground_hill(d, 1230, 90)
    sun_with_rays(d, 410, 260, 110, 50, 10)
    cloud(d, 2050, 270, 0.9)
    # Silo beside barn
    rrect(d, 1640, 520, 1970, 1260, radius=30)
    ellipse(d, 1805, 520, 165, 130)
    rrect(d, 1640, 520, 1970, 1260, radius=0)  # Clean join line
    for wy in (680, 890):
        rrect(d, 1745, wy, 1865, wy + 115, radius=20)
    # Barn main walls
    rrect(d, 680, 740, 1660, 1290, radius=16)
    # Gambrel barn roof
    poly(d, [(590, 750), (820, 440), (1170, 300), (1520, 440), (1750, 750)])
    # Hayloft window
    rrect(d, 1070, 510, 1270, 680, radius=18)
    # Big X barn doors
    rrect(d, 950, 860, 1390, 1290, radius=14)
    thick_line(d, (1170, 860), (1170, 1290), width=SW)
    thick_line(d, (950, 860), (1390, 1290), width=SW_THIN)
    thick_line(d, (1390, 860), (950, 1290), width=SW_THIN)
    # Fence on left
    for fx in (240, 410, 580):
        rrect(d, fx, 1040, fx + 55, 1310, radius=14)
    rrect(d, 180, 1100, 680, 1150, radius=10)
    rrect(d, 180, 1200, 680, 1250, radius=10)
    return img


def draw_rainbow_garden():
    img, d = new_canvas()
    # Big bold 4-band rainbow arcs (drawn largest to smallest)
    cx, cy = 1280, 1160
    radii = [880, 750, 620, 490, 360]
    for r in radii:
        circle(d, cx, cy, r)
    # Ground hill cuts bottom of rainbow cleanly
    ground_hill(d, 1160, 120)
    # Fluffy clouds at rainbow feet
    cloud(d, 560, 1080, 1.05)
    cloud(d, 2000, 1080, 1.05)
    # Big cheerful flowers in foreground
    for fx, fy in [(620, 1340), (1050, 1300), (1510, 1300), (1940, 1340)]:
        thick_line(d, (fx, fy), (fx, 1580), width=SW)
        flower(d, fx, fy, 46, 38)
    # Sun peeking in center arch
    circle(d, 1280, 990, 115)
    eye(d, 1240, 970, 18)
    eye(d, 1320, 970, 18)
    smile(d, 1280, 1005, 50, 32, 15, 165)
    return img


# ---------------------------------------------------------------------------
# HOUSE & SCHOOL (3)
# ---------------------------------------------------------------------------

def draw_cozy_house():
    img, d = new_canvas()
    ground_hill(d, 1260, 70)
    sun_with_rays(d, 2140, 270, 110, 50, 10)
    cloud(d, 480, 260, 0.9)
    # Chimney
    rrect(d, 1520, 340, 1700, 660, radius=16)
    circle(d, 1610, 250, 52)
    circle(d, 1710, 170, 66)
    # House body
    rrect(d, 740, 710, 1820, 1310, radius=24)
    # Triangular roof
    poly(d, [(620, 730), (1280, 270), (1940, 730)])
    # Attic round window
    circle(d, 1280, 550, 82)
    # Door
    rrect(d, 1150, 920, 1410, 1310, radius=36)
    circle(d, 1355, 1125, 22)
    # Left & right windows with cross panes
    for wx in (830, 1510):
        rrect(d, wx, 830, wx + 220, 1050, radius=22)
        thick_line(d, (wx + 110, 830), (wx + 110, 1050), width=SW_THIN)
        thick_line(d, (wx, 940), (wx + 220, 940), width=SW_THIN)
    # Winding path
    poly(d, [(1150, 1310), (1410, 1310), (1560, 1600), (1000, 1600)])
    # Bush on left
    cloud(d, 480, 1240, 0.78)
    return img


def draw_bedroom():
    img, d = new_canvas()
    # Floor line
    rrect(d, -40, 1240, W + 40, H + 40, radius=0)
    # Oval rug on floor
    ellipse(d, 1280, 1420, 540, 115)
    ellipse(d, 1280, 1420, 380, 72, width=SW_THIN)
    # Window on left wall
    rrect(d, 260, 260, 760, 780, radius=28)
    thick_line(d, (510, 260), (510, 780), width=SW_THIN)
    thick_line(d, (260, 520), (760, 520), width=SW_THIN)
    # Framed picture on wall
    rrect(d, 1020, 280, 1480, 620, radius=24)
    poly(d, star_poly(1250, 450, 110, 50))
    # Bed headboard & footboard
    rrect(d, 880, 760, 1020, 1280, radius=36)
    rrect(d, 2120, 920, 2240, 1280, radius=36)
    # Mattress & cozy blanket
    rrect(d, 1000, 960, 2140, 1230, radius=32)
    rrect(d, 1290, 955, 2140, 1230, radius=32)
    # Stripes on blanket
    for bx in (1540, 1820):
        thick_line(d, (bx, 960), (bx, 1225), width=SW_THIN)
    # Pillow
    ellipse(d, 1140, 920, 135, 72)
    # Nightstand & lamp on left of bed
    rrect(d, 440, 950, 780, 1280, radius=24)
    rrect(d, 490, 1010, 730, 1120, radius=16)
    circle(d, 610, 1065, 18)
    # Lamp
    rrect(d, 585, 840, 635, 950, radius=12)
    poly(d, [(480, 845), (535, 690), (685, 690), (740, 845)])
    return img


def draw_school_bus():
    img, d = new_canvas()
    # Road
    rrect(d, -40, 1300, W + 40, H + 40, radius=0)
    # Schoolhouse in background left
    rrect(d, 240, 520, 960, 1140, radius=20)
    poly(d, [(180, 540), (600, 230), (1020, 540)])
    # Bell tower
    rrect(d, 520, 120, 680, 280, radius=20)
    circle(d, 600, 200, 42)
    # School windows & door
    rrect(d, 515, 790, 685, 1140, radius=22)
    rrect(d, 310, 650, 455, 810, radius=16)
    rrect(d, 745, 650, 890, 810, radius=16)
    # Big friendly school bus in foreground
    rrect(d, 760, 660, 2120, 1220, radius=55)
    # Hood
    rrect(d, 2060, 860, 2310, 1220, radius=48)
    # Bus stripe
    rrect(d, 760, 980, 2120, 1060, radius=0)
    # Windows
    for wx in (850, 1130, 1410, 1690):
        rrect(d, wx, 735, wx + 220, 935, radius=24)
    # Stop sign arm
    rrect(d, 1960, 735, 2070, 935, radius=20)
    # Wheels
    for wx in (1100, 1940):
        circle(d, wx, 1235, 165)
        circle(d, wx, 1235, 84)
    return img


# ---------------------------------------------------------------------------
# UNDERWATER (3)
# ---------------------------------------------------------------------------

def draw_whale_fish():
    img, d = new_canvas()
    # Sandy seabed
    ground_hill(d, 1340, 70)
    # Water spout drops
    for sx, sy, r in [(1050, 270, 52), (1210, 220, 62), (1370, 270, 52)]:
        circle(d, sx, sy, r)
    # Whale tail
    poly(d, [(1720, 780), (2060, 520), (2010, 780), (2120, 990), (1740, 890)])
    # Whale body
    ellipse(d, 1190, 780, 590, 350)
    # Belly curve
    poly(d, [(660, 880), (1440, 940), (1440, 1110), (760, 1080)])
    # Re-stroke whale outline cleanly? Even simpler: draw striped belly lines
    ellipse(d, 1190, 780, 590, 350)
    # Fin
    ellipse(d, 1220, 1040, 150, 85)
    # Face
    eye(d, 870, 740, 30)
    smile(d, 870, 885, 185, 85, 10, 145)
    # Little friend fish on left & bubbles
    poly(d, [(480, 1180), (350, 1090), (350, 1270)])
    ellipse(d, 560, 1180, 120, 82)
    eye(d, 615, 1160, 16)
    for bx, by, br in [(460, 520, 44), (540, 380, 58), (2180, 420, 48), (2080, 1170, 54)]:
        circle(d, bx, by, br)
    return img


def draw_octopus():
    img, d = new_canvas()
    ground_hill(d, 1360, 60)
    # 6 big chunky tentacles radiating from bottom of head
    tentacles = [
        (560, 1120, 220, 85),
        (780, 1220, 190, 85),
        (1060, 1260, 165, 85),
        (1500, 1260, 165, 85),
        (1780, 1220, 190, 85),
        (2000, 1120, 220, 85),
    ]
    for tx, ty, rx, ry in tentacles:
        ellipse(d, tx, ty, rx, ry)
    # Big round octopus head
    ellipse(d, 1280, 710, 410, 360)
    # Cute spots on head
    circle(d, 1040, 520, 62)
    circle(d, 1510, 540, 54)
    circle(d, 1320, 430, 46)
    # Face
    eye(d, 1140, 730, 34)
    eye(d, 1420, 730, 34)
    smile(d, 1280, 820, 115, 68, 15, 165)
    # Bubbles & starfish
    for bx, by, br in [(480, 360, 58), (620, 240, 42), (2050, 350, 64), (1920, 220, 44)]:
        circle(d, bx, by, br)
    poly(d, star_poly(2120, 1360, 120, 54))
    return img


def draw_submarine():
    img, d = new_canvas()
    ground_hill(d, 1360, 55)
    # Periscope
    rrect(d, 1190, 260, 1275, 580, radius=24)
    rrect(d, 1190, 240, 1430, 335, radius=32)
    # Conning tower
    rrect(d, 1040, 490, 1520, 730, radius=48)
    # Propeller at back
    ellipse(d, 460, 810, 44, 130)
    ellipse(d, 460, 1050, 44, 130)
    rrect(d, 460, 895, 600, 965, radius=18)
    # Hull
    ellipse(d, 1320, 930, 760, 295)
    # Nose stripe
    rrect(d, 1840, 710, 1930, 1150, radius=14)
    # 3 big porthole windows
    for px in (960, 1320, 1680):
        circle(d, px, 930, 125)
        circle(d, px, 930, 84, width=SW_THIN)
    # Bubbles
    for bx, by, br in [(640, 340, 55), (760, 220, 42), (1980, 360, 60), (2120, 250, 44)]:
        circle(d, bx, by, br)
    return img


# ---------------------------------------------------------------------------
# SPACE (3)
# ---------------------------------------------------------------------------

def draw_rocket_planets():
    img, d = new_canvas()
    # Ringed planet top-left
    ellipse(d, 500, 420, 270, 75)
    circle(d, 500, 420, 145)
    # Cratered planet bottom-right
    circle(d, 2060, 1140, 195)
    circle(d, 1990, 1080, 48, width=SW_THIN)
    circle(d, 2130, 1190, 38, width=SW_THIN)
    # Big stars
    poly(d, star_poly(2060, 340, 110, 48))
    poly(d, star_poly(480, 1160, 98, 44))
    poly(d, star_poly(1720, 620, 72, 32))
    # Rocket exhaust flame
    poly(d, [(1150, 1160), (1280, 1470), (1410, 1160)])
    poly(d, [(1215, 1160), (1280, 1360), (1345, 1160)], width=SW_THIN)
    # Side fins
    poly(d, [(1060, 880), (850, 1200), (1080, 1140)])
    poly(d, [(1500, 880), (1710, 1200), (1480, 1140)])
    # Rocket body
    ellipse(d, 1280, 740, 240, 490)
    # Nose cone line & bottom band
    rrect(d, 1040, 1060, 1520, 1175, radius=24)
    # Porthole window
    circle(d, 1280, 660, 125)
    circle(d, 1280, 660, 84, width=SW_THIN)
    return img


def draw_astronaut():
    img, d = new_canvas()
    # Moon surface at bottom
    ground_hill(d, 1280, 130)
    circle(d, 560, 1420, 68, width=SW_THIN)
    circle(d, 2020, 1400, 82, width=SW_THIN)
    # Stars & small planet
    poly(d, star_poly(460, 340, 105, 46))
    poly(d, star_poly(2100, 360, 105, 46))
    circle(d, 2060, 820, 115)
    # Backpack
    rrect(d, 960, 680, 1600, 1140, radius=55)
    # Arms waving
    ellipse(d, 860, 820, 175, 85)
    ellipse(d, 1700, 780, 175, 85)
    circle(d, 700, 780, 72)
    circle(d, 1860, 740, 72)
    # Legs & boots
    rrect(d, 1060, 1040, 1230, 1350, radius=48)
    rrect(d, 1330, 1040, 1500, 1350, radius=48)
    # Torso suit
    rrect(d, 1030, 690, 1530, 1120, radius=70)
    # Chest control panel
    rrect(d, 1155, 800, 1405, 975, radius=22)
    circle(d, 1220, 888, 28, width=SW_THIN)
    circle(d, 1335, 888, 28, width=SW_THIN)
    # Helmet
    circle(d, 1280, 470, 255)
    # Visor
    ellipse(d, 1280, 480, 185, 145)
    # Happy face inside visor
    eye(d, 1215, 465, 22)
    eye(d, 1345, 465, 22)
    smile(d, 1280, 510, 65, 38, 15, 165)
    return img


def draw_moon_stars():
    img, d = new_canvas()
    # Big friendly crescent moon (drawn via outer circle + inner cutout)
    # To make it cleanly fillable with a closed black outline, construct crescent polygon
    cx, cy = 1140, 800
    r_out = 480
    r_in = 380
    in_cx, in_cy = 1320, 740
    pts_outer = []
    for i in range(60):
        ang = math.radians(55 + i * (250.0 / 59.0))
        pts_outer.append((cx + math.cos(ang) * r_out, cy + math.sin(ang) * r_out))
    # Find start/end points and connect along inner arc
    pts_inner = []
    start_p = pts_outer[-1]
    end_p = pts_outer[0]
    a1 = math.atan2(start_p[1] - in_cy, start_p[0] - in_cx)
    a2 = math.atan2(end_p[1] - in_cy, end_p[0] - in_cx)
    if a2 < a1:
        a2 += 2 * math.pi
    for i in range(45):
        ang = a1 + (a2 - a1) * (i / 44.0)
        pts_inner.append((in_cx + math.cos(ang) * r_in, in_cy + math.sin(ang) * r_in))
    poly(d, pts_outer + pts_inner)
    # Cute sleepy/happy face on moon
    eye(d, 870, 740, 26)
    smile(d, 895, 835, 65, 40, 15, 155)
    # Big chunky stars around moon
    poly(d, star_poly(1780, 440, 165, 74))
    poly(d, star_poly(1960, 920, 140, 62))
    poly(d, star_poly(1520, 1180, 115, 52))
    poly(d, star_poly(500, 410, 125, 56))
    poly(d, star_poly(460, 1160, 110, 48))
    # Fluffy bedtime cloud
    cloud(d, 1160, 1340, 1.1)
    return img


# ---------------------------------------------------------------------------
# POST-PROCESSING & VALIDATION
# ---------------------------------------------------------------------------

def to_transparent_lineart(rgb_img):
    """Downsample 2x RGB white/black image to 1280x800 RGBA transparent line art."""
    small = rgb_img.resize((OUT_W, OUT_H), Image.Resampling.LANCZOS).convert("L")
    rgba = Image.new("RGBA", (OUT_W, OUT_H), (INK_RGB[0], INK_RGB[1], INK_RGB[2], 0))
    src = small.load()
    dst = rgba.load()
    for y in range(OUT_H):
        for x in range(OUT_W):
            lum = src[x, y]
            if lum < 245:
                # Boost line contrast slightly so thin anti-aliased edges stay bold
                alpha = min(255, int((255 - lum) * 1.18))
                if alpha > 16:
                    dst[x, y] = (INK_RGB[0], INK_RGB[1], INK_RGB[2], alpha)
    return rgba


def count_fillable_regions(rgba_img):
    """Quick BFS connected-component check to verify the page has multiple closed regions."""
    pix = rgba_img.load()
    visited = bytearray(OUT_W * OUT_H)
    regions = 0
    for y in range(0, OUT_H, 4):
        for x in range(0, OUT_W, 4):
            idx = y * OUT_W + x
            if visited[idx] or pix[x, y][3] >= 120:
                continue
            # Flood fill on 4x downsampled grid just for fast sanity count
            q = deque([(x, y)])
            visited[idx] = 1
            area = 0
            while q:
                cx, cy = q.popleft()
                area += 1
                for nx, ny in ((cx + 4, cy), (cx - 4, cy), (cx, cy + 4), (cx, cy - 4)):
                    if 0 <= nx < OUT_W and 0 <= ny < OUT_H:
                        nidx = ny * OUT_W + nx
                        if not visited[nidx] and pix[nx, ny][3] < 120:
                            visited[nidx] = 1
                            q.append((nx, ny))
            if area >= 20:
                regions += 1
    return regions


PAGES = [
    ("animals", "cat", "Friendly Cat", draw_cat),
    ("animals", "dinosaur", "Happy Dinosaur", draw_dinosaur),
    ("animals", "elephant", "Baby Elephant", draw_elephant),
    ("animals", "butterfly", "Butterfly", draw_butterfly),
    ("vehicles", "fire_truck", "Fire Truck", draw_fire_truck),
    ("vehicles", "train", "Choo-Choo Train", draw_train),
    ("vehicles", "airplane", "Propeller Airplane", draw_airplane),
    ("outside", "sunny_park", "Sunny Park", draw_sunny_park),
    ("outside", "farm_barn", "Farm Barn", draw_farm_barn),
    ("outside", "rainbow_garden", "Rainbow Garden", draw_rainbow_garden),
    ("house_school", "cozy_house", "Cozy House", draw_cozy_house),
    ("house_school", "bedroom", "Kid's Bedroom", draw_bedroom),
    ("house_school", "school_bus", "School & Bus", draw_school_bus),
    ("underwater", "whale_fish", "Whale & Fish", draw_whale_fish),
    ("underwater", "octopus", "Friendly Octopus", draw_octopus),
    ("underwater", "submarine", "Submarine", draw_submarine),
    ("space", "rocket_planets", "Rocket & Planets", draw_rocket_planets),
    ("space", "astronaut", "Happy Astronaut", draw_astronaut),
    ("space", "moon_stars", "Moon & Stars", draw_moon_stars),
]

CATEGORIES = [
    {"id": "blank", "label": "Blank", "accent": "#E8D4B7"},
    {"id": "animals", "label": "Animals", "accent": "#F4A261"},
    {"id": "vehicles", "label": "Vehicles", "accent": "#E05A47"},
    {"id": "outside", "label": "Outside", "accent": "#52B788"},
    {"id": "house_school", "label": "Home & School", "accent": "#E9C46A"},
    {"id": "underwater", "label": "Underwater", "accent": "#3B8EA5"},
    {"id": "space", "label": "Space", "accent": "#7B68EE"},
]


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pages_dir = os.path.join(repo_root, "assets", "pages")
    os.makedirs(pages_dir, exist_ok=True)

    manifest = {
        "categories": CATEGORIES,
        "pages": [
            {
                "id": "blank",
                "category": "blank",
                "title": "Blank Paper",
                "path": "",
            }
        ],
    }

    for category, page_id, title, fn in PAGES:
        cat_dir = os.path.join(pages_dir, category)
        os.makedirs(cat_dir, exist_ok=True)
        rgb = fn()
        rgba = to_transparent_lineart(rgb)
        out_path = os.path.join(cat_dir, f"{page_id}.png")
        rgba.save(out_path, "PNG", optimize=True)
        regions = count_fillable_regions(rgba)
        print(f"Generated {category}/{page_id}.png ({regions} fillable regions)")
        manifest["pages"].append(
            {
                "id": f"{category}_{page_id}",
                "category": category,
                "title": title,
                "path": f"res://assets/pages/{category}/{page_id}.png",
            }
        )

    manifest_path = os.path.join(pages_dir, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"Wrote {manifest_path} with {len(manifest['pages'])} pages.")


if __name__ == "__main__":
    main()
