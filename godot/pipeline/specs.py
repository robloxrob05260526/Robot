"""每台機體的關節座標與拆件規則。座標為「高度 = 10、正面朝 +Z」的正規化座標，x 以 cx 為中心。

rule(c, lo, hi, nm) 收到每個零件的重心、包圍盒與節點名稱，回傳部位名；None 代表丟棄，'*名稱' 代表抽出作為獨立武器。
左右由 x 正負決定（+X 為機體左側）。"""


def titan(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if x < -3.4: return "*greatsword"
    if x > 2.62 and y < 6.1 and hi[0] > 2.8: return "*shield"
    if x > 1.5 and y > 7.35 and hi[2] > 0.1 and lo[0] > 1.3 and z > -0.35: return "*minipod"
    if a < 0.5 and 7.0 < y < 8.1 and z > 0.05 and hi[0] - lo[0] < 1.3: return "head"
    if y > 7.3: return "torso"
    if y < 0.95: return "foot"
    if a > 1.5: return "uarm" if y > 5.35 else "farm"
    if a > 0.42 and y < 2.42: return "shin"
    if a > 0.42 and y < 4.85: return "thigh"
    return "hips" if y < 5.05 else "torso"


def walker(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if y < 0.9: return "foot"
    if a > 1.32 and y > 5.8 and z > -0.2: return "farm" if y < 7.75 else "uarm"
    if a > 1.32 and y > 7.0: return "torso"
    if a > 1.1 and y < 6.9:
        if y < 0.75 or (y < 1.3 and z > 2.2): return "foot"
        if y < 3.35 or (y < 4.2 and z < 0.3 and z < 1.5 - (y - 3)): return "shin"
        return "thigh"
    if y < 7.0: return "hips"
    if y > 8.25 and a < 0.95 and z > -1.6: return "head"
    return "torso"


def kaino(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if y < 0.95: return "foot"
    if a > 3.02 and 3.5 < y < 7.6: return "gun"
    if a > 1.72 and y > 8.15: return "launcher"
    if a > 1.72 and y > 6.0: return "farm" if a > 2.35 else "uarm"
    if a > 1.12 and y < 6.0:
        if y < 2.75 or (y < 3.4 and z < -0.75): return "shin"
        return "thigh"
    if y < 6.05: return "hips"
    if a < 0.62 and y > 7.9 and z > -1.9: return "head"
    return "torso"


def samurai(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    z += 1.9
    if hi[2] - lo[2] > 3.4 or (z < 0.75 and 5.0 < y < 6.6 and a < 1.6): return "*katana"
    if a > 3.62: return "farm"
    if a > 1.22 and y > 6.9: return "uarm"
    if y > 8.62 and a < 0.75: return "head"
    if a > 1.12 and y < 6.7:
        if y < 0.8: return "foot"
        if y < 3.25 and z > 1.62: return "shin"
        if y < 1.75: return "shin"
        return "thigh"
    if a > 0.7 and y < 4.3: return "thigh"
    return "torso" if y > 6.42 else "hips"


def alien(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if y > 9.25 and a < 0.75: return None
    if a > 1.85 and y > 7.75: return "uarm"
    if a > 1.85 and y > 4.5: return "farm"
    if y < 0.62: return "foot"
    if a > 0.3 and y < 3.55: return "shin"
    if a > 0.62 and y < 4.95: return "thigh"
    return "hips" if y < 6.25 else "torso"


def tank(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if a > 3.35 and y > 3.4 and y < 7.3: return "farm"
    if a > 2.6 and y > 4.0: return "farm"
    if hi[1] - lo[1] > 1.6 and hi[0] - lo[0] < 0.4 and y > 7: return "torso"
    if y < 0.72: return "foot"
    if a > 1.2 and y < 2.05: return "shin"
    if a > 1.35 and y < 4.4: return "thigh"
    return "hips" if y < 4.35 else "torso"


def junk(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if hi[0] - lo[0] > 8: return None
    if hi[1] < 3.5 and (a > 3.2 or hi[0] - lo[0] > 6): return None
    if a > 2.35 and y > 3: return "farm"
    if a > 1.12 and 6.9 < y < 8.2: return "uarm"
    if z > 0.75 and y > 7.4 and a < 0.6: return "head"
    if y < 1.15: return "foot"
    if a > 0.75 and y < 3.15 and z < 1.45: return "shin"
    if a > 0.42 and y < 5.6 and hi[0] * lo[0] > 0: return "thigh"
    return "hips" if y < 5.95 else "torso"


def tl22(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if a > 1.55 and 6.4 < y < 7.8 and hi[2] > -0.5: return "farm"
    if a > 2.02 and y > 6.4: return "uarm"
    if y < 0.75: return "foot"
    if y < 3.05 and a > 0.7: return "shin"
    if y < 6.4 and a > 0.75: return "thigh"
    return "hips" if y < 6.6 else "torso"


def riot(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    if y < 5.35 and a < 2.4: return "foot" if y < 0.75 else "shin" if y < 2.95 and a > 0.75 else "thigh" if a > 0.72 else "hips"
    if a > 1.72 and y > 4.3: return "farm"
    if a > 1.12 and 6.4 < y < 8.45: return "uarm"
    if y < 0.75: return "foot"
    if a > 0.75 and (y < 2.95): return "shin"
    if a > 0.72 and y < 5.75: return "thigh"
    return "hips" if y < 5.8 else "torso"


def shogun(c, lo, hi, nm):
    x, y, z = c; a = abs(x)
    z += 1.2
    if x < -4.2: return "*tachi"
    if hi[2] - lo[2] > 2.6 and a < 2.2: return "torso"
    if a > 1.8 and y > 5.95: return "uarm"
    if a > 1.8 and y > 2.5: return "farm"
    if y > 8.62 and a < 0.85: return "head"
    if y < 0.95: return "foot"
    if y < 2.95 and a > 0.6: return "shin"
    if y < 5.75 and a > 0.72 and z > 0.0: return "thigh"
    return "hips" if y < 6.15 else "torso"


# joints：右側（-X）座標以正值書寫，左右對稱；mir 指定把哪一側複製到另一側
M = {
    "titan": dict(id="04a7c3", cx=0.87, cz=0.1, h=10.2, rule=titan, tris=52000,
                  hip=(1.0, 4.35, .1), knee=(1.0, 2.05, .02), ankle=(1.0, .85, .1), sho=(1.98, 6.75, .15), elb=(2.02, 5.4, .1), hand=(2.1, 3.65, .3), waist=(0, 5.05, 0), neck=(0, 7.1, .15)),
    "walker": dict(id="89bb80", cx=0, cz=-.4, h=9.6, rule=walker, tris=68000,
                   hip=(1.75, 5.6, -1.5), knee=(2.15, 3.45, 1.0), ankle=(2.15, .62, 2.6), sho=(1.55, 8.4, .7), elb=(2.0, 7.75, 2.3), hand=(2.0, 6.4, 3.2), waist=(0, 6.9, -1.4), neck=(0, 8.6, .5)),
    "kaino": dict(id="8fe08c", cx=0, cz=-.9, h=9.4, rule=kaino, tris=110000,
                  hip=(1.9, 5.2, -1.2), knee=(1.9, 3.05, -.3), ankle=(1.9, 1.0, -.6), sho=(1.75, 7.5, -1.0), elb=(2.45, 7.0, -.6), hand=(2.9, 6.3, 1.2), waist=(0, 6.05, -1), neck=(0, 8.1, -.4)),
    "samurai": dict(id="24b344", cx=0, cz=1.9, h=9.8, rule=samurai, tris=56000,
                    hip=(1.45, 5.5, 1.85), knee=(1.5, 2.0, 1.15), ankle=(1.5, .62, 1.9), sho=(1.72, 8.0, 1.9), elb=(3.65, 8.0, 1.9), hand=(5.9, 8.0, 1.9), waist=(0, 6.4, 1.85), neck=(0, 8.6, 1.9)),
    "alien": dict(id="1b3fc2", cx=0, cz=.1, h=10.0, rule=alien, tris=110000,
                  hip=(1.1, 5.1, .3), knee=(1.6, 3.35, .2), ankle=(1.55, .7, .1), sho=(2.2, 8.5, .05), elb=(2.6, 7.55, .1), hand=(2.95, 5.5, .35), waist=(0, 6.2, .1), cut=("farm", "uarm", 7.7), neck=(0, 9.15, .3)),
    "grunt": dict(id="021f73", cx=0, cz=-.4, h=9.6, rule=tank, tris=29000, mir_leg="R",
                  hip=(1.2, 3.3, -.4), knee=(2.2, 2.3, -.7), ankle=(2.4, .75, -.3), sho=(2.5, 5.9, -.6), elb=(3.35, 5.6, -.3), hand=(4.6, 5.2, 1.5), waist=(0, 4.45, -.2), neck=(0, 7.6, 0)),
    "elite": dict(id="dcaf77", cx=0, cz=-.4, h=9.8, rule=tank, tris=29000, mir_leg="R",
                  hip=(1.2, 3.3, -.4), knee=(2.2, 2.3, -.7), ankle=(2.4, .75, -.3), sho=(2.5, 5.9, -.6), elb=(3.35, 5.6, -.3), hand=(4.6, 5.2, 1.5), waist=(0, 4.45, -.2), neck=(0, 7.6, 0)),
    "sentinel": dict(id="49c464", cx=0, cz=-.4, h=9.6, rule=tank, tris=28000, mir_leg="R",
                     hip=(1.2, 3.3, -.4), knee=(2.2, 2.3, -.7), ankle=(2.4, .75, -.3), sho=(2.5, 5.9, -.6), elb=(3.35, 5.6, -.3), hand=(4.6, 5.2, 1.5), waist=(0, 4.45, -.2), neck=(0, 7.6, 0)),
    "raider": dict(id="3b90f6", cx=0, cz=-.1, h=9.6, y0=.37, rule=junk, tris=38000,
                   hip=(.95, 5.3, 0), knee=(2.0, 3.25, 1.9), ankle=(2.0, 1.2, -.2), sho=(1.45, 8.1, -.3), elb=(2.6, 7.2, -.3), hand=(4.1, 5.2, -.2), waist=(0, 6.0, -.4), neck=(0, 8.5, .6)),
    "sniper": dict(id="2694c6", cx=.45, cz=-1.4, h=9.8, rule=tl22, tris=80000,
                   hip=(1.35, 6.0, -1.0), knee=(2.3, 3.3, -3.2), ankle=(3.0, .85, -1.7), sho=(2.3, 8.0, -1.6), elb=(2.35, 7.4, -1.4), hand=(2.35, 7.05, 1.5), waist=(0, 6.6, -1.2), neck=(0, 9, -1)),
    "heavy": dict(id="e6a44a", cx=0, cz=-.9, h=9.6, rule=kaino, tris=80000,
                  hip=(1.9, 5.2, -1.2), knee=(1.9, 3.05, -.3), ankle=(1.9, 1.0, -.6), sho=(1.75, 7.5, -1.0), elb=(2.45, 7.0, -.6), hand=(3.4, 6.6, 2.4), waist=(0, 6.05, -1), neck=(0, 8.1, -.4)),
    "missiler": dict(id="952601", cx=0, cz=-.9, h=9.4, rule=kaino, tris=80000,
                     hip=(1.9, 5.2, -1.2), knee=(1.9, 3.05, -.3), ankle=(1.9, 1.0, -.6), sho=(1.75, 7.5, -1.0), elb=(2.45, 7.0, -.6), hand=(3.4, 6.6, 2.4), waist=(0, 6.05, -1), neck=(0, 8.1, -.4)),
    "titanx": dict(id="7b8738", cx=.25, cz=-.3, h=9.6, rule=riot, tris=84000, mir_leg="R", mir_arm="L",
                   hip=(1.75, 5.2, -.4), knee=(1.75, 3.3, .8), ankle=(1.8, 1.0, -1.2), sho=(1.4, 7.8, -.6), elb=(1.9, 7.2, -.6), hand=(3.0, 5.4, .8), waist=(0, 5.8, -.4), neck=(0, 9, 0)),
    "shogun": dict(id="43cfb1", cx=1.27, cz=1.2, h=10.0, rule=shogun, tris=120000,
                   hip=(1.35, 5.0, 1.1), knee=(1.38, 3.05, .95), ankle=(1.38, .65, .7), sho=(2.75, 7.6, 1.3), elb=(3.1, 5.85, 1.2), hand=(3.25, 3.7, 1.9), waist=(0, 6.2, 1.2), neck=(0, 8.6, 1.4)),
}
