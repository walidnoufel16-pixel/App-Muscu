# Retouche de la couverture du carrousel épaules : enlève la flèche rouge et colore les épaules en turquoise Oxa.
# python3 outils/reseaux/carrousel-epaules-retouche.py sources/jason-apres.jpg sources/jason-apres-epaules.jpg
# Sans surbrillance (flèche enlevée seulement) : ajouter --sans-couleur
# Même script pour la photo de gauche : python3 outils/reseaux/carrousel-epaules-retouche.py sources/jason-avant.jpg sources/jason-avant-epaules.jpg
import sys, cv2, numpy as np
src, out = sys.argv[1], sys.argv[2]
AVANT = 'avant' in src
COULEUR = '--sans-couleur' not in sys.argv
im = cv2.imread(src); h, w = im.shape[:2]
b, g, r = [im[:, :, i].astype(int) for i in range(3)]
# 1. flèche : rouge vif + son ombre noire, dans le coin haut droit
zone = np.zeros((h, w), np.uint8)
if not AVANT: zone[0:320, 680:w] = 1
rouge = ((r > 170) & (g < 110) & (b < 110)).astype(np.uint8) * zone
noir = ((r + g + b) < 260).astype(np.uint8) * zone
proche = cv2.dilate(rouge, np.ones((90, 90), np.uint8))
masque = cv2.dilate(rouge | (noir & proche), np.ones((15, 15), np.uint8)) * 255
im = cv2.inpaint(im, masque, 12, cv2.INPAINT_TELEA)
# 2. épaules en turquoise Oxa (#2dd4bf), lumière d'origine gardée
ell = np.zeros((h, w), np.float32)
ELL = [((124, 388), (30, 46), 15), ((310, 378), (30, 46), -15)] if AVANT else [((292, 525), (85, 120), 20), ((858, 505), (88, 120), -20)]
for c, ax, ang in ELL:
    cv2.ellipse(ell, c, ax, ang, 0, 360, 1.0, -1)
hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV)
peau = ((hsv[:, :, 0] >= 5) & (hsv[:, :, 0] <= 25) & (hsv[:, :, 1] > 40)).astype(np.float32)
peau = cv2.morphologyEx(peau, cv2.MORPH_CLOSE, np.ones((15, 15), np.uint8))
a = (1.0 if COULEUR else 0.0) * cv2.GaussianBlur(ell * peau, (21, 21) if AVANT else (41, 41), 0) * 0.6
lum = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255
teinte = np.stack([lum * 191 * 1.25, lum * 212 * 1.25, lum * 45 * 1.25], -1).clip(0, 255)
res = im * (1 - a[..., None]) + teinte * a[..., None]
cv2.imwrite(out, res.astype(np.uint8))
