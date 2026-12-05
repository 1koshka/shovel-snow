#!/bin/sh
# Набор ракурсов мира: sh tools/world_view/shots.sh <папка> [суффикс]  (нужен http.server на 8766 в tools/world_view)
OUT=$1; S=${2:-}
U="http://localhost:8766/world_view/view.html?w=1280&h=720"
cd "$(dirname "$0")"
node shot.js "$U&cam=0,7,24&look=0,5,-10&fov=65&shadow=90" $OUT/hub$S.png &
node shot.js "$U&cam=-20,60,120&look=0,0,-20&fov=60" $OUT/over$S.png &
node shot.js "$U&cam=30,9,-12&look=-5,6,-80&fov=60&shadow=90" $OUT/houses$S.png &
wait
node shot.js "$U&cam=0,14,40&look=0,10,128&fov=60&shadow=90" $OUT/plaza$S.png &
node shot.js "$U&cam=150,30,-10&look=260,10,-40&fov=60" $OUT/edge$S.png &
node shot.js "$U&top=1&size=760&look=0,0,60" $OUT/top$S.png &
wait
