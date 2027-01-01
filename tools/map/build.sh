#!/usr/bin/env bash
# Natural Earth 5.1.1 (public domain) -> game/data/map.{bin,json}
set -euo pipefail
cd "$(dirname "$0")"; C=../cache/map; mkdir -p $C; [ -d node_modules ] || npm i --silent
B=https://naturalearth.s3.amazonaws.com/10m_cultural
for n in ne_10m_admin_0_countries ne_10m_admin_0_disputed_areas ne_10m_populated_places_simple; do
  [ -f $C/$n/$n.shp ] && continue
  curl -fsS -m 120 -o $C/$n.zip $B/$n.zip; mkdir -p $C/$n; unzip -qo $C/$n.zip -d $C/$n
done
M=node_modules/.bin/mapshaper; P="+proj=eqearth +lon_0=11"
SRC=$C/ne_10m_admin_0_countries/ne_10m_admin_0_countries.shp
$M $SRC -filter-fields ADM0_A3,SOV_A3,SOVEREIGNT,ISO_A3_EH -o $C/names.csv format=csv force 2>/dev/null
python3 -I owners.py $C/names.csv > $C/owner.js
# Areas drawn by control but assigned here by UN-recognised status: Golan Heights, and Western Sahara west of the berm
$M $C/ne_10m_admin_0_disputed_areas/ne_10m_admin_0_disputed_areas.shp -filter '(BRK_NAME=="Golan Heights") || (BRK_NAME=="W. Sahara" && ADM0_A3=="MAR")' \
  -each 'id = BRK_NAME=="Golan Heights" ? "SYR" : "ESH"' -filter-fields id -o $C/fix.shp force 2>/dev/null
$M $SRC -filter-fields ADM0_A3,SOVEREIGNT -erase $C/fix.shp -explode -each "$(cat $C/owner.js)" -filter-fields id -o $C/owned.shp force 2>/dev/null
$M -i $C/owned.shp $C/fix.shp combine-files -merge-layers force -dissolve2 id \
  -proj "$P" -simplify visvalingam weighted 11% keep-shapes -clean -o $C/world.json format=geojson precision=100 force \
  -innerlines -o $C/inner.json format=geojson precision=100 force 2>/dev/null
$M $C/ne_10m_populated_places_simple/ne_10m_populated_places_simple.shp -filter 'adm0cap==1' -filter-fields name,adm0_a3,latitude,longitude -proj "$P" -o $C/caps.json format=geojson precision=100 force 2>/dev/null
node pack.js $C ../../game/data
