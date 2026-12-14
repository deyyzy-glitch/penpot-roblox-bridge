# Using Penpot Bridge 4.0

[Setup](../README.md) · [Feature reference](FEATURES.md) · [Troubleshooting](TROUBLESHOOTING.md)

## Install the GitHub Studio plugin

Download **PenpotRoblox.rbxmx** from the [same release as the helper](https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/tag/v4.0.0). In **Plugins → Plugins Folder**, replace the previous file with this one. Disable any duplicate Creator Store installation in **Manage Plugins** and restart Studio.

## Send a design

Select a board in Penpot. For an ordinary transfer, use **Prepare selection → Send to Studio**. If the design needs changes, use these controls before sending.

| In Penpot | What to do |
| --- | --- |
| Layers | Choose **Read layers** and search by name. Keep a label editable, render artwork as an image, or skip a layer. Prepare again after changing the selection or layer choices. |
| Images | Select a prepared surface, adjust how it scales or uses tint, then **Apply image settings**. Apply each pending edit before sending. |
| More options | Download a portable bundle to keep a copy, or send several selected boards for separate imports. |

## Choose a board in Studio

**Receive from Penpot** loads the last design sent. Use **Board inbox** to pick another board. The helper holds the latest revision of up to 20 boards within a combined 96 MB limit. Older entries can expire as the inbox fills. Restarting the helper clears it.

For a saved file, search **Find tools** for **Import saved design**. Choose a current-format archive in the helper, select a board, send it and receive it in Studio. If a complex layer looks wrong, prepare it in Penpot so the editor can render it. **Direct .penpot import** inside Studio is experimental.

## Review and import

1. Under **Destination**, keep StarterGui or select a suitable container in Explorer and choose **Use selection**.
2. Open **Import settings** for options such as responsive sizing. Try **Advanced rendering** options individually so you can compare their effects.
3. Choose **Review import**. Check proposed changes, protected properties and uploads. Use **Inspect & adjust** to review individual layers. If an object needs replacement, inspect it before granting approval.
4. Choose **Import design**. To reverse the changes, use Studio’s Undo.

## Check the result

Run **Verify** against the same design and destination. After a Studio restart, receive the design again. If there are multiple copies, select the imported container first.

For a board received through the inbox, use **Send findings to Penpot** while the same revision is available. In Penpot, refresh the inbox under **More options**. A new send replaces the previous revision.

Use **Tools → Compare PNGs** to check appearance. Capture both views at the same size, crop to the same bounds, then adjust the overlay. Small changes around letter edges can come from font smoothing.

## Reuse a Studio component

For a shop with repeated cards, select the title label inside a Studio card and use **Templates → Mark a template field** to mark it as **Title**. Repeat for **Price** and **Icon** if needed.

Select the whole card in Explorer, open **Templates → Map a component**, enter a key such as `ShopCard` and choose **Map selected component**. In Penpot, read the layers, choose **Reusable template** on the matching component and enter the same key. Prepare and send again. Review the result before replacing existing copies.

## Find a tool

Use **Find tools** to look up a page or a specific option. Search for *design values*, *meter* or *3D preview*. Open **Settings** at the bottom of the sidebar for the connection check, helper setup and downloads.
