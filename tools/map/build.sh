#!/usr/bin/env bash
# Natural Earth 5.1.1 (public domain) -> game/data/map.{bin,json}
set -euo pipefail
cd "$(dirname "$0")"; C=../cache/map; mkdir -p $C; [ -d node_modules ] || npm i --silent
B=https://naturalearth.s3.amazonaws.com/10m_cultural
for n in ne_10m_admin_0_countries ne_10m_admin_0_disputed_areas ne_10m_populated_places_simple ne_10m_populated_places ne_10m_admin_0_boundary_lines_land; do
  [ -f $C/$n/$n.shp ] && continue
  curl -fsS -m 120 -o $C/$n.zip $B/$n.zip; mkdir -p $C/$n; unzip -qo $C/$n.zip -d $C/$n
done
for n in ne_10m_geography_marine_polys ne_10m_lakes ne_10m_rivers_lake_centerlines ne_10m_geography_regions_polys ne_10m_antarctic_ice_shelves_polys; do
  [ -f $C/$n/$n.shp ] && continue
  curl -fsS -m 120 -o $C/$n.zip ${B%10m*}10m_physical/$n.zip; mkdir -p $C/$n; unzip -qo $C/$n.zip -d $C/$n
done
M=node_modules/.bin/mapshaper
SRC=$C/ne_10m_admin_0_countries/ne_10m_admin_0_countries.shp
$M $SRC -filter-fields ADM0_A3,SOV_A3,SOVEREIGNT,ISO_A3_EH -o $C/names.csv format=csv force 2>/dev/null
python3 -I owners.py $C/names.csv > $C/owner.js
# Areas drawn by control but assigned here by UN-recognised status: Golan Heights, and Western Sahara west of the berm
$M $C/ne_10m_admin_0_disputed_areas/ne_10m_admin_0_disputed_areas.shp -filter '(BRK_NAME=="Golan Heights") || (BRK_NAME=="W. Sahara" && ADM0_A3=="MAR")' \
  -each 'id = BRK_NAME=="Golan Heights" ? "SYR" : "ESH"' -filter-fields id -o $C/fix.shp force 2>/dev/null
$M $SRC -filter-fields ADM0_A3,SOVEREIGNT -erase $C/fix.shp -explode -each "$(cat $C/owner.js)" -filter-fields id -o $C/owned.shp force 2>/dev/null
# The ice shelves belong to Antarctica's outline: that is where the ice ends and the sea begins.
$M $C/ne_10m_antarctic_ice_shelves_polys/ne_10m_antarctic_ice_shelves_polys.shp -each 'id="ATA"' -filter-fields id -o $C/shelf.shp force 2>/dev/null
# No point of a coast or border lies more than 600 m from the source, about two pixels at the closest zoom; small states stay within 60 m.
$M -i $C/owned.shp $C/fix.shp $C/shelf.shp combine-files -merge-layers force -dissolve2 id \
  -simplify dp variable interval='this.area < 1e9 ? 60 : this.area < 3e10 ? 250 : 600' keep-shapes -clean -o $C/world.json format=geojson precision=0.0005 force 2>/dev/null
$M $C/world.json -lines -o $C/lines.json format=geojson precision=0.0005 force 2>/dev/null   # TYPE tells a shared border from a coast
# Two coarser levels for views from farther away. A country keeps its borders in common with its neighbours, and no island disappears.
for l in "1 2200" "2 7000"; do set -- $l
  $M $C/world.json -simplify dp interval=$2 keep-shapes -clean -o $C/world$1.json format=geojson precision=0.0005 force 2>/dev/null
  $M $C/world$1.json -lines -o $C/lines$1.json format=geojson precision=0.0005 force 2>/dev/null
done
$M $C/ne_10m_populated_places_simple/ne_10m_populated_places_simple.shp -filter 'adm0cap==1' -filter-fields name,adm0_a3,latitude,longitude -o $C/caps.json format=geojson precision=0.0005 force 2>/dev/null
$M $C/ne_10m_geography_marine_polys/ne_10m_geography_marine_polys.shp -filter 'scalerank<=4 && !!name_en' -filter-fields name_en,featurecla,scalerank -each 'name_en=name_en=="Gulf of America"?"Gulf of Mexico":name_en' \
  -points inner -o $C/marine.json format=geojson precision=0.0005 force 2>/dev/null
# The major lakes, rivers, cities, mountain ranges and deserts. Ranks are Natural Earth's own, 0 the most important.
$M $C/ne_10m_lakes/ne_10m_lakes.shp -filter '+scalerank<=5' -filter-fields name,scalerank -simplify dp interval=400 keep-shapes -o $C/lakes.json format=geojson precision=0.0005 force 2>/dev/null
$M $C/ne_10m_rivers_lake_centerlines/ne_10m_rivers_lake_centerlines.shp -filter '+scalerank<=5 && featurecla!="Canal"' -each 'name=name_en||name' -filter-fields name,scalerank -simplify dp interval=400 -o $C/rivers.json format=geojson precision=0.0005 force 2>/dev/null
$M $C/ne_10m_populated_places/ne_10m_populated_places.shp -filter '+SCALERANK<=3 && +ADM0CAP!=1 && /capital|Populated/.test(FEATURECLA)' -each 'name=NAME_EN||NAME, rank=+SCALERANK, pop=+POP_MAX, id=ADM0_A3' -filter-fields name,rank,pop,id -o $C/cities.json format=geojson precision=0.0005 force 2>/dev/null
$M $C/ne_10m_geography_regions_polys/ne_10m_geography_regions_polys.shp -filter '/Range|Desert|Plateau/.test(FEATURECLA) && +SCALERANK<=2' -each 'name=NAME_EN||NAME, rank=+SCALERANK' -filter-fields name,rank -points inner -o $C/lands.json format=geojson precision=0.0005 force 2>/dev/null
# Borders that are disputed, undecided or only a line of control: drawn dashed.
$M $C/ne_10m_admin_0_boundary_lines_land/ne_10m_admin_0_boundary_lines_land.shp -filter '/Disputed|Indefinite|control|Indeterminant/.test(FEATURECLA)' -filter-fields FEATURECLA,ADM0_LEFT,ADM0_RIGHT -o $C/disputed.json format=geojson precision=0.0005 force 2>/dev/null
[ -f $C/NE1/NE1_50M_SR_W/NE1_50M_SR_W.tif ] || { curl -fsS -m 300 -o $C/NE1.zip ${B%10m*}50m_raster/NE1_50M_SR_W.zip; mkdir -p $C/NE1; unzip -qo $C/NE1.zip -d $C/NE1; }
mkdir -p ../../game/assets/map; [ relief.py -nt ../../game/assets/map/ground.webp ] && python3 -I relief.py $C/NE1/NE1_50M_SR_W/NE1_50M_SR_W.tif ../../game/assets/map
# Which country lies upstream of which, for the data build.
$M $C/iso.shp -simplify dp interval=800 keep-shapes -o $C/upstream_countries.json format=geojson precision=0.001 force 2>/dev/null
$M $C/ne_10m_rivers_lake_centerlines/ne_10m_rivers_lake_centerlines.shp -filter '+scalerank<=8 && featurecla!="Canal"' -simplify dp interval=800 -o $C/upstream_rivers.json format=geojson precision=0.001 force 2>/dev/null
node rivers.js $C
node pack.js $C ../../game/data
