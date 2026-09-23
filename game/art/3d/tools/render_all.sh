#!/bin/bash
# Contact sheets sized so every asset is inspectable, not just countable.
set -e
B=/Applications/Blender.app/Contents/MacOS/Blender
cd "$(dirname "$0")"
run() { $B -b --factory-startup --python preview_sheet.py -- "$@" 2>&1 | grep -E "SHEET_OK|Traceback|Error:"; }
run DR_Kit_Modules   sheet_modules_1.png  --cols 4 --res 1700x1250 --samples 44 --pad 1.1 --slice 0:12
run DR_Kit_Modules   sheet_modules_2.png  --cols 4 --res 1700x1250 --samples 44 --pad 1.1 --slice 12:22
run DR_Kit_Modules   sheet_modules_3.png  --cols 3 --res 1700x1150 --samples 44 --pad 1.1 --slice 22:29
run DR_Buildings     sheet_buildings.png  --cols 3 --res 1900x1300 --samples 52 --pad 2.0
run DR_Infra         sheet_infra_1.png    --cols 3 --res 1700x1250 --samples 44 --pad 1.0 --slice 0:9
run DR_Infra         sheet_infra_2.png    --cols 3 --res 1700x1250 --samples 44 --pad 1.0 --slice 9:17
run DR_Props         sheet_props_1.png    --cols 4 --res 1700x1250 --samples 44 --pad 0.7 --slice 0:12
run DR_Props         sheet_props_2.png    --cols 4 --res 1700x1250 --samples 44 --pad 0.7 --slice 12:24
run DR_Props         sheet_props_3.png    --cols 4 --res 1700x1250 --samples 44 --pad 0.7 --slice 24:34
run DR_Farm          sheet_farm_1.png     --cols 3 --res 1700x1250 --samples 44 --pad 1.0 --slice 0:9
run DR_Farm          sheet_farm_2.png     --cols 3 --res 1700x1250 --samples 44 --pad 1.0 --slice 9:17
run DR_Farm          sheet_tools.png      --cols 3 --res 1700x1200 --samples 44 --pad 0.7 --slice 17:26
run DR_Nature        sheet_nature_1.png   --cols 4 --res 1800x1300 --samples 44 --pad 1.2 --slice 0:12
run DR_Nature        sheet_nature_2.png   --cols 4 --res 1800x1250 --samples 44 --pad 1.0 --slice 12:22
run DR_Village       sheet_village.png    --cols 3 --res 1800x1250 --samples 52 --pad 1.4
echo ALL_SHEETS_DONE
