"""Sculpts Lord Goldworth's raiders, who come over the bridge at nightfall: soldiers in his red and gold.

They move like the monsters of monsters.py, as they are fought in the same way.
Run: python raiders.py [quick] [names... | assemble]
"""
from monsters import *
from villagers import arrows, person, quiver


def raider_surcoat(p, n, c):
    """Goldworth's golden sun on the chest, and a gold edge."""
    x = np.abs(p[:, 0])
    half = .105 + .035 * smoothstep(.95, .6, p[:, 1])
    c = tint(c, "a8842e", smoothstep(.0025, .001, np.abs(x - half + .012) - .0055))
    q = p - vec(0, 1.19, 0)
    sun = np.hypot(q[:, 0], q[:, 1]) - .066
    c = tint(c, "c79a34", smoothstep(.0015, -.001, sun) * (p[:, 2] > 0))
    return weave(p, c, .05)


def kettle_hat(p):
    """An iron hat with a wide brim."""
    q = p - FACE
    bowl = np.maximum(np.abs(ellipsoid(q, (0, .052, -.018), (.110, .112, .130))) - .006, .058 - q[:, 1])
    r = np.hypot(q[:, 0] / .92, q[:, 2] + .018)
    brim = np.maximum(np.abs(q[:, 1] - .058 + .32 * np.maximum(0, r - .115)) - .006, np.maximum(r - .185, .100 - r)) * .85
    ridge = np.maximum(np.abs(ellipsoid(q, (0, .052, -.018), (.110, .120, .138))) - .007, np.maximum(np.abs(q[:, 0]) - .009, .06 - q[:, 1]))
    return np.min([bowl, brim, ridge], 0)


def plume(p):
    """A crest of dyed horsehair from the brow to the nape."""
    q = p - FACE
    a = np.arctan2(q[:, 1] - .03, q[:, 2] + .02)
    r = np.hypot(q[:, 1] - .03, q[:, 2] + .02)
    d = np.maximum(np.abs(r - .175) - .045 - .006 * np.sin(a * 60 + 4 * noise(p, 30, 401)), np.abs(q[:, 0]) - .017 - .004 * noise(p, 60, 402))
    return np.maximum(d, r * np.maximum(np.radians(35) - a, a - np.radians(200))) * .7


RED = "7a1a16"
MAIL = paint("7d7f82", wear=.5, dirt=.8, blotch=.12, extra=mail_paint)
SOLDIER = dict(brows="2a1a10", stubble=.6, brow=1.35, mood=1.5, iris="4a3a2a", age=.3)

RAIDERS = {
    "raider": (1.02, {"spine": 3, "chest": 3, "head": -5}, [
        *person("b07a56", SOLDIER, "2a1c12", mane([]), jaw=1.08, nose=1.15, neck=1.12),
        Part(coif, MAIL, neck_bones, .5, .5),
        Part(kettle_hat, steel("85888c", .2), rigid("head"), .4, .55),
        Part(hauberk, MAIL, mail_bones, .5, .5),
        Part(fit(surcoat, 1.07, 1.12), cloth(RED, raider_surcoat), skirt),
        Part(lambda p: shoulder(p, 2, 1.12, True), steel("85888c", .2), arms, .4, .55),
        Part(bracer, leather("3a2618"), arms, .6),
        Part(wide_belt, leather("35241a"), skirt, .6),
        Part(buckle, steel("b08f45"), skirt, .45, .6),
        Part(hose, cloth("2f2a26"), legs),
        Part(tall_boots, leather("33241a"), legs, .6),
    ]),
    "raider_archer": (.98, {"spine": 3, "chest": 3, "head": -5}, [
        *person("a8745a", dict(SOLDIER, age=.1, stubble=.35), "1d1512", mane([]), jaw=.96, nose=1.0),
        Part(hood_up, cloth(RED), rigid("head")),
        Part(fit(hood, 1.10), cloth(RED), rigid("chest")),
        Part(fit(jacket, .97), cloth("4a3a2e"), skirt),
        Part(jacket_sleeves, cloth(RED), arms),
        Part(cuirass, leather("4a3020"), torso, .6),
        Part(cuirass_straps, leather("2f2017"), torso, .6),
        Part(bracer, leather("33231a"), arms, .6),
        Part(quiver, leather("3f2a1c"), rigid("chest"), .65),
        Part(arrows, cloth("c79a34"), rigid("chest")),
        Part(wide_belt, leather("33231a"), skirt, .6),
        Part(buckle, steel("b08f45"), skirt, .45, .6),
        Part(hose, cloth("33302b"), legs),
        Part(tall_boots, leather("3a281c"), legs, .6),
    ]),
    "raid_captain": (1.0, {"spine": 1, "chest": 1, "head": -3}, [
        *person("a86c4c", dict(SOLDIER, age=.5), "2a1c12", mane([]), jaw=1.12, nose=1.2, neck=1.2),
        Part(great_helm, steel("6a6d74"), rigid("head"), .35, .65),
        Part(plume, cloth("8f1d18"), rigid("head"), .8),
        Part(fit(breastplate, 1.05), steel("6a6d74"), torso, .35, .65),
        Part(gorget, steel("a8842e", .1), rigid("chest"), .4, .65),
        Part(surcoat, cloth(RED, raider_surcoat), skirt),
        Part(lambda p: shoulder(p, 3, 1.40, True), steel("6a6d74"), arms, .35, .65),
        Part(arm_plates, steel("6a6d74"), arms, .35, .65),
        Part(leg_plates, steel("6a6d74"), legs, .35, .65),
        Part(fauld, steel("6a6d74"), skirt, .35, .65),
        Part(jacket, cloth("2a201e"), skirt),
        Part(jacket_sleeves, cloth("2a201e"), arms),
        Part(hose, cloth("26201e"), legs),
        Part(back_cape, cloth(RED), hang),
        Part(wide_belt, leather("2c1c14"), skirt, .6),
        Part(buckle, GOLD, skirt, .4, .65),
    ], 1.96),
}


if __name__ == "__main__":
    make(RAIDERS, MOVES | {"2H_Ranged_Shoot", "2H_Ranged_Aiming"})
