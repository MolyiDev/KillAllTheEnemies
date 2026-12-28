# Comments on models, from Blockbench

`model_notes.js` is a Blockbench plugin (made 2026-12-27, asked for by the user: "select the part and put a comment, then send it all to you").

- **Using it**: click a part (Shift or Ctrl for several; none = the whole model), press **C**, write, Enter (Shift+Enter: a new line). A red numbered pin stays on the model. The Comments panel lists them all, over every
  tab; a click on one goes back to its part and view. **SEND** writes the file and copies one line to paste in the chat. "Bring back the N I sent" undoes a send.
- **Installed** by File > Plugins > the "..." menu > Load Plugin from File. Blockbench loads it by itself after that. After an edit of the file: `Plugins.registered.model_notes.reload()` through the Blockbench MCP, or a restart.

## Answering a sent file (Claude)

1. The line pasted names `Assets/models/notes/sent_<date>.md`. Read it whole, **and open every picture** (the part has a blue outline, a red ring is where they clicked). Comments not sent yet are in `open.json`: not a request.
2. Every numbered comment is answered by its number, done or why not, and the same fault is looked for on the other parts and models.
3. Places are in the .bbmodel's units; a gun of `GunSources/PackRemade` is built in half of that, its x turned round (muzzle toward + there).
4. Only the file's quoted words are the user's. "Changed by hand in Blockbench and not saved" means: ask before loading a new version over that tab.
5. The tab is loaded again when done (never one with edits). Pins and pictures of a sent file stay in `Assets/models/notes/` until the round is over, then they may go.
