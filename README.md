# Penpot Bridge

Turn a Penpot board into editable Roblox UI. Review what will change, import it into Studio, then send the same board again when the design changes.

**Version 4.0** · [Windows helper](https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/download/v4.0.0/PenpotBridge-Windows-x64.zip) · [Studio plugin](https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/download/v4.0.0/PenpotRoblox.rbxmx) · [What’s new](https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/tag/v4.0.0)

## Set up once

Use Penpot and Studio on the same computer. The Windows x64 download includes everything the helper needs. You can also [run the helper from source](https://github.com/deyyzy-glitch/penpot-roblox-bridge/blob/v4.0.0/docs/DEVELOPMENT.md#run-from-source).

1. **Start the helper.** Extract the entire ZIP and run `Start-Penpot-Bridge.cmd`. Keep its window open. When [Connection setup](http://127.0.0.1:43129/setup) shows that the helper is running, you can close the browser tab.
2. **Install the Studio plugin.** Open **Plugins → Plugins Folder**, copy in `PenpotRoblox.rbxmx`, then restart Studio. If Studio asks to contact `127.0.0.1`, allow it. That address points to your computer.
3. **Install the Penpot plugin.** Open Plugin Manager in a Penpot file, paste the address below, choose **Install**, then open **Penpot to Roblox**.

```text
http://127.0.0.1:43129/manifest.json
```

**Updating from 3.0?** Save any designs you need from the current session. Close the old helper, extract 4.0 into a fresh folder and start it. Replace the local Studio plugin, disable any duplicate copy in **Manage Plugins**, then restart Studio and reopen the Penpot plugin.

## Try your first import

Start with a small board containing a rectangle and a text label. You can try the whole workflow without an upload key.

1. In **Penpot**, select the board and choose **Prepare selection → Send to Studio**.
2. In **Studio**, open **Plugins → Penpot Bridge → Import** and click **Receive from Penpot**. Your board’s name should appear in the Design card.
3. Leave **Destination** at **StarterGui** for this example. Choose **Review import**, check the layer and image counts, then click **Import design**.
4. Open **Verify** and run verification. Check the result in Explorer and try resizing the UI. Verification can flag missing objects and layout problems, but you’ll still want to compare the appearance.

### Update the same design

Change the label in Penpot, then prepare and send the board again. Receive it in Studio and review it in the **same destination**. Bridge matches layers by their IDs, so renaming a layer keeps its identity. Deleting and redrawing it creates a new one.

Local edits are protected by default. **Use design values** lets Penpot overwrite unlocked changes. Check any proposed replacements before approving them. You can undo an import in Studio as one operation.

## Common tasks

| I want to… | Where to go |
| --- | --- |
| Pick a different board I sent | **Import → Board inbox**. The helper keeps the latest send for each board until it closes or the inbox fills. |
| Import a saved `.penpot` file | Open [Design tools](http://127.0.0.1:43129/tools), choose the file and a board, then **Send to Studio**. Receive it as usual. |
| Save a copy for later | In Penpot, use **More options → Download portable bundle**. In Studio, search for **Open JSON bundle**. |
| Use an existing Studio component | Open **Templates → Map a component**. [Learn how to match the template key](docs/UI-GUIDE.md#reuse-a-studio-component). |
| Find a setting | Click **Find tools** and type a few words, such as `design values`. Selecting a result takes you to the option. |
| Compare the finished UI | Use **Tools → Compare PNGs** with matching crops of the design and the Studio result. |

## When do I need an upload key?

Native UI transfers work without a key. Photos, icons and some effects or fonts may need images. **Review** shows when new uploads are needed.

Open [Connection setup](http://127.0.0.1:43129/setup) and enter a Roblox Open Cloud key with **Assets Read and Write** access for the intended creator. On Windows, **Remember on this PC** keeps it between sessions. Choose **Forget upload key** to remove the saved copy. Keep keys out of game scripts and screenshots.

Your published game runs without the helper or the key.

## Troubleshooting

| What you see | What to try |
| --- | --- |
| Helper disconnected | Start the helper, open [Connection setup](http://127.0.0.1:43129/setup), then use **Settings → Check local connection** in Studio. |
| Review import is greyed out | **Prepare selection** builds the design. Click **Send to Studio** in Penpot, then **Receive from Penpot** in Studio. |
| The old interface still opens | Check **Manage Plugins** and **Plugins Folder** for a second copy. Leave one enabled and restart Studio. |
| Every layer appears as new | Check the Penpot file, original board and Studio destination before importing. A duplicate board has different IDs. |
| Text wraps differently | Check the font and weight in **Layers**, then compare at the same width. For exact lettering, use **Image** on that layer. |

[More troubleshooting](docs/TROUBLESHOOTING.md) · [Interface guide](docs/UI-GUIDE.md) · [Feature reference](docs/FEATURES.md) · [Report an issue](https://github.com/deyyzy-glitch/penpot-roblox-bridge/issues)

Free and open source under the [MIT license](LICENSE).

[Third-party notices](THIRD-PARTY-NOTICES.md) · [Research credits](docs/RESEARCH-CREDITS.md)
