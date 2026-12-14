# Map locations

Every place on the map has a stable ID. Saves, jobs, offers, reputation scopes and messages refer to
places by ID, so **an ID never changes once it is on this list**. Titles, roles and buildings can
change. The places themselves live in `data/city/miami.tres`, written by `tools/miami_city.gd`. A
test checks that this list and the city data name the same places.

A place with nothing to do shows no pin: `JobBoard.pin()` returns -1 when no job or offer names it.
So placeholders below are buildings on the map with an ID, waiting for content. Working titles are
placeholders too; final names come with the character content and an originality check.

## Suggested reputation scopes

Locations that share selling reputation need a network ID. Suggested:

| Network | Members | Notes |
| --- | --- | --- |
| `stack_shack` | `stack_calle_ocho`, `stack_hialeah`, `stack_kendall`, `stack_homestead` | Burger chain; milkshakes and desserts once trusted |
| `scouts` | `scout_hq`, `scout_little_haiti`, `scout_kendall`, `scout_cutler_bay`, `scout_homestead` | Cookie scouts across the city |
| `hotel_group` | `hotel_mirage`, `deco_hotel`, `harbour_hotel` | Affiliated hotels; `boutique_hotel` stays independent |

Everything else is its own scope (use the place ID) unless the trade design says otherwise.
Legal ingredient suppliers need no selling reputation.

## Places

Role is a suggestion for the trade and content work, not a commitment.

