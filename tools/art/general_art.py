"""Generals (M16g, redrawn in M18h): the mounted commander for the battlefield (40×51) and the
general on foot for the spar mini game (32×36), OFFICER_FRAMES frames per state, by tier
(OFFICER_TIERS: 1–2★ leather, 3–4★ iron lamellar, 5–6★ gilded) and worn weapon
(GENERAL_WEAPONS). Called by generate.py.

Layers like every officer (battle_art.split_layers): clothes, saddle cloth and cape in the side's
color, hair and plume/ribbon in the officer's colors. Men wear a helmet (clean-shaven); women go
without the full helmet: a fringe and a long ponytail under a headband (1–2★), a phoenix hairpin
(3–4★) or a gold phoenix crown with two pheasant feathers (5–6★).
"""

from battle_art import (ACCENT, ACCENT_DARK, C, GENERAL_WEAPONS, HAIR, HAIR_DARK, OFFICER_FRAMES, OFFICER_TIERS, STATES,
                        TEAM, TEAM_DARK, TEAM_LIGHT, general_weapon, guandao_turned, save_sheet, sheet,
                        split_layers)
from foot_art import foot_canvas
from pixel import Canvas, RoomyCanvas, hex_color

MOUNTED = 40
# Room around the 40×40 and 32×36 drawings for feathers and swung weapons (RoomyCanvas);
# GameArt.MOUNTED_ROOM / FOOT_ROOM.
MOUNTED_ROOM = (10, 13)
FOOT_ROOM = (12, 10)
# GameArt.GENERAL_STATES: a duel's own poses (M30e). The last row is the horse running off without
# its rider for the mounted sheet, and the beaten general on one knee for the one on foot.
GENERAL_STATES = STATES + ["guard", "last"]
LIPS = hex_color("c8503c")
# The column of each weapon's shaft (general_weapon), where the hand closes.
SHAFT = {"": 2, "dao": 1, "thuong": 2, "kiem": 2, "kich": 2, "chuy": 3}


def line(c: Canvas, x0: int, y0: int, x1: int, y1: int, color, width: int = 1) -> None:
    """A straight line (Bresenham), `width` pixels wide to the right."""
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        for w in range(width):
            c.px(x0 + w, y0, color)
        if x0 == x1 and y0 == y1:
            return
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


# --- Head ---------------------------------------------------------------------------------

def head(c: Canvas, hx: int, hy: int, female: bool, tier: int, frame: int, wind: int = 0) -> None:
    """The face (5×5, facing right) with its top-left at (hx, hy), and the headgear and hair.
    `wind` pushes hair, plumes and feathers back (riding)."""
    sway = (0, 1, 1, 0)[frame]
    if female:
        _ponytail(c, hx, hy, sway, wind)
    c.rect(hx, hy, 5, 5, C["skin"])
    c.vline(hx, hy, hy + 4, C["skin_dark"])  # the far cheek in shade
    c.px(hx + 3, hy + 1, HAIR_DARK)  # brow
    c.px(hx + 3, hy + 2, C["eye"])
    c.px(hx + 4, hy + 3, C["skin_dark"])  # nose
    if female:
        c.px(hx + 4, hy + 4, LIPS)
        c.px(hx + 2, hy + 2, C["eye"] if tier == 3 else C["skin"])  # lashes on the gold tier only
        _female_headgear(c, hx, hy, tier, frame, wind)
    else:
        _helmet(c, hx, hy, tier, frame, wind)


def _ponytail(c: Canvas, hx: int, hy: int, sway: int, wind: int) -> None:
    """Long hair tied high at the back of the head, falling down the back (behind the face)."""
    c.rect(hx - 1, hy - 1, 3, 5, HAIR)
    for i in range(9):
        x = hx - 1 - (i * (2 + wind)) // 4 - (sway if i > 4 else 0)
        y = hy + i
        c.hline(x - 1, x, y, HAIR if i < 5 else HAIR_DARK)


