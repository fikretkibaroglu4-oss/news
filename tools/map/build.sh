#!/usr/bin/env bash
# Natural Earth 5.1.1 (public domain) -> game/data/map.{bin,json}
set -euo pipefail
cd "$(dirname "$0")"; C=../cache/map; mkdir -p $C; [ -d node_modules ] || npm i --silent
B=https://naturalearth.s3.amazonaws.com/10m_cultural
for n in ne_10m_admin_0_countries ne_10m_admin_0_countries_iso ne_10m_populated_places_simple; do
  [ -f $C/$n/$n.shp ] && continue
  curl -fsS -m 120 -o $C/$n.zip $B/$n.zip; mkdir -p $C/$n; unzip -qo $C/$n.zip -d $C/$n
done
M=node_modules/.bin/mapshaper; P="+proj=eqearth +lon_0=11"
$M $C/ne_10m_admin_0_countries/ne_10m_admin_0_countries.shp -filter 'ADM0_A3=="KOS"' -filter-fields ADM0_A3,SOV_A3,SOVEREIGNT,NAME,ISO_A3_EH -o $C/kos.shp force 2>/dev/null
$M $C/ne_10m_admin_0_countries_iso/ne_10m_admin_0_countries_iso.shp -filter 'ADM0_A3!="ATA"' -filter-fields ADM0_A3,SOV_A3,SOVEREIGNT,NAME,ISO_A3_EH -erase $C/kos.shp -o $C/iso.shp force 2>/dev/null
$M $C/iso.shp -o $C/iso.csv force 2>/dev/null; python3 -I owners.py $C/iso.csv > $C/owner.js
$M -i $C/iso.shp $C/kos.shp combine-files -merge-layers force -each "$(cat $C/owner.js)" -dissolve2 id \
  -proj "$P" -simplify visvalingam weighted 11% keep-shapes -clean -o $C/world.json format=geojson precision=100 force \
  -innerlines -o $C/inner.json format=geojson precision=100 force 2>/dev/null
$M $C/ne_10m_populated_places_simple/ne_10m_populated_places_simple.shp -filter 'adm0cap==1' -filter-fields name,adm0_a3,latitude,longitude -proj "$P" -o $C/caps.json format=geojson precision=100 force 2>/dev/null
node pack.js $C ../../game/data
