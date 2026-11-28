# Incruste une capture de l'app dans l'écran du téléphone de la photo 4 du carrousel « record » (coins mesurés sur cette photo).
# Usage : python3 outils/reseaux/incruster-ecran.py photo.jpg capture.png sortie.jpg
import sys, numpy as np
from PIL import Image, ImageFilter
photo, capture, sortie = sys.argv[1:4]
im = Image.open(photo).convert("RGB")
cap = Image.open(capture).convert("RGB")
W, H = cap.size; cap = cap.crop((0, 0, W, round(W * 16 / 9)))  # écran 16:9 (iPhone 8)
w, h = cap.size
# coins de l'écran dans la photo : haut-gauche, haut-droit, bas-droit, bas-gauche
dst = [(1055, 1443), (1207, 1563), (855, 1865), (722, 1732)]
src = [(0, 0), (w, 0), (w, h), (0, h)]
def coeffs(a, b):  # a = points de sortie, b = points source
    M = []; v = []
    for (x, y), (X, Y) in zip(a, b):
        M.append([x, y, 1, 0, 0, 0, -X * x, -X * y]); v.append(X)
        M.append([0, 0, 0, x, y, 1, -Y * x, -Y * y]); v.append(Y)
    return np.linalg.solve(np.array(M, float), np.array(v, float))
S = 3  # suréchantillonnage
big = im.size[0] * S, im.size[1] * S
c = coeffs([(x * S, y * S) for x, y in dst], src)
warp = cap.transform(big, Image.PERSPECTIVE, c, Image.BICUBIC).resize(im.size, Image.LANCZOS)
mask = Image.new("L", cap.size, 255).transform(big, Image.PERSPECTIVE, c, Image.BILINEAR).resize(im.size, Image.LANCZOS)
mask = mask.filter(ImageFilter.GaussianBlur(0.8))
# léger voile pour fondre l'écran dans la lumière de la photo
warp = Image.blend(warp, Image.new("RGB", im.size, (150, 150, 150)), 0.08)
im.paste(warp, (0, 0), mask)
im.save(sortie, quality=95)
im.crop((650, 1380, 1300, 1950)).save(sortie.replace(".jpg", "-zoom.png"))