def _helmet(c: Canvas, hx: int, hy: int, tier: int, frame: int, wind: int) -> None:
    flutter = (0, 0, 1, 1)[frame]
    if tier == 1:  # an iron cap over a cloth hood, a short plume
        c.hline(hx, hx + 4, hy - 1, C["iron"])
        c.hline(hx + 1, hx + 3, hy - 2, C["iron"])
        c.px(hx + 2, hy - 2, C["iron_light"])
        c.vline(hx - 1, hy, hy + 2, TEAM_DARK)  # hood at the nape
        c.px(hx + 2, hy - 3, ACCENT)
        c.px(hx + 1 - wind, hy - 4, ACCENT)
        c.px(hx - wind - flutter, hy - 4, ACCENT_DARK)
    elif tier == 2:  # an iron helmet with a brim, a neck guard, a red tassel and a long plume
        c.hline(hx - 1, hx + 5, hy - 1, C["iron_dark"])  # brim
        c.hline(hx, hx + 4, hy - 2, C["iron"])
        c.hline(hx + 1, hx + 3, hy - 3, C["iron"])
        c.px(hx + 3, hy - 2, C["iron_light"])
        c.px(hx + 2, hy - 3, C["iron_light"])
        c.rect(hx - 1, hy, 2, 4, C["iron_dark"])  # neck guard
        c.px(hx - 1, hy + 1, C["iron"])
        c.px(hx + 2, hy - 4, C["tassel"])
        c.px(hx + 2, hy - 5, C["tassel"])
        plume = ((hx + 1, hy - 5), (hx, hy - 6), (hx - 1, hy - 6), (hx - 2, hy - 6 + flutter),
                 (hx - 3, hy - 5 + flutter))
        for i, (x, y) in enumerate(plume):
            c.px(x - (wind * i) // 3, y, ACCENT if i < 3 else ACCENT_DARK)
            c.px(x - (wind * i) // 3, y + 1, ACCENT_DARK)
    else:  # a gold helmet with a red tassel, cheek guards and two long pheasant feathers
        c.hline(hx - 1, hx + 5, hy - 1, C["gold_dark"])
        c.hline(hx, hx + 4, hy - 2, C["gold"])
        c.hline(hx + 1, hx + 3, hy - 3, C["gold"])
        c.px(hx + 3, hy - 2, C["gold_light"])
        c.px(hx + 2, hy - 3, C["gold_light"])
        c.px(hx + 4, hy - 2, C["lacquer"])  # a red jewel on the brow
        c.rect(hx - 1, hy, 2, 4, C["gold_dark"])
        c.px(hx - 1, hy + 1, C["gold"])
        c.px(hx + 2, hy - 4, C["tassel"])
        _pheasant_feathers(c, hx + 2, hy - 4, frame, wind, 9)


def _pheasant_feathers(c: Canvas, x0: int, y0: int, frame: int, wind: int, length: int) -> None:
    """Two long feathers rising from (x0, y0) and arcing back, swaying at the tips."""
    flutter = (0, 0, 1, 1)[frame]
    for feather in (0, 1):
        for i in range(length):
            x = x0 - feather - (i * (3 + wind)) // 4
            y = y0 - 1 - (i * 2) // 3 + (i * i) // (2 * length) + feather + (flutter if i > length - 3 else 0)
            c.px(x, y, ACCENT if (i + feather) % 3 else ACCENT_DARK)


def _female_headgear(c: Canvas, hx: int, hy: int, tier: int, frame: int, wind: int) -> None:
    c.hline(hx, hx + 4, hy - 1, HAIR)  # fringe
    c.hline(hx + 1, hx + 3, hy - 2, HAIR)
    c.px(hx + 4, hy, HAIR_DARK)
    c.px(hx, hy, HAIR)
    if tier == 1:  # a headband whose ribbons trail behind
        c.hline(hx, hx + 4, hy - 1, ACCENT)
        flutter = (0, 1, 1, 0)[frame]
        c.px(hx - 1, hy - 1, ACCENT)
        c.px(hx - 2 - wind, hy - 1 + flutter, ACCENT_DARK)
        c.px(hx - 3 - wind, hy + flutter, ACCENT_DARK)
    elif tier == 2:  # an iron brow guard and a phoenix hairpin with a hanging tassel
        c.hline(hx, hx + 4, hy - 1, C["iron"])
        c.px(hx + 3, hy - 1, C["iron_light"])
        c.hline(hx - 1, hx + 1, hy - 3, C["gold"])  # hairpin through the knot
        c.px(hx - 2, hy - 4, C["gold_light"])
        c.px(hx - 2, hy - 2, ACCENT)
        c.px(hx - 2, hy - 1 + frame % 2, ACCENT_DARK)
    else:  # a gold phoenix crown with two pheasant feathers
        c.hline(hx, hx + 4, hy - 2, C["gold"])
        c.hline(hx + 1, hx + 3, hy - 3, C["gold"])
        for x in (hx + 1, hx + 3):
            c.px(x, hy - 4, C["gold_light"])  # the crown's points
        c.px(hx + 2, hy - 2, C["lacquer"])
        c.px(hx + 5, hy, ACCENT)  # beads hanging by the temple
        c.px(hx + 5, hy + 1 + frame % 2, ACCENT_DARK)
        _pheasant_feathers(c, hx + 2, hy - 4, frame, wind, 7)


# --- Body ---------------------------------------------------------------------------------

def torso(c: Canvas, x0: int, top: int, female: bool, tier: int) -> None:
    """The armored body, shoulders at `top`, 6 wide (5 for women) from `x0`, 8 tall, the belt at
    top + 6; the tier's armor over a tunic in the side's color."""
    w = 5 if female else 6
    x1 = x0 + w - 1
    c.rect(x0, top, w, 8, TEAM)
    c.vline(x0, top, top + 7, TEAM_DARK)
    c.vline(x1 - 1, top + 1, top + 4, TEAM_LIGHT)
    belt = C["belt"] if tier == 1 else (C["iron_dark"] if tier == 2 else C["gold_dark"])
    c.hline(x0, x1, top + 6, belt)
    c.px(x1 - 1, top + 6, C["gold"])  # buckle
    if tier == 1:  # leather: a jerkin over the tunic, a strap and a small pauldron
        for y in range(top + 1, top + 6):
            c.hline(x0 + 1, x1 - 2, y, C["quiver"])
        for i in range(5):
            c.px(x1 - 1 - i, top + 1 + i, C["belt"])
        c.hline(x0 - 1, x0 + 1, top, C["quiver"])
    elif tier == 2:  # iron lamellar rows, round pauldrons and a mirror plate
        for y in range(top + 1, top + 6):
            for x in range(x0 + 1, x1):
                c.px(x, y, C["iron"] if (x + y) % 2 else C["iron_dark"])
        c.px(x1 - 2, top + 2, C["steel"])
        c.px(x1 - 2, top + 3, C["iron_light"])
        c.hline(x0 - 1, x0 + 2, top, C["iron"])
        c.hline(x0 - 1, x0 + 1, top + 1, C["iron_dark"])
        c.hline(x1 - 1, x1 + 1, top, C["iron"])
    else:  # gilded scale armor, lion-head pauldrons and a round mirror on the chest
        for y in range(top + 1, top + 6):
            for x in range(x0 + 1, x1):
                c.px(x, y, C["gold"] if (x + y) % 2 else C["gold_dark"])
        c.rect(x1 - 3, top + 2, 2, 2, C["steel"])
        c.px(x1 - 2, top + 2, C["steel_edge"])
        c.hline(x0 - 2, x0 + 2, top, C["gold"])
        c.hline(x0 - 1, x0 + 1, top + 1, C["gold_dark"])
        c.px(x0, top, C["gold_light"])
        c.hline(x1 - 1, x1 + 1, top, C["gold"])
        c.px(x1 + 1, top + 1, C["gold_dark"])


def cape(c: Canvas, x: int, top: int, length: int, frame: int, wind: int, tier: int) -> None:
    """A cape from the shoulders at (x, top) trailing back (left) and down."""
    sway = (0, 1, 2, 1)[frame]
    for i in range(length):
        back = (i * (1 + wind)) // 3 + (sway * i) // max(4, length)
        width = 2 + i // 3
        c.hline(x - back - width, x - back, top + i, TEAM_DARK)
        c.px(x - back - width, top + i, TEAM)
    if tier == 3:  # a gold hem at the end
        i = length - 1
        back = (i * (1 + wind)) // 3 + (sway * i) // max(4, length)
        c.hline(x - back - 2 - i // 3, x - back, top + i, C["gold"])


def arm_and_weapon(c: Canvas, shoulder: tuple, hand: tuple, weapon_type: str, frame: int, turned: bool,
                   sleeve) -> None:
    """The weapon arm from the shoulder to the hand, the weapon held at the hand (upright, or
    turned to point forward)."""
    weapon, grip = general_weapon(weapon_type, frame % 2)
    hx, hy = hand
    if turned:
        weapon = guandao_turned(weapon)
        # Turned right: the shaft lies along a row, the grip column becomes the hand's x.
        c.paste(weapon, hx - (weapon.width - 1 - grip), hy - SHAFT[weapon_type])
    else:
        c.paste(weapon, hx - SHAFT[weapon_type], hy - grip)
    line(c, shoulder[0], shoulder[1], hx, hy, sleeve, 2)
    c.rect(hx, hy, 2, 2, C["skin"])
    c.px(hx, hy + 1, C["skin_dark"])


def weapon_pose(state: str, frame: int, x0: int, top: int, hands: tuple) -> tuple:
    """(hand, turned, behind) for the pose: `hands` holds the four attack hands (wind-up behind
    the head, raised overhead, swung forward, follow-through low), the cheering hand and the
    resting hand."""
    if state == "attack":
        return hands[frame], frame >= 2, frame == 0
    if state == "guard":  # the weapon held across, before the face
        return (x0 + 5, top - 3 + frame % 2), True, False
    return (hands[4] if state == "cheer" else hands[5]), False, False


def sleeve_color(tier: int):
    return TEAM_LIGHT if tier == 1 else (C["iron"] if tier == 2 else C["gold"])


# --- Mounted ------------------------------------------------------------------------------

# Legs per gallop frame: (top x, knee x, hoof x, hoof y) for far hind, near hind, far fore, near fore.
GALLOP = (
    ((12, 9, 6, 36), (14, 11, 8, 37), (26, 30, 33, 35), (28, 32, 35, 36)),   # stretched out
    ((12, 12, 11, 38), (14, 14, 14, 38), (26, 29, 30, 37), (28, 28, 27, 38)),  # landing
    ((12, 15, 17, 37), (14, 17, 19, 36), (26, 24, 22, 37), (28, 25, 24, 36)),  # gathered under
    ((12, 11, 9, 38), (14, 13, 12, 38), (26, 27, 28, 38), (28, 30, 31, 37)),   # pushing off
)
STAND_LEGS = ((12, 11, 12, 38), (15, 14, 15, 38), (25, 25, 25, 38), (28, 28, 28, 38))
WALK_LEGS = (
    ((12, 11, 11, 38), (15, 15, 17, 37), (25, 25, 24, 38), (28, 29, 30, 37)),
    ((12, 11, 12, 38), (15, 14, 15, 38), (25, 25, 25, 38), (28, 28, 28, 38)),
    ((12, 12, 14, 37), (15, 14, 14, 38), (25, 26, 27, 37), (28, 28, 27, 38)),
    ((12, 11, 12, 38), (15, 14, 15, 38), (25, 25, 25, 38), (28, 28, 28, 38)),
)


def horse(c: Canvas, legs: tuple, bob: int, frame: int, galloping: bool, tier: int, nod: int) -> None:
    """A horse facing right: rounded rump and chest, a thick arched neck, a long head with a
    muzzle, a flowing mane and tail; legs with knees and dark hooves."""
    body, dark, mane = C["horse"], C["horse_dark"], C["mane"]
    # Tail, streaming back when galloping.
    lift = (0, 1, 2, 1)[frame] if galloping else (0, 0, 1, 0)[frame]
    for i in range(9):
        x = 9 - i // 2 - (i * (2 if galloping else 0)) // 4
        y = 22 + bob + (i * (2 if galloping else 4)) // 4 - (lift if i > 4 else 0)
        c.hline(x - 1, x, y, mane)
    # Far legs first (darker), then the body over their tops, then the near legs.
    for i in (0, 2):
        _leg(c, legs[i], bob, dark, galloping)
    c.ellipse(13.0, 25.0 + bob, 5.0, 4.6, body)  # rump
    c.ellipse(20.0, 25.5 + bob, 8.0, 4.0, body)  # barrel
    c.ellipse(26.5, 24.5 + bob, 4.2, 4.4, body)  # chest
    for x in range(12, 28):  # belly shadow
        c.px(x, 29 + bob, dark)
    # Neck rising forward, the head angled down.
    neck = ((21, 24, 30), (20, 25, 30), (19, 25, 31), (18, 26, 31), (17, 26, 31), (16, 27, 32), (15, 27, 32),
            (14, 28, 32), (13, 28, 32))
    for y, x0, x1 in neck:
        c.hline(x0, x1, y + bob, body)
    n = nod + bob
    # The head: a broad forehead and cheek tapering down to a rounded muzzle.
    for y, x0, x1 in ((11, 28, 31), (12, 28, 33), (13, 29, 34), (14, 29, 35), (15, 31, 36), (16, 32, 36),
                      (17, 33, 35)):
        c.hline(x0, x1, y + n, body)
    c.hline(29, 31, 15 + n, dark)  # under the cheek
    c.hline(34, 36, 16 + n, dark)  # muzzle
    c.hline(33, 35, 17 + n, dark)
    c.px(35, 15 + n, C["eye"])  # nostril
    c.px(31, 12 + n, C["eye"])
    c.px(32, 12 + n, C["feather"])  # a glint in the eye
    c.px(28, 10 + n, body)  # ears
    c.px(29, 9 + n, body)
    c.px(29, 10 + n, dark)
    c.px(31, 10 + n, body)
    c.px(31, 9 + n, dark)
    # Mane along the crest of the neck, and the forelock.
    for y in range(11, 21):
        x = 28 - (y - 11) // 2
        c.hline(x - 1, x, y + (bob if y > 12 else n), mane)
    c.px(30, 11 + n, mane)
    # Bridle and reins.
    c.hline(30, 34, 14 + n, C["belt"])
    c.vline(30, 11 + n, 13 + n, C["belt"])
    if tier >= 2:  # chamfron down the face
        armor = C["iron"] if tier == 2 else C["gold"]
        for y, x0, x1 in ((11, 30, 31), (12, 32, 33), (13, 33, 34)):
            c.hline(x0, x1, y + n, armor)
        c.px(31, 11 + n, C["iron_light"] if tier == 2 else C["gold_light"])
        c.px(30, 10 + n, C["tassel"])
        c.px(29, 11 + n + frame % 2, C["tassel"])
    for i in (1, 3):
        _leg(c, legs[i], bob, body, galloping)


def _leg(c: Canvas, leg: tuple, bob: int, color, galloping: bool) -> None:
    top, knee, hoof, hoof_y = leg
    y0, yk = 27 + bob, 33
    line(c, top, y0, knee, yk, color, 2)
    line(c, knee, yk, hoof, hoof_y - 1, color, 2)
    c.hline(hoof, hoof + 1, hoof_y, C["boot"])
    if not galloping:
        c.px(knee + 1, yk, C["horse_dark"])  # knee joint


def barding(c: Canvas, bob: int, tier: int) -> None:
    """The saddle cloth in the side's color; scaled barding with a hem for higher tiers."""
    y = 20 + bob
    if tier == 1:
        for row in range(6):
            c.hline(16 - row // 3, 23 + row // 3, y + row, TEAM)
        c.hline(16, 23, y, TEAM_LIGHT)
        c.hline(15, 24, y + 5, TEAM_DARK)
    else:
        for row in range(8):
            c.hline(12 + max(0, 2 - row), 27 - max(0, 2 - row) // 2, y + row, TEAM)
        for row in (2, 4, 6):
            for x in range(13 + row % 4 // 2, 27, 2):
                c.px(x, y + row, TEAM_DARK)
        c.hline(14, 26, y, TEAM_LIGHT)
        c.hline(12, 27, y + 7, C["gold"] if tier == 3 else C["steel_dark"])
        for x in (13, 18, 23):
            c.px(x, y + 8, C["tassel"])
            if tier == 3:
                c.px(x + 2, y + 8, C["gold"])
    c.rect(17, y - 1, 6, 2, C["lacquer"] if tier == 3 else C["belt"])  # saddle
    c.px(17, y - 2, C["lacquer"] if tier == 3 else C["belt"])


def general_frame(state: str, frame: int, female: bool = False, weapon_type: str = "", tier: int = 3) -> tuple:
    """The mounted commander (40×51), frame 0..OFFICER_FRAMES-1."""
    c = RoomyCanvas(MOUNTED, MOUNTED, *MOUNTED_ROOM)
    galloping = state in ("walk", "last")
    if galloping:
        legs, bob = GALLOP[frame], (0, 1, 0, -1)[frame]
    elif state == "attack":
        legs, bob = WALK_LEGS[frame], (0, 0, 1, 0)[frame]
    elif state == "cheer":
        legs, bob = STAND_LEGS, 0
    else:
        legs, bob = STAND_LEGS, 0
    nod = 1 if state == "stand" and frame == 2 else 0
    wind = 2 if galloping else 0
    rider_bob = bob + ((0, 1, 1, 0)[frame] if state == "cheer" else 0) * -1
    top = 11 + rider_bob  # the rider's shoulders
    if tier >= 2 and state != "last":
        cape(c, 18, top, 10 if tier == 3 else 7, frame, wind + (1 if state == "attack" else 0), tier)
    horse(c, legs, bob, frame, galloping, tier, nod)
    barding(c, bob, tier)
    if state == "last":
        return split_layers(c.framed())
    # The rider: the near leg down the horse's side into the stirrup, the body, the head.
    leg_color = TEAM_DARK
    line(c, 21, 19 + bob, 23, 22 + bob, leg_color, 2)
    line(c, 23, 22 + bob, 22, 25 + bob, leg_color, 2)
    c.hline(22, 24, 26 + bob, C["boot"])
    c.px(22, 25 + bob, C["boot"])
    x0 = 18 if not female else 19
    hand, turned, behind = weapon_pose(state, frame, x0, top, ((x0 - 2, top - 3), (x0 + 5, top - 5), (x0 + 8, top + 3),
                                                              (x0 + 8, top + 6), (x0 + 6, top - 5), (x0 + 7, top + 3)))
    shoulder = (x0 + 4, top + 1)
    sleeve = sleeve_color(tier)
    if behind:  # the wind-up: the weapon raised behind the head
        arm_and_weapon(c, shoulder, hand, weapon_type, frame, turned, sleeve)
    torso(c, x0, top, female, tier)
    c.hline(x0, x0 + (4 if female else 5), top + 7, TEAM_DARK)  # coat tails over the saddle
    head(c, x0, top - 6, female, tier, frame, wind)
    c.rect(x0 + 1, top - 1, 3, 1, C["skin_dark"])  # neck
    # Reins from the body to the bridle.
    line(c, x0 + 6, top + 5, 31, 14 + bob + nod, C["belt"])
    if not behind:
        arm_and_weapon(c, shoulder, hand, weapon_type, frame, turned, sleeve)
    return split_layers(c.framed())


# --- On foot ------------------------------------------------------------------------------

STRIDE = ((0, 0), (-2, 2), (0, 0), (2, -2))


def general_foot_frame(state: str, frame: int, female: bool = False, weapon_type: str = "", tier: int = 3) -> tuple:
    """A general on foot (32×36) for the spar mini game: the mounted commander's armor, head and
    weapon, with a skirt of armor plates and boots."""
    if state == "last":
        return _kneeling(frame, female, weapon_type, tier)
    if state == "fall":
        return _lying(female, weapon_type, tier)
    c = foot_canvas()
    lift = (0, 1, 1, 0)[frame] if state in ("walk", "cheer") else 0
    top = 15 - lift
    x0 = 12 if not female else 13
    if tier >= 2:
        cape(c, x0 + 1, top, 15 if tier == 3 else 11, frame, 0, tier)
    # Legs and boots.
    back, front = STRIDE[frame] if state == "walk" else (0, 0)
    if state == "attack":
        back, front = ((0, 0), (-1, 1), (-2, 3), (-1, 2))[frame]
    elif state == "guard":
        back, front = -2, 2
    for x, color in ((13 + back, C["pants"]), (16 + front, C["pants"])):
        c.rect(x, 26 - lift, 2, 7 + lift, color)
        c.rect(x, 32, 2, 3, C["boot"])
        c.px(x + 2, 34, C["boot"])
    # Armor skirt: plates in the tier's metal over the side's color; longer and split for women.
    for row in range(5):
        c.hline(x0 - 1 - row // 3, x0 + (5 if female else 6) + row // 3, top + 8 + row, TEAM_DARK)
    plate = C["quiver"] if tier == 1 else (C["iron"] if tier == 2 else C["gold"])
    for x in range(x0 - 1, x0 + 7, 2):
        c.vline(x, top + 9, top + 11, plate)
    if female:
        c.vline(x0 + 3, top + 9, top + 12, TEAM)  # the split of the skirt
    hand, turned, behind = weapon_pose(state, frame, x0, top, ((x0 - 3, top - 2), (x0 + 5, top - 4), (x0 + 8, top + 3),
                                                              (x0 + 8, top + 6), (x0 + 6, top - 4 - frame % 2),
                                                              (x0 + 6, top + 4)))
    shoulder = (x0 + 4, top + 1)
    sleeve = sleeve_color(tier)
    if behind:
        arm_and_weapon(c, shoulder, hand, weapon_type, frame, turned, sleeve)
    torso(c, x0, top, female, tier)
    c.vline(x0 - 1, top + 1, top + 6, TEAM_DARK)  # back arm
    head(c, x0, top - 6, female, tier, frame)
    c.rect(x0 + 1, top - 1, 3, 1, C["skin_dark"])
    if not behind:
        arm_and_weapon(c, shoulder, hand, weapon_type, frame, turned, sleeve)
    return split_layers(c.framed())


def _lying(female: bool, weapon_type: str, tier: int) -> tuple:
    """Fallen on the back, flat on the ground: the head to the left, the arm thrown out, the cloak spread
    underneath and the weapon dropped in front."""
    c = foot_canvas()
    top, x0 = 15, 12 if not female else 13
    for x in (13, 16):
        c.rect(x, 26, 2, 7, C["pants"])
        c.rect(x, 32, 2, 3, C["boot"])
    for row in range(5):
        c.hline(x0 - 1, x0 + (5 if female else 6), top + 8 + row, TEAM_DARK)
    torso(c, x0, top, female, tier)
    back = x0 - 1  # everything behind the back (plume, long hair) would hold the body off the ground
    head(c, x0, top - 6, female, tier, 0)
    c.rect(x0 + 1, top - 1, 3, 1, C["skin_dark"])
    framed = c.framed()
    turned = framed.image.rotate(90, expand=True)
    ground = back + FOOT_ROOM[0] + 1  # after the turn: rows below this one are behind the back
    turned = turned.crop((0, 0, turned.width, turned.height - ground))
    left, _top, right, _bottom = turned.getbbox()
    turned = turned.crop((left, 0, right, turned.height))
    out = Canvas(framed.width, framed.height)
    floor = framed.height - 3
    at = (framed.width - turned.width) // 2
    if tier >= 2:  # the cloak, a flat pool of cloth
        for row in range(3):
            out.hline(at + 7 - row, at + 24 + row, floor + row - 1, TEAM_DARK)
    out.image.alpha_composite(turned, (at, floor - turned.height))
    line(out, at + 25, floor - 5, at + 28, floor - 11, C["pants"], 2)  # one knee still up
    line(out, at + 28, floor - 11, at + 32, floor - 3, C["pants"], 2)
    out.rect(at + 32, floor - 3, 3, 2, C["boot"])
    line(out, at + 12, floor - 5, at + 9, floor - 1, sleeve_color(tier), 2)  # the arm on the ground
    out.rect(at + 7, floor - 2, 2, 2, C["skin"])
    weapon = guandao_turned(general_weapon(weapon_type, 0)[0])
    out.image.alpha_composite(weapon.image, (min(out.width - weapon.width - 1, at + 16), out.height - 1 - weapon.height // 2 - 2))
    return split_layers(out)


def _kneeling(frame: int, female: bool, weapon_type: str, tier: int) -> tuple:
    """Beaten: down on one knee, the head bowed, leaning on the weapon."""
    c = foot_canvas()
    top = 20 + frame // 2
    x0 = 12 if not female else 13
    if tier >= 2:
        cape(c, x0 + 1, top, 11, frame, 0, tier)
    c.rect(x0 - 3, 32, 7, 2, C["pants"])  # the shin along the ground
    c.rect(x0 - 5, 32, 2, 3, C["boot"])
    c.rect(x0 + 4, 28, 4, 2, C["pants"])  # the other knee up
    c.rect(x0 + 6, 28, 2, 5, C["pants"])
    c.rect(x0 + 6, 32, 3, 3, C["boot"])
    for row in range(4):
        c.hline(x0 - 1 - row // 2, x0 + 5 + row // 2, top + 8 + row, TEAM_DARK)
    weapon, _grip = general_weapon(weapon_type, 0)
    c.paste(weapon, x0 + 11 - SHAFT[weapon_type], 35 - weapon.height)
    torso(c, x0, top, female, tier)
    head(c, x0 + 2, top - 5, female, tier, frame)
    line(c, x0 + 4, top + 2, x0 + 10, top + 5, sleeve_color(tier), 2)
    c.rect(x0 + 10, top + 5, 2, 2, C["skin"])
    return split_layers(c.framed())


def draw_all() -> None:
    """general_<m|f>[_<weapon>]_t<tier> and general_foot_<m|f>[_<weapon>]_t<tier>
    (GameArt.officer_sprite, GameArt.foot_sprite)."""
    for gender, female in (("m", False), ("f", True)):
        for tier in OFFICER_TIERS:
            for weapon_type in GENERAL_WEAPONS:
                suffix = f"{gender}" + (f"_{weapon_type}" if weapon_type else "") + f"_t{tier}"
                save_sheet(f"general_{suffix}", sheet(lambda s, f, fe=female, w=weapon_type, ti=tier:
                                                      general_frame(s, f, fe, w, ti),
                                                      OFFICER_FRAMES, GENERAL_STATES))
                save_sheet(f"general_foot_{suffix}", sheet(lambda s, f, fe=female, w=weapon_type, ti=tier:
                                                           general_foot_frame(s, f, fe, w, ti),
                                                           OFFICER_FRAMES, GENERAL_STATES))
