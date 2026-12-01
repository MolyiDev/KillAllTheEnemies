"""A UI render framed as the user's phone draws it, to judge a change at phone size (UI.md, "Phones").

    python3 tools/uimatt/phone_frame.py OUT HUD.png [SCREEN.png] [--stick] [--samm REF.jpeg]

The phone is the user's Android, 880 x 394 points: the screens and both HUDs scale by its height (394 / 1080), so in
design px it is 2411 x 1080, Roblox's top bar is 159 tall and its buttons end 647 in. Render at that size:
  HUD.png    tools/uimatt/LobbyHud.story.luau at --viewport 2411x1080 with {"Touch":true,"Phone":true} (add
             "Covered":true with a screen over it, "Moment":"Dock" on the weapons and classes pages), or the match
             HUD (Hud.story.luau, {"Touch":true}); --background transparent when a screen goes under it.
  SCREEN.png a lobby screen's story at --viewport 2411x1080 --topbar-inset 159, so panelTop and pageSpread see the
             phone's bar and width (a 1920 render is centred on the canvas).
The output is 1600 x 717, the size of the user's screenshots in ui/ and ui/SAMM/: Roblox's buttons outlined, with
--stick the thumbstick and jump button, with --samm the reference screenshot under it.
"""
import sys

from PIL import Image, ImageDraw

PHONE = (2411, 1080)
SHOT = (1600, 717)
WHITE = (255, 255, 255)


def main():
    args = sys.argv[1:]
    out, hud = args[0], args[1]
    screen = args[2] if len(args) > 2 and not args[2].startswith("--") else None
    ref = args[args.index("--samm") + 1] if "--samm" in args else None

    canvas = Image.new("RGBA", PHONE, (40, 40, 60, 255))
    if screen:
        page = Image.open(screen).convert("RGBA")
        canvas.alpha_composite(page, ((PHONE[0] - page.width) // 2, 0))
    over = Image.open(hud).convert("RGBA")
    if over.size != PHONE:
        over = over.resize(PHONE)
    canvas.alpha_composite(over)

    shot = canvas.convert("RGB").resize(SHOT, Image.LANCZOS)
    draw = ImageDraw.Draw(shot)
    # Roblox's buttons on the phone, measured off the user's screenshots.
    draw.rounded_rectangle((73, 22, 155, 104), radius=40, outline=WHITE, width=3)
    draw.rounded_rectangle((172, 22, 430, 104), radius=40, outline=WHITE, width=3)
    if "--stick" in args:
        draw.ellipse((98, 543, 235, 680), outline=WHITE, width=3)
        draw.ellipse((1380, 553, 1508, 680), outline=WHITE, width=3)
    if ref:
        sheet = Image.new("RGB", (SHOT[0], SHOT[1] * 2 + 10), "white")
        sheet.paste(shot, (0, 0))
        sheet.paste(Image.open(ref).convert("RGB"), (0, SHOT[1] + 10))
        shot = sheet
    shot.save(out)


main()
