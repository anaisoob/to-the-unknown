# Meat and bread

Resource icons of the port's own goods: meat (151, from the butchery) and bread (152, from
the bakery). Modelled and rendered by `render.py` (Blender 4.5, Cycles), no outside assets.

    blender -b -P art/food-icons/render.py -- /tmp/icons
    cd /tmp/icons
    for n in meat bread; do
      convert ${n}_256.png -trim +repage -resize 60x60 -gravity center -background none -extent 64x64 ${n}@2x.png
      convert ${n}@2x.png -resize 32x32 ${n}.png
      convert ${n}.png -colorspace Gray ${n}_grey.png
    done

The game currently uses the 32 px images and their greyscale variants in `tools/extras/`,
which the converter reads as additional resource icons. `151@2x.png` and `152@2x.png`
here are the 64 px versions; to include them in the HD icon set they still have to be
copied to `art/resource-icon-reconstructions/selected/`.
