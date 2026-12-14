"""Crea un GIF y una hoja de contacto con los fotogramas de la escena de muestra."""
import glob
from PIL import Image

frames = sorted(glob.glob("shots/dis/anim/f*.png"))
small = [Image.open(f).convert("RGB").resize((270, 600)) for f in frames]
small[0].save("shots/dis_muestra.gif", save_all=True, append_images=small[1:], duration=50, loop=0)
pick = small[::10][:8]
sheet = Image.new("RGB", (270 * len(pick), 600))
for i, im in enumerate(pick):
    sheet.paste(im, (270 * i, 0))
sheet.save("shots/dis_hoja_contacto.png")
print("VIDEO gif y hoja de contacto creados (%d fotogramas)" % len(frames))