| ID | Working title | District | Where | Status | Suggested role |
| --- | --- | --- | --- | --- | --- |
| `night_window` | Night Window | `little_havana` | Calle Ocho | live | First contact; recovery job |
| `tide_pier` | Tide Pier | `downtown` | Bay front pier | live | Pickup |
| `palm_arcade` | Palm Arcade | `downtown` | Flagler St | live | Buyer: arcade candy and popcorn |
| `halo_lobby` | Halo Lobby | `brickell` | Brickell tower | live | Buyer |
| `violet_yard` | Violet Yard | `wynwood` | Warehouse yard | live | Was a rival yard; needs a non-combat role |
| `lockup` | Lock-up | `wynwood` | Garage | live | Garage property |
| `safe_house` | Safe House | `allapattah` | House | live | Den |
| `stash_flat` | Stash Flat | `overtown` | Flat | live | Den |
| `marco_wharf` | Marco's Wharf | `dodge_island` | Port | live | Importer pickup |
| `warehouse` | Port Warehouse | `dodge_island` | Port | live | Den or storage |
| `sunset_motors` | Sunset Motors | `little_havana` | Car dealer | live | Vehicles |
| `body_shop` | Body Shop | `allapattah` | Repair shop | live | Garage; mechanic contact |
| `club_azul` | Club Azul | `south_beach` | Nightclub | live | Buyer |
| `hotel_mirage` | Hotel Mirage | `mid_beach` | Beach hotel | live | Buyer: hotel group |
| `lantern_steps` | Lantern Steps | `venetian_islands` | Landing | live | Drop |
| `starling_estate` | Starling Estate | `star_island` | Island mansion | live | Buyer: private parties |
| `dairy_farm` | Moo Meadow Dairy | `redland` | Farm road | placeholder | Legal supplier: milk, cream, butter |
| `egg_farm` | Edna's Egg Barn | `redland` | Farm road | placeholder | Legal supplier: eggs |
| `produce_stand` | Flora's Field Stand | `redland` | Krome Ave | placeholder | Legal supplier: fruit and flavourings |
| `flour_mill` | Fred's Flour & Grain | `hialeah` | Industrial | placeholder | Legal supplier: flour, baking staples |
| `nut_merchant` | Kernell Nut Co. | `doral` | Warehouses | placeholder | Legal supplier: nuts and seeds |
| `spice_merchant` | Vale Cocoa & Spice | `little_havana` | Shop | placeholder | Legal supplier: cocoa, vanilla |
| `cold_storage` | Chill Cold Storage | `doral` | Warehouses | placeholder | Legal: refrigeration, equipment, cold storage |
| `water_plant` | Fizz Spring Water | `hialeah` | Industrial | placeholder | Public: bottled water. Hidden: fizzy drinks buyer |
| `cocoplum_mansion` | Casa Cane | `coral_gables` | Waterfront, own dock | placeholder | Public: import and export. Hidden: sugar supplier |
| `inventor_workshop` | Bonbon Inventions | `design_district` | Workshop | placeholder | Public: inventor. Hidden: chocolatier |
| `office_block` | Boring & Associates | `downtown` | Office building | placeholder | Ordinary office. Never trades |
| `city_office` | Permits & Licensing | `downtown` | Civic building | placeholder | Ordinary civic office. Never trades |
| `used_car_lot` | Sid's Select Motors | `hialeah` | Used-car lot | placeholder | Vehicles: cars and vans |
| `truck_yard` | Doral Truck Yard | `doral` | Truck lot | placeholder | Vehicles: trucks |
| `boat_dealer` | Dockside Boats | `coconut_grove` | Marina | placeholder | Vehicles: boats, boat storage |
| `bait_shop` | Knotts Bait & Tackle | `cutler_bay` | Marina | placeholder | Waterfront contact; boat jobs |
| `stack_calle_ocho` | Stack Shack | `little_havana` | Calle Ocho | placeholder | Buyer: `stack_shack` |
| `stack_hialeah` | Stack Shack | `hialeah` | Main road | placeholder | Buyer: `stack_shack` |
| `stack_kendall` | Stack Shack | `kendall` | Main road | placeholder | Buyer: `stack_shack` |
| `stack_homestead` | Stack Shack | `homestead` | Main road | placeholder | Buyer: `stack_shack` |
| `scout_hq` | Biscuit Scouts Hall | `coral_gables` | Community hall | placeholder | Buyer: `scouts` |
| `scout_little_haiti` | Scout Hut | `little_haiti` | Community hall | placeholder | Buyer: `scouts` |
| `scout_kendall` | Scout Hut | `kendall` | Community hall | placeholder | Buyer: `scouts` |
| `scout_cutler_bay` | Scout Hut | `cutler_bay` | Community hall | placeholder | Buyer: `scouts` |
| `scout_homestead` | Scout Hut | `homestead` | Community hall | placeholder | Buyer: `scouts` |
| `deco_hotel` | Hotel Lumiere | `south_beach` | Ocean Dr | placeholder | Buyer: `hotel_group` |
| `harbour_hotel` | Harbour Grand | `downtown` | Bay front | placeholder | Buyer: `hotel_group` |
| `boutique_hotel` | Hotel Velvet | `north_beach` | Collins Ave | placeholder | Buyer: premium mixed orders |
| `beach_cafe` | Scoop Beach Cafe | `south_beach` | Beach | placeholder | Buyer: ice cream, syrups |
| `beach_kiosk` | Shores Kiosk | `key_biscayne` | Beach | placeholder | Buyer: small chilled orders |
| `chip_shop` | Chip's Takeaway | `allapattah` | Corner | placeholder | Buyer: milkshakes, desserts |
| `design_showroom` | Crumb Bakery Equipment | `design_district` | Showroom | placeholder | Buyer: cookies, dough, caramel |
| `tea_room` | Scone & Co. Tea Room | `coral_gables` | Shopping street | placeholder | Buyer: pastries, cakes, preserves |
| `event_planner` | Gala Events | `brickell` | Office | placeholder | Buyer: large assorted orders |
| `cinema` | Reels Cinema 8 | `kendall` | Mall | placeholder | Buyer: drinks, candy, popcorn |
| `juice_bar` | Citrus Juice Bar | `wynwood` | Street | placeholder | Buyer: syrups, flavoured drinks |
| `catering_wholesale` | Glaze Catering Supply | `doral` | Warehouses | placeholder | Buyer: doughnuts, fillings |
| `grocery_depot` | Tin Grocery Depot | `hialeah` | Industrial | placeholder | Legal groceries; bulk sweets later |
| `brunch_diner` | Captain Brunch | `coconut_grove` | Village street | placeholder | Buyer: syrups, toppings, bakes |
| `bookshop` | Turner Books | `coconut_grove` | Village street | placeholder | Flavour visit. Never trades |
| `wynwood_loft` | Wynwood Loft | `wynwood` | Loft building | placeholder | Den |
| `hialeah_unit` | Hialeah Unit | `hialeah` | Industrial | placeholder | Den |
| `kendall_unit` | Kendall Garage | `kendall` | Garage | placeholder | Den or garage |
| `farm_barn` | Redland Barn | `redland` | Farm | placeholder | Den with space |
| `doral_warehouse` | Doral Warehouse | `doral` | Warehouses | placeholder | Storage |
| `brickell_club` | Club Orbit | `brickell` | Nightclub | placeholder | A club to own: sell straight for cash |
| `stiltsville` | Stiltsville | `stiltsville` | Houses on stilts in the bay | placeholder | Boat only: drop or pickup |
| `elliott_key` | Elliott Key Dock | `elliott_key` | Island dock | placeholder | Boat only: pickup |

## Districts

Districts are named areas on the map with their own street pattern. IDs are stable too.

Existing: `little_haiti`, `upper_east_side`, `design_district`, `airport`, `allapattah`, `wynwood`,
`edgewater`, `overtown`, `downtown`, `little_havana`, `brickell`, `coral_gables`, `coconut_grove`,
`north_beach`, `mid_beach`, `south_beach`, `watson_island`, `venetian_islands`, `palm_hibiscus`,
`star_island`, `dodge_island`, `sunset_islands`, `north_bay_village`, `fisher_island`,
`virginia_key`, `key_biscayne`.

New: `hialeah`, `doral`, `westchester`, `kendall`, `pinecrest`, `cutler_bay`, `redland`, `homestead`,
`elliott_key`, `stiltsville`, and scenery around the edges with no places: `medley`, `everglades`,
`miami_shores`, `north_miami`, `surfside`, `sunny_isles`.
