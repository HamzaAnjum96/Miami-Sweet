# Miami Sweet phone icons

Original standalone SVG assets. Open `preview.html` from this folder to compare full size, 24 px, and grayscale against a dark interface. No game screens or routes import this pack yet, so the folder has a `.gdignore` and Godot leaves it out of the build. Delete that file when a screen starts using the icons.

| Use | Files | Native size |
| --- | --- | --- |
| Phone launcher | `maps.svg`, `messages.svg`, `real-estate.svg`, `settings.svg`, `stash.svg` | 64 × 64 |
| Inventory | `sugar-baggie.svg`, `sugar-brick.svg` | 24 × 24 |

Use the stock icons on transparent inventory slots; quantities, reserved status, focus and hit targets belong to the surrounding UI. Keep a visible label below each launcher tile. If paired with that label in HTML, use an empty image alt to avoid an announcement twice. Use SVG files as images or textures rather than inlining them; repeated inline IDs can interfere with local titles and gradients.
