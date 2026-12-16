"""Draws the game art with the Codex CLI image tool (one image per job).

Card illustrations come from data/cards.json ("art" field), six per sheet in card order.
Results are copied to art/sheets/<job>.png; existing sheets are skipped.

    python tools/gen_art.py                  # everything missing
    python tools/gen_art.py cards_0 foes_0   # only these jobs
"""
import json
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "sheets"
GEN = Path.home() / ".codex" / "generated_images"
STYLE_REF = OUT / "cards_0.png"

HEAD = "Use your image generation tool to create ONE image. Do nothing else (no file copying, no code).\n\n"

STYLE = (
    "Style: an antique hand-coloured engraving: fine confident ink line work with cross-hatching for the shadows, "
    "coloured with flat matte gouache washes on slightly grainy paper, like a plate from an 18th-century Venetian festival book. "
    "A muted, faded palette only: deep teal night blue, dusty rose, old gold and ochre, ivory, soft charcoal; "
    "warm lantern or candle light against a cool night. No neon, no saturated candy colours, no glossy digital gradients, no 3D render look. "
    "One clear main subject and a quiet, simple background; not every surface is decorated; no swirls, flourishes or sun rays. "
    "People are carnival figures whose faces are covered by masks, each with exactly two arms and five fingers on each hand. "
    "No text, no letters, no numbers, no signatures."
)
REF = "The attached image is the STYLE reference from the same game: match its line work, paper grain and muted palette exactly.\n"

MAGENTA = "Background: flat solid pure magenta (#FF00FF) everywhere outside the subject, no gradients, no shadows on the background, and no magenta or pink inside the subject."


def cards_prompt(subjects):
    listing = "\n".join(f"{i + 1}: {s}." for i, s in enumerate(subjects))
    return HEAD + f"""Image: a sheet of SIX separate square illustrations for the cards of a masquerade card game, landscape 3:2,
arranged in a strict grid of 3 columns x 2 rows of equal square cells. Every illustration fills its whole cell edge to edge
with its own calm background (night teal, a dusky wall or dim interior), and the cells are divided by thin straight ivory lines.
Each illustration shows ONE subject, large and centred, readable at thumbnail size. Subjects, left to right, top row then bottom row:
{listing}

{STYLE}"""


def grid_prompt(what, cols, rows, items, extra=""):
    listing = "\n".join(f"{i + 1}: {s}." for i, s in enumerate(items))
    return HEAD + REF + f"""Image: a sheet of {what}, arranged in a strict grid of {cols} columns x {rows} rows of equal cells.
One item per cell, centred, filling about 80% of its cell with clear empty margin, nothing touching or crossing into another cell. {extra}
Items, left to right, top row first:
{listing}

{STYLE}
{MAGENTA}"""


def scene_prompt(what):
    return HEAD + REF + f"Image: {what} Portrait 2:3. No people unless stated.\n\n{STYLE}"


FOES_0 = [
    "a young page boy in a short cape and a plain white half-mask, carrying a silver tray",
    "a gossiping lady in a wide dusty-rose gown and a cat mask, hiding behind a big lace fan",
    "a duellist in a dark doublet and a black full mask with a long nose, rapier lowered at his side",
    "a lute player in a striped costume and a smiling golden mask, strumming a lute",
    "a torch bearer in a hooded cloak and a plain bronze mask, holding a burning torch on a pole",
    "a notary in a long robe and a pale owl mask, clutching a big ledger and a quill",
]
FOES_1 = [
    "a tall captain of the guard in a breastplate, plumed hat and an iron lion mask, with a halberd",
    "an opera prima donna in a towering feathered headdress and a white porcelain mask, one hand raised in song",
    "the Master of Ceremonies: a very tall thin figure in a long old-gold coat, a tricorn hat and a blank ivory mask with no mouth, holding a ceremonial staff",
    "a hero harlequin in a diamond-patterned teal and dusty-rose costume with a black half-mask, standing ready with a slapstick",
    "a hero plague doctor in a long black waxed cloak, wide hat and beaked mask with round lenses, holding a cane",
    "a three-faced nobleman in a rich dark coat who wears three different masks at once: one in front and one on each side of his head",
]
FIG = ("Each figure is a full-body standing character seen from the front or three-quarter view, with exactly two arms and two legs, "
       "head to feet fully visible, no ground and no scenery. Landscape 3:2.")

RELICS = [
    "a folded lady's fan with a tiny hidden blade", "a gold coin showing two different sides, split in the middle", "a round powder compact with a puff",
    "a small smelling-salts bottle on a chain", "a mask-maker's curved needle with gold thread",
    "a single long white glove", "a brass tuning fork", "the tip of a plague doctor's beak mask", "a small round jingle bell on a ribbon", "a small oval hand mirror",
    "a spool of golden thread", "a tiny ball dance-card booklet with a pencil on a cord", "a playing card tucked into a lace garter", "a velvet coin purse", "a black domino half-mask",
]
ICONS = [
    "a rapier (attack)", "a round shield (defence)", "a white carnival half-mask", "a broken cracked carnival mask", "a dark drop with a tiny skull (sickness)", "a drooping wilted rose (weakness)",
    "a clenched gloved fist (strength)", "a flame (courage)", "a metronome (beat)", "a gold ducat coin", "a red heart", "a lace sleeve cuff",
    "two curved arrows forming a circle (flip)", "a small stack of cards", "two crossed rapiers (duel)", "a crowned skull mask (dangerous foe)", "a question mark shaped key (mystery)", "a hanging shop lantern sign shaped like a mask",
    "a small balcony with a balustrade (rest)", "a crown (boss)", "an hourglass", "a sealed letter", "a feather quill", "a star",
]

SCENES = {
    "bg_battle": "the backdrop for a card duel in a game: a dim, grand ballroom of an old palazzo at night seen from a table. The upper 55% shows the hall: tall arched windows onto a moonlit canal, a chandelier with candles, faded teal walls, a chequered floor, kept calm and fairly dark with open empty floor space in the middle where opponents will stand. The lower 45% is the plain surface of a card table covered in dark teal-green baize with a worn wooden edge, empty and calm.",
    "bg_map": "a bird's-eye map view of a small dreamlike canal city at night: winding canals with tiny bridges, clusters of tiled roofs, a few lit windows and lanterns, small squares, a large palazzo with a domed ballroom at the very top. Drawn like an old engraved city map, dark and calm, low contrast, with plenty of quiet dark water and roofs so that markers can be placed on top.",
    "bg_title": "the title picture of a masquerade card game: a single ivory carnival half-mask with ribbons lying on dark teal water that reflects a distant palazzo with lit windows and one lantern. The mask is in the lower middle; the upper third is calm dark night sky and far roofs, left empty for a title.",
    "bg_shop": "a mask-maker's little shop at night: shelves and walls hung with unfinished carnival masks, a workbench with brushes and a lamp, a counter in the lower part of the picture seen from the customer's side. Calm, dim, with darker empty areas in the middle for interface elements.",
    "bg_balcony": "a stone balcony of a palazzo at night overlooking a quiet canal and rooftops, a single lantern on the balustrade, a small table with a carafe; calm dark sky, restful mood. The middle of the picture is calm and uncluttered.",
    "bg_event": "a dim side corridor of a palazzo during a ball: a row of tall doors, one of them slightly open with warm light falling out, a console table with a candelabra, a long faded carpet. Calm and mysterious, darker in the middle.",
    "host": "a half-length portrait of the Master of Ceremonies of an endless carnival: a very tall thin person in a long old-gold coat with a high collar, a black tricorn hat and a blank ivory mask with no mouth and narrow eye slits, sitting at the far side of a card table with gloved fingers steepled. Dark teal background. One person, exactly two arms. Square 1:1.",
    "frames": "two empty playing-card backs/blanks side by side on a flat pure magenta (#FF00FF) background, each a portrait rectangle with rounded corners in 5:7 proportion, the same size, with a clear gap between them. LEFT card: aged ivory paper with a narrow engraved old-gold border of simple repeating diamonds, completely empty and plain inside the border. RIGHT card: the same design in negative, deep charcoal-teal card with a narrow dusty-rose and gold border of the same diamonds, completely empty and plain inside the border. No pictures, no symbols in the middle. Landscape 3:2.",
}


KIT_NOTE = ("Every item is seen exactly from the front, flat, with no perspective and no tilt, as a clean game interface element. "
            "Edges are straight and plain so the item can be stretched; ornament sits only in the four corners. The middle of every item is EMPTY and plain. "
            "No text, no letters. Soft inner shading only, no drop shadow on the background. Landscape 3:2.")
KIT_0 = [
    "a wide horizontal button: a plaque of aged ivory parchment mounted in a thin engraved brass frame with tiny rivets in the corners",
    "a wide horizontal button: a plaque of dark teal velvet in a thin engraved brass frame with tiny rivets in the corners",
    "a wide horizontal button: a plaque of deep crimson velvet in a thin engraved gold frame with tiny rivets in the corners",
    "a wide horizontal silk ribbon banner in dusty rose with gold edging and swallow-tail ends folded behind, flat and straight in the middle",
    "a wide horizontal dark walnut wood board with brass corner fittings, like the lid of an old game box",
    "a small wide oval brass name plate with a dark enamel centre and a thin beaded rim",
]
KIT_1 = [
    "a sheet of old ivory parchment with slightly worn deckled edges and faint foxing, a plain rectangle in portrait proportion",
    "a tall dark walnut wood panel with a thin brass inlay line near the edge and small brass corner fittings",
    "an empty ornate gilded picture frame, rectangular, with a flat pure magenta opening in the middle",
    "a round brass medallion with a dark teal enamel centre and a beaded rim",
    "a round gold medallion with a deep crimson enamel centre and a beaded rim",
    "a strip of dark teal-green card-table baize with a worn brass-nailed leather edge on all four sides, rectangular",
]


FOES_2 = [
    "a burly theatre stagehand in a canvas apron and a plain leather half-mask, a coil of rope over his shoulder and a wooden mallet in hand",
    "a mime in a striped shirt and a featureless white full mask, both palms pressed forward against an invisible wall",
    "a hired applauder in a shabby tailcoat and a grinning gold half-mask, clapping enthusiastically",
    "an understudy actor in a plain grey costume and a blank grey mask, clutching a rolled script, nervous but ready",
    "a ballerina in a dusty-rose tutu and a feathered swan mask, standing on pointe with arms raised",
    "a thin theatre critic dressed in black with a pince-nez over a long-nosed black mask, writing in a small notebook",
]
FOES_3 = [
    "a huge opera bass singer in a royal costume and a bearded bronze king mask, mouth wide open in song, holding a sceptre",
    "a life-size clockwork grenadier automaton in a faded red uniform with a cracked porcelain mask face, a big wind-up key in its back, holding a musket with bayonet",
    "a courtier made entirely of silvered mirror glass, a masked figure whose whole body reflects the room",
    "a stiff footman in gold livery and a powdered wig with a white expressionless mask, holding a lit candelabrum",
    "a pale sleepwalking lady in a long white nightgown and a mask with closed painted eyes, arms stretched forward, a candle in one hand",
    "a lamplighter in a long coat and a soot-stained brass mask, carrying a pole with a burning wick",
]
FOES_4 = [
    "a guard of the doge in a black breastplate and a silver visor mask, holding a long partisan spear upright",
    "a fortune-teller in layered shawls and a crescent-moon mask, holding a crystal ball",
    "a hooded executioner in black with a tall pointed hood-mask, leaning on a broad axe",
    "twin dancers standing back to back in mirrored costumes, one in a sun mask and one in a moon mask (two figures together in this one cell)",
    "a fat moneylender in fur-trimmed robes and a mask studded with gold coins, holding a small scale, a chain of tiny pawned masks around his neck",
    "an old clockmaker in a leather apron with a mask shaped like a clock face whose hands show five to midnight, holding a giant brass winding key",
]
FOES_5 = [
    "a flamboyant theatre impresario in a top hat and a velvet tailcoat with a red grinning mask, one arm sweeping out to present the stage",
    "a hunched theatre prompter in black rising out of a shell-shaped prompter's box, his mask with a mouth shaped like an ear trumpet, an open script in hand",
    "a figure in a long black cloak whose mask is a perfectly polished oval mirror, gloved hands open",
    "a tall noblewoman in a silver gown sewn with tiny mirrors and a silver mask, holding a hand mirror up",
    "the doge in black and gold robes with the horned ducal cap and a black lacquer mask, holding a gilded staff",
    "an orchestra conductor in a tailcoat and a silver mask with a frozen smile, baton raised high, loose sheets of music falling around him",
]
CREW = [
    "a wooden marionette knight with a little tin shield and wooden sword",
    "a soft rag doll with a stitched mask face and patched dress",
    "a jester marionette with a belled cap and diamond costume",
    "a small porcelain ballerina doll on a round music-box base",
    "a long paper dragon kite with a painted dragon head and tail streamers",
    "a black raven puppet made of cloth and feathers",
    "a tin clockwork toy drummer with a drum and a wind-up key in his back",
    "a big papier-mache carnival giant puppet with a crowned head and long robe",
]
CREW_NOTE = ("Every item is a doll or a puppet, not a living being; marionettes hang from strings that go straight up out of their cell. "
             "Full figure, front or three-quarter view, no ground, no scenery. Landscape 3:2.")
PEOPLE = [
    "a glassblower hero in a leather apron and rolled sleeves, a mask of smoked glass, holding a long blowpipe with a glowing glass bulb",
    "a gondolier hero in a striped shirt, a straw boater with a ribbon and a black half-mask, holding a long oar upright",
    "a puppeteer hero in a long dark coat and a porcelain mask, holding a wooden marionette control bar with a small puppet dangling below",
    "a card sharp hero in an elegant embroidered waistcoat and a black half-mask, fanning out playing cards with their backs to the viewer",
    "a figure in a hooded grey cloak wearing a completely smooth blank mask with no eye holes and no mouth, hands hidden in the sleeves",
    "the Master of Ceremonies in a long old-gold coat and tricorn, lifting his blank ivory mask slightly with one gloved hand: under it there is only darkness",
]
RELICS_2 = [
    "a glass eye of murano glass in a small velvet box", "a short carved gondola oar charm", "a spool of black puppet thread with a wooden cross", "a deck of cards with a pin prick in the corner",
    "a small sandglass in a brass frame", "a small brass lantern of a gondola", "a pair of ivory dice", "an oval cameo brooch with a masked profile",
    "a silver snuffbox", "a gold ring with a hidden poison compartment open", "a boutonniere of a single white rose", "a small violin with a bow",
    "a theatre ticket with a torn stub", "a black lace veil", "an ornate key to a theatre box with a tassel",
]
ICONS_2 = [
    "a small gilded leaf", "a round lace doily", "a red wax seal", "a cracked glass pane", "a single glass shard", "a wooden marionette control bar with strings",
    "a small tear-off desk calendar with a blank page", "a closed leather album", "a padlock", "a small treasure chest", "a small palazzo facade", "a shield with spikes",
    "a coin mid-flip", "a gloved hand grabbing", "an open eye", "an anchor", "an oval hand mirror", "a laurel wreath",
    "a door ajar", "a lit candle", "a crescent moon", "a cog wheel", "a rolled scroll with a ribbon", "a small flame on a scrap of paper",
]
SCENES_2 = {
    "bg_battle2": ("the backdrop for a card duel, the SAME composition as the attached reference: the upper 55% shows the stage of an old baroque opera theatre at night seen from the stage itself: "
                   "a painted backdrop of a canal city, footlights along the front edge, dark tiers of gilded boxes rising on both sides, a heavy dusty-rose curtain at one side, "
                   "calm and fairly dark with open empty stage floor in the middle where opponents will stand. The lower 45% is the plain surface of a card table covered in dark teal-green baize with a worn wooden edge, empty and calm.", "bg_battle"),
    "bg_battle3": ("the backdrop for a card duel, the SAME composition as the attached reference: the upper 55% shows a hall of mirrors in a palazzo at night: "
                   "tall gilded mirrors along the walls reflecting candles and each other, a chequered marble floor, one chandelier, cold silvery light, calm and fairly dark with open empty floor in the middle where opponents will stand. "
                   "The lower 45% is the plain surface of a card table covered in dark teal-green baize with a worn wooden edge, empty and calm.", "bg_battle"),
    "bg_map2": ("a bird's-eye map, the SAME engraved map style as the attached reference: the theatre district of the dreamlike canal city at night, "
                "narrow canals and small bridges between tiled roofs, little lit squares, a large round opera house with a dome at the very top. Dark and calm, low contrast, with quiet areas so markers can sit on top.", "bg_map"),
    "bg_map3": ("a bird's-eye map, the SAME engraved map style as the attached reference: the gardens and courtyards of a vast palazzo on the lagoon at night, "
                "hedges, fountains, colonnades and small canals, a glass-domed mirror pavilion at the very top. Dark and calm, low contrast, with quiet areas so markers can sit on top.", "bg_map"),
    "bg_palazzo": ("the grand entrance hall of an old palazzo at night, the player's home between nights: a wide marble staircase in the middle, several tall doors around it, "
                   "faded frescoes, a few candelabra, a carnival mask on the newel post. Calm, warm, with darker empty areas for interface.", None),
    "bg_attic": ("a dusty attic under the sloping roof of a palazzo just before dawn: a round window open to a pale pink sky, blank white masks hanging on strings from the beams, "
                 "an old armchair, dust in the light. Quiet and hopeful.", None),
    "bg_library": ("a small library of a palazzo at night: tall shelves of old books, a reading table with a candle, stacks of letters and sealed notes, a ladder. Calm and dim, darker in the middle.", None),
}

# The prologue: a picture book of six plates shown before the first ball. Portrait, the lower third calm for a caption.
STORY = {
    "bg_story1": "a dreamlike canal city at night seen from the water: gondolas full of masked revellers glide towards a palazzo whose windows are all lit for a ball; "
                 "on one boat a small band of masked musicians plays; above the roofs a tall clock tower whose blank dial (no numerals) has its hands frozen at five to midnight; "
                 "faint old fireworks fading in the sky. Enchanting, with an uneasy stillness. The lower third is calm dark water.",
    "bg_story2": "the entrance hall of a palazzo during a ball: the Master of Ceremonies, a very tall thin figure in a long old-gold coat, black tricorn and a blank ivory mask with no mouth, "
                 "gently lifts a pale porcelain face away from a newly arrived guest seen from behind in a dark hooded travelling cloak, and with the other gloved hand offers a plain white half-mask; "
                 "beside them a notary in an owl mask stamps a big open ledger. Candles, long shadows. Uncanny, not gory. The lower third is a calm dark floor.",
    "bg_story3": "a vast dim cloakroom of faces: shelves from floor to vaulted ceiling hold hundreds of pale porcelain human faces with closed eyes, each with a small blank paper tag on a string, "
                 "some grey with dust and cobwebs; a fat moneylender in fur robes with a lantern peers greedily at one face; one gap on the nearest shelf with a fresh empty tag. "
                 "Mysterious and quietly eerie. The lower third is calm and dark.",
    "bg_story4": "a grand ballroom at night with a few dancing masked couples in faded costumes, seen from below; "
                 "the couples are few and large enough to read clearly, each in a simple classic waltz hold: the lady's left hand rests flat on her partner's shoulder, "
                 "her right hand is held in his left hand raised to the side, his right hand on her back; every hand is clearly drawn, small and elegant, "
                 "exactly two arms per person and five fingers on each hand, no tangled or overlapping arms, no extra hands; on a high gallery the three hosts of the nights look down on the dancers: "
                 "a nobleman wearing three masks at once, a theatre impresario in a top hat with a red grinning mask, and a doge in black and gold with a black lacquer mask; "
                 "above them a huge clock with a blank dial, hands at five to midnight. The lower third shows the calm dark parquet.",
    "bg_story5": "a candle-lit side room of a palazzo: two masked figures duel at a small card table, a harlequin and a duellist in a black long-nosed mask; the playing cards between them show "
                 "painted masks on some and painted human faces on others; around them watch a gossiping lady behind a lace fan, a thin critic writing in a notebook and a fox-masked pickpocket "
                 "slipping a hand towards a purse. The lower third is the calm dark table edge.",
    "bg_story6": "THE MASTER OF CERIMONIES FROM THE ATTACHED PICTURE (very tall and thin, long old-gold coat, black tricorn, blank ivory mask) MUST be in this picture: he stands large in the left foreground, "
                 "seen from behind and slightly to the side, his long shadow stretching ahead of him down a long dark palazzo corridor. At the far end of the corridor a tall window glows with pale pink dawn over the lagoon; "
                 "a small white mask lies on its sill. Along the corridor walls several doors stand ajar and pale eyes peer out of the dark gaps. Hopeful and eerie at once. The lower third is a calm dark floor.",
    "bg_story_guests": "a candle-lit gallery of a palazzo ballroom at night seen from the side, with five very different masked guests standing apart, each absorbed in their own purpose: "
                       "a fat moneylender in fur-trimmed robes weighing a pale porcelain face on a small brass scale; a tall widow in a black lace veil gazing at a dim portrait of a masked man; "
                       "a duellist with a lowered rapier scanning the crowd; a sleepwalking lady in a white nightgown with a candle, eyes closed; a small page boy with a silver tray. "
                       "Dark teal shadows, warm candle pools of light, mysterious. The lower third is a calm dark parquet floor.",
    "bg_story_stakes": "a green baize card table in a candle-lit side room of a palazzo, seen from above at an angle: between scattered playing cards lies the stake of the game, "
                       "a small heap of pale porcelain human faces with closed eyes, like life masks, and a few cracked carnival masks; two gloved hands at the edges, one laying down a card. "
                       "Eerie and quiet, not gory. The lower third is the calm dark edge of the table.",
    "bg_story6": "a tall window of a palazzo at the end of a dark corridor; behind its glass the first pale pink light of dawn over the lagoon; on the windowsill lies a plain white mask. "
                 "Hopeful and quiet. The lower third is a calm dark floor.",
}


# Composure update: six guests with house rules of their own, six curios, six emblems.
FOES_6 = [
    "a stiff pedant in a black academic gown and a square-capped grey mask with spectacles, holding a long pointer stick upright",
    "a slim pickpocket in a patched dark cloak and a narrow fox half-mask, one gloved hand reaching sideways towards an invisible pocket",
    "a nobleman whose mask has two faces looking left and right, one smiling and one frowning, in a split teal and dusty-rose doublet",
    "a mask-moulder craftsman in a plaster-stained apron and a plain white mask, holding a trowel and a half-finished mask",
    "a jealous suitor in a crimson cloak and a sharp-nosed black mask, clutching a crumpled love letter, the other hand on his sword hilt",
    "a tall widow in a long black gown with a black lace veil falling over a silver mask, holding a closed black fan",
]
RELICS_3 = [
    "a brass plumb bob hanging on a straight cord", "a laced corset of dusty-rose silk with whalebone stays", "a small wooden metronome",
    "a long silk order ribbon with a gold medal", "a pair of silver riding spurs", "a crystal inkwell with a feather quill",
]
ICONS_3 = [
    "a plumb bob on a straight vertical line (composure)", "a shield split in two halves, one light one dark", "a small trowel with plaster",
    "a broken heart pierced by a dagger", "a black lace veil", "a pointer stick",
]


# Card-text emblems that must read at 16 pixels inside a line of rules.
ICONS_4 = [
    "two crossed rapiers with gold hilts, blades bright steel, very bold and simple (damage)",
    "a plain upright heater shield, steel-blue field with a thick gold rim and a single gold stripe, very simple (guard)",
    "a red heart with a small bold gold plus sign on it (healing)",
    "a red heart cracked in two with a single drop of blood (losing health)",
    "three small white masks fanned out together side by side (everyone)",
    "a snuffed-out candle with a thin curl of smoke (only once)",
]


# Round cameo seals for the foot of a card: which side is up, a card with no reverse, a Manner.
SEALS = [
    "a round cameo medallion with a thick gold rim: on a pale ivory field a small white porcelain Venetian half-mask with gold trim, seen from the front (the Mask side)",
    "a round cameo medallion with a thick gold rim: on a deep crimson-black field a pale eerie human face with dark hollow eyes and a faint otherworldly glow (the Face side)",
    "a round cameo medallion with a thick gold rim: on a cold grey field a white mask bound across by an iron chain with a small padlock (a card with no reverse)",
    "a round cameo medallion with a thick gold rim: on a deep teal field a gold laurel wreath around a burning candle (lasts the whole duel)",
    "a round cameo medallion with a thick gold rim: on a dark field a small hand mirror reflecting a mask (a copy)",
    "a round cameo medallion with a thick gold rim: on a dark field a small hourglass with gold sand (this duel only)",
]


# Unmasked guests: the same six figures of each foes_N sheet, mask gone, and under it a true face of their own.
# Every face is written for its guest, so no two unmasked guests look alike.
BARE_FACES = [
    ["a perfectly smooth child-sized porcelain face with no features at all except a tiny brass keyhole where the mouth should be",
     "her whole face is covered with many small pursed whispering mouths and has no eyes; the fan is lowered to show it",
     "a bare yellowed grinning skull, one eye socket pierced clean through by an old sword wound",
     "the face is the round carved sound-hole of a lute: a dark hollow with strings stretched across it",
     "the head is a stump of melting candle wax with a burning wick on top, the features dripping down in wax runs",
     "a face of yellowed parchment skin, eyelids sewn shut with black thread, the mouth sealed with a red wax seal"],
    ["under the plumed hat a lion's face of rusted iron that is alive, with yellow animal eyes and a snarl",
     "a gaping enormous mouth: the jaw unhinged down to her chest with rows of small teeth, no eyes at all",
     "he lifts his ivory mask and under it there is a second identical ivory mask, its edge cracked and many small eyes peering from the crack",
     "a face of diamond-patterned porcelain, cracked, with several diamonds missing and only darkness behind them",
     "the beak is not a mask: it grows from his head, a bird skull face with grey feathered skin and small black bird eyes",
     "the three masks have fused into the flesh: one head with three noses and six eyes melted together"],
    ["the head is a burlap sack stuffed with straw, crude cross-stitched eyes and a stitched seam for a mouth",
     "the white face paint is running and smearing downwards, and under it there is no face, only blank wet white",
     "an impossibly wide fixed grin stretched from ear to ear full of gold teeth, the eyes tiny black pinpricks",
     "an unfinished face: one half fully drawn, the other half only a faint pencil outline on blank skin",
     "the head of a real swan on a long white neck, black bead eyes and a slightly open beak",
     "one single enormous eye fills his whole face, magnified behind the pince-nez"],
    ["a face of tarnished bronze like a bell, the mouth a round dark hole with a hanging clapper for a tongue",
     "the porcelain face has fallen away, showing brass clockwork gears and springs inside and one glass eye on a stalk",
     "the head is a cloud of floating shattered mirror shards around an empty space",
     "there is no head at all: the powdered wig floats a little above the empty collar",
     "a gaunt pale face with three wide open eyes in a row, all completely white with no pupils",
     "a soot-black face with two glowing ember eyes and a mouth that glows orange like a furnace door"],
    ["a face of tarnished chain mail with no features, only one narrow slot of darkness across the eyes",
     "two small crystal balls swirling with grey smoke where the eyes should be, the mouth sewn shut",
     "under the hood a face of rough grey stone split top to bottom by a deep crack",
     "the two dancers share one face between them: the sun twin has half a face of burnished gold, the moon twin half a pale chalk face, the missing halves dark",
     "his face is covered with overlapping old coins like fish scales, and his mouth is a narrow coin slot",
     "his face is a blank clock dial with no numerals, two real human eyes set into the dial and the clock hands crossing over the nose"],
    ["a huge theatre curtain mouth: the face opens like parted red curtains onto a dark little stage inside the head",
     "instead of a face one giant curled human ear, like a shell",
     "his face is the same smooth oval as the mirror mask but made of pale flesh, featureless, with faint seams around the edge",
     "her face is set with small mirror shards like scales, each shard showing a different staring eye",
     "an ancient mummified face under the ducal cap: dry brown skin tight over bone, lips shrunk back from the teeth",
     "the face is a blank sheet of skin ruled with five black music staff lines, with two black note heads for eyes"],
    ["several pairs of spectacles stacked one on another, the eyes behind them magnified to an enormous size, a tiny pursed mouth",
     "a real fox's head with russet fur, a long muzzle and a sly toothy grin",
     "the head is a smooth egg with a mouth on each side, one smiling and one frowning, and no eyes",
     "a face of wet unfinished grey clay with fingerprints pressed in, the features half-shaped and sliding down",
     "a face of cracked red lacquer with a heart-shaped hole in it glowing with embers",
     "under the lifted veil only a web of black lace stretched over darkness, two pale eyes caught in it like flies"],
]

BARE_NOTE = ("The attached image is a sheet of six masked characters. Redraw THE SAME SHEET: the same six characters in the same order, "
             "same costumes, poses, sizes and positions in the same 3 x 2 grid, on the same flat pure magenta (#FF00FF) background. "
             "The ONLY change: each character's carnival mask is gone (it may hang cracked from a hand or lie at their feet) and their TRUE face is revealed, "
             "which is frightening and inhuman. Each true face is described below and must be drawn exactly as described: "
             "every face is clearly different from the other five, no two use the same idea. "
             "Unsettling and eerie like an old cautionary engraving, not gory: no blood, no gore, no exposed organs. "
             "Each figure still has exactly two arms and five fingers on each hand.")


def bare_prompt(items, faces):
    listing = "\n".join(f"{i + 1}: {s} -> TRUE FACE: {f}." for i, (s, f) in enumerate(zip(items, faces)))
    return HEAD + BARE_NOTE + f"""
The six characters, left to right, top row first (what they wore -> what is under it):
{listing}

{STYLE.replace("People are carnival figures whose faces are covered by masks, each with exactly two arms and five fingers on each hand. ", "")}
{MAGENTA}"""


# Card frames per house: the same two blanks (light Mask side, dark Face side), each house with its own border motif.
HOUSE_FRAMES = {
    "h": ("the Harlequins (tempo and tricks)", "a border of small interlocking harlequin diamonds in alternating teal and dusty rose with tiny bells at the four corners",
          "deep teal-black card with a dusty-rose and gold harlequin diamond border"),
    "d": ("the Plague Doctors (sickness and cures)", "a thin border of dried herb sprigs and tiny glass phials, with a small beaked mask emblem at the top centre",
          "deep charcoal-olive card like waxed oilcloth with a tarnished bronze border of herb sprigs and phials and a small beaked mask emblem at the top centre"),
    "g": ("the Glassblowers (fragile glass)", "a border of small clear and amber glass beads strung on a thin gold wire, with a tiny blown-glass drop at each corner",
          "deep cobalt-blue-black card with a border of cobalt and amber glass beads on gold wire, tiny glass drops at the corners, faint hairline cracks in the corners"),
    "f": ("the Ferrymen (water and guard)", "a border of twisted tarred rope with a small iron mooring ring at each corner",
          "very dark lagoon-green card with a border of twisted pale rope, small iron rings at the corners and a faint engraved wave line along the bottom inside the border"),
    "p": ("the Puppeteers (strings and dolls)", "a thin border of carved dark wood like a puppet stage, with fine gold strings running down from small wooden control crosses at the two top corners",
          "deep crimson-black velvet card with a carved dark-wood puppet-stage border and fine gold strings hanging from small wooden crosses at the two top corners"),
    "s": ("the Cardsharps (cheats and stakes)", "a border like the edge of an old playing card: fine gold line with tiny suit pips (spade, heart, diamond, club) in the four corners",
          "deep bottle-green baize card with a fine gold border, tiny gold suit pips in the corners and a faint engraved card-back lattice inside the border edge"),
    "z": ("the Faceless (no reverse)", "a plain thin silver-grey border, completely smooth, with a small blank oval at the top centre",
          "smooth slate-grey card with a plain thin silver border and a small blank oval at the top centre"),
}


def frames_prompt(h):
    who, light, dark = HOUSE_FRAMES[h]
    return HEAD + f"""The attached image shows the current two blank playing-card fronts of a masquerade card game (light and dark side). Make a new version for the cards of {who}.
Image: two empty playing-card blanks side by side on a flat pure magenta (#FF00FF) background, EXACTLY the same size, shape, position and rounded corners as in the attached image, portrait 5:7, with a clear gap between them.
LEFT card: aged ivory paper with {light}.
RIGHT card: {dark}.
The border is narrow and stays close to the edge; the whole inside of each card is EMPTY, plain and flat (only a slight paper or cloth grain), no pictures, no symbols and no ornament in the middle, because text and an illustration go there.
Seen exactly from the front, flat, no perspective, no shadow on the background. No text, no letters, no numbers. Landscape 3:2.
{STYLE}"""


# Labels printed on the cards: the side seal, the type plaque and the name banner, for both sides.
KIT_CARD = [
    "a small horizontal cartouche label of creamy ivory enamel with a thin engraved old-gold rim and tiny rolled scroll ends on the left and right, plain empty middle",
    "the same small horizontal cartouche label in deep crimson enamel with a thin engraved gold rim and tiny rolled scroll ends, plain empty middle",
    "the same small horizontal cartouche label in dull pewter grey with a thin silver rim and tiny rolled scroll ends, plain empty middle",
    "a long thin horizontal name banner of aged ivory parchment with both ends folded back like a ribbon, a thin old-gold line along the top and bottom edges, plain empty middle",
    "the same long thin horizontal name banner in deep teal-black velvet with both ends folded back, a thin gold line along the top and bottom edges, plain empty middle",
    "a small narrow horizontal brass bar plaque with softly bevelled edges, a tiny rivet at each end and a dark patinated flat middle",
]


# Grand buttons for the first screen and round medallion buttons for the small duties.
KIT_BTN = [
    "a wide horizontal grand button plaque: deep crimson velvet middle framed by a thick carved old-gold baroque frame with small scrolls and a tiny mask ornament only at the left and right ends, plain empty velvet middle",
    "the same wide grand button plaque with a deep teal-black velvet middle and the same carved old-gold frame, plain empty middle",
    "a round button: a thick polished brass ring with fine engraving and four tiny rivets, a dark teal enamel disc inside, plain empty middle",
    "a small recessed rectangular well of dark walnut wood with a thin brass rim, plain empty dark middle",
]
# Emblems for buttons and counters.
ICONS_5 = [
    "a bold curved old-gold arrow pointing to the left (go back)",
    "a small wise owl wearing tiny round spectacles (the tutor, a lesson)",
    "a brass hand bell ringing, with two small sound curves (sound on)",
    "the same brass hand bell, silent, crossed by a thin dark line (sound off)",
    "a white goose quill pen crossed over a small open book (language)",
    "a neat pile of playing cards face down, their backs deep crimson with a thin gold pattern (the discard pile)",
]


# The Face side of every card: the same six pictures seen from the other side of the masquerade.
FACE_NOTE = ("The attached image is a sheet of six square card illustrations. Redraw THE SAME SHEET as its NIGHTMARE OTHERWORLD version: same 3 x 2 grid of square cells "
             "divided by thin straight ivory lines, and in every cell the same main subject in the same place and pose, so the card is still recognisable, "
             "but the whole picture is STRONGLY transformed so that the difference is obvious at the first glance:\n"
             "- the setting dissolves into an otherworld: a black-violet void or a drowned, rotting version of the room, pale cold green-white ghost light from below, "
             "drifting ash, faint pale eyes opening in the darkness, long distorted shadows that do not match their owners;\n"
             "- the subject itself is corrupted in its own way (each cell a different idea): hands become pale porcelain with cracks or bare bone, "
             "people show inhuman true faces (a void, a stitched smile, a doll face, an animal skull, too many eyes), "
             "objects grow eyes, teeth or tendrils, smoke and fabric take the shape of reaching hands or screaming faces, metal is tarnished black, flames burn cold pale green;\n"
             "- colours: drained and cold, mostly ink black, deep violet and bone white, with sickly green-white glow and only small touches of dull old gold.\n"
             "Eerie and frightening like a page from an old occult engraving, but not gory: no blood, no gore, no exposed organs. "
             "Keep each picture readable at thumbnail size with one clear main subject. People still have exactly two arms and five fingers on each hand.")


def face_prompt(subjects):
    listing = "\n".join(f"{i + 1}: {s}." for i, s in enumerate(subjects))
    style = STYLE.replace("A muted, faded palette only: deep teal night blue, dusty rose, old gold and ochre, ivory, soft charcoal; warm lantern or candle light against a cool night.",
                          "A drained, cold palette: ink black, deep violet, bone white, sickly pale green glow, small touches of dull old gold.").replace(
        "People are carnival figures whose faces are covered by masks, each with exactly two arms and five fingers on each hand. ", "")
    return HEAD + FACE_NOTE + f"""
The six pictures, left to right, top row first, showed:
{listing}

{style}"""


# One vignette per encounter in the corridors, six per sheet in events.json order (cut.py: art/events/<id>.png).
EVENT_ART = {
    "gallery": "a long gallery hung with gilded mirrors, each reflecting a masked figure, and at the very end one mirror covered with a dark cloth",
    "dice": "a man in an owl mask sitting under a staircase, shaking a leather dice cup over a small barrel top with two ivory dice",
    "lostmask": "a black domino half-mask with a torn ribbon lying on marble steps, light and silhouettes of dancers from an open door above",
    "fountain": "a quiet inner courtyard fountain at night with dark water, many carnival masks glinting at the bottom",
    "maskmaker": "an old mask-maker at a window mending a cracked white mask with needle and thread, tools and a small sharp object on the sill",
    "note": "a page boy holding out a silver tray with a single folded letter sealed with red wax",
    "vertep": "a painted wooden puppet-theatre box in a wall niche, small puppets on its stage, an old puppeteer's hand resting on top",
    "gilder": "a gilder's workbench with thin sheets of gold leaf, a soft brush and a half-gilded playing card, a candle",
    "lace": "a young lacemaker at a window with bobbins on a round lace pillow, lace growing like frost",
    "gondola": "a black gondola without a gondolier rocking at canal steps at night, a lantern and a folded paper on its seat",
    "cardtable": "three figures in identical white masks sitting at a card table with an empty fourth chair pulled out",
    "dancehall": "a small hall where masked couples whirl in a fast mazurka, skirts flying, candles flickering",
    "library": "library shelves where the books stand spines inward, folded notes sticking out between them, a candle",
    "challenge": "a cavalier in a lion mask blocking a corridor, his gloved hand throwing down a glove onto the floor",
    "maze": "a narrow maze of standing mirrors, a masked figure reflected many times, one reflection turned the other way",
    "confessor": "a dark wall niche with an iron grille, a shadowy masked face whispering behind it, a candle stub",
    "fireworks": "a palazzo balcony over a lagoon at night, rockets and a tub of fireworks with a smouldering fuse, no one there",
}


# The faces the Master offers a winner: each one worn for a hundred years by someone before you. One per win.
FACE_GIFT_NOTE = ("Each cell is a head-and-shoulders portrait of ONE bare human face without any mask, seen from the front, "
                  "large and centred in an old oval painted portrait vignette that fades into a dark teal-black background. "
                  "Every face is anxious and quietly unsettling: eyes a little too wide and wet, looking straight at the viewer as if asking for help, "
                  "skin pale like old wax, a faint thin seam or stitch line running along the hairline and jaw as if the face was taken off and put back on. "
                  "Uneasy and eerie, not gory: no blood, no wounds, no gore. All faces are different people of different ages; no two alike.")
FACE_GIFTS = [
    ["a young woman with dark ringlets, her lips pressed tight, a single tear frozen on her cheek",
     "an old man with a grey beard, eyebrows raised in alarm, his mouth half open as if mid-word",
     "a plump middle-aged woman forcing a polite smile while her eyes are terrified",
     "a thin young man with sunken cheeks, chewing his lower lip, staring sideways at something behind the viewer",
     "a girl of about twelve with a pale serious face and huge dark eyes, too calm",
     "a bald man with a sweaty forehead and a twitching smile that is too wide"],
    ["an elderly lady in a lace cap, her eyes red from no sleep, lips trembling",
     "a handsome young cavalier whose face has gone slack and empty, eyes unfocused and staring",
     "a woman with powdered skin cracking like old paint, a fixed smile and worried eyes",
     "a gaunt scholar with round spectacles, one lens cracked, pupils tiny with fear",
     "a red-haired youth with freckles, his eyebrows knitted, sweat on his temples, holding his breath",
     "a heavy-lidded old woman with a long nose, looking up from under her brows suspiciously"],
    ["a young man with a perfect wax-like face and eyes that look in slightly different directions",
     "a dark-skinned woman with a high collar, jaw clenched, staring with silent dread",
     "an old sailor with a weathered face, mouth sewn into a faint line by the seam, eyes pleading",
     "a pale woman with her hair pinned up, smiling sweetly while her eyes are full of tears",
     "a boy with an anxious frown, his face slightly too small for his head, the seam visible around it",
     "a face of the Master's age-old guest: a man of no clear age, a long tired face, eyes hollow and very old"],
]


def jobs():
    cards = json.loads((ROOT / "data" / "cards.json").read_text(encoding="utf-8"))
    out = {}
    for i in range(0, len(cards), 6):
        out[f"cards_{i // 6}"] = (cards_prompt([c["art"] for c in cards[i:i + 6]]), i > 0)
        out[f"face_{i // 6}"] = (face_prompt([c["art"] for c in cards[i:i + 6]]), OUT / f"cards_{i // 6}.png")
    out["foes_0"] = (grid_prompt("six characters of a masquerade card game", 3, 2, FOES_0, FIG), True)
    out["foes_1"] = (grid_prompt("six characters of a masquerade card game", 3, 2, FOES_1, FIG), True)
    out["relics"] = (grid_prompt("fifteen small treasure objects", 5, 3, RELICS, "Each is a single object, drawn large and simple. Landscape 3:2."), True)
    out["icons"] = (grid_prompt("twenty-four small emblem icons", 6, 4, ICONS,
                                "Each icon is a simple bold emblem in old gold and ivory with a dark ink outline, readable at 32 pixels, no circle or plate behind it. Landscape 3:2."), True)
    out["kit_0"] = (grid_prompt("six interface parts for a masquerade card game", 2, 3, KIT_0, KIT_NOTE), True)
    out["kit_1"] = (grid_prompt("six interface parts for a masquerade card game", 3, 2, KIT_1, KIT_NOTE), True)
    for n, items in ((2, FOES_2), (3, FOES_3), (4, FOES_4), (5, FOES_5)):
        out[f"foes_{n}"] = (grid_prompt("six characters of a masquerade card game", 3, 2, items, FIG), True)
    out["crew"] = (grid_prompt("eight puppets and dolls of a masquerade card game", 4, 2, CREW, CREW_NOTE), True)
    out["people"] = (grid_prompt("six characters of a masquerade card game", 3, 2, PEOPLE, FIG), True)
    out["relics2"] = (grid_prompt("fifteen small treasure objects", 5, 3, RELICS_2, "Each is a single object, drawn large and simple. Landscape 3:2."), True)
    out["icons2"] = (grid_prompt("twenty-four small emblem icons", 6, 4, ICONS_2,
                                 "Each icon is a simple bold emblem in old gold and ivory with a dark ink outline, readable at 32 pixels, no circle or plate behind it. Landscape 3:2."), True)
    for k, (v, ref) in SCENES_2.items():
        out[k] = (scene_prompt(v), OUT / f"{ref}.png" if ref else True)
    for k, v in STORY.items():
        out[k] = (scene_prompt(v + " People only as described."), (OUT / "bg_story2.png" if k == "bg_story6" else OUT / "bg_story_guests.png") if k[-1].isdigit() else True)
    out["foes_6"] = (grid_prompt("six characters of a masquerade card game", 3, 2, FOES_6, FIG), True)
    out["relics3"] = (grid_prompt("six small treasure objects", 3, 2, RELICS_3, "Each is a single object, drawn large and simple. Landscape 3:2."), True)
    out["icons3"] = (grid_prompt("six small emblem icons", 3, 2, ICONS_3,
                                 "Each icon is a simple bold emblem in old gold and ivory with a dark ink outline, readable at 32 pixels, no circle or plate behind it. Landscape 3:2."), True)
    out["kit_btn"] = (grid_prompt("four interface buttons for a masquerade card game", 2, 2, KIT_BTN, KIT_NOTE), True)
    out["icons5"] = (grid_prompt("six small emblem icons", 3, 2, ICONS_5,
                                 "Each icon is a very simple bold emblem with a thick dark ink outline and few details, readable at 24 pixels, no circle or plate behind it. Match the style of the attached icons. Landscape 3:2."), OUT / "icons4.png")
    out["seals"] = (grid_prompt("six round cameo seals", 3, 2, SEALS,
                                "Each seal is a perfect circle drawn large and very simple, readable at 20 pixels: bold shapes, strong contrast between the field and the emblem, a thick dark outline round the gold rim. Match the style of the attached icons. Landscape 3:2."), OUT / "icons4.png")
    out["icons4"] = (grid_prompt("six small emblem icons", 3, 2, ICONS_4,
                                 "Each icon is a very simple bold emblem with a thick dark ink outline and few details, readable at 16 pixels, no circle or plate behind it. Match the style of the attached icons. Landscape 3:2."), OUT / "icons.png")
    for n, items in enumerate((FOES_0, FOES_1, FOES_2, FOES_3, FOES_4, FOES_5, FOES_6)):
        out[f"bare_{n}"] = (bare_prompt(items, BARE_FACES[n]), OUT / f"foes_{n}.png")
    evs = [e["id"] for e in json.loads((ROOT / "data" / "events.json").read_text(encoding="utf-8"))]
    evs = evs + [evs[0]] * (-len(evs) % 6)
    for n in range(0, len(evs), 6):
        out[f"events_{n // 6}"] = (cards_prompt([EVENT_ART[e] for e in evs[n:n + 6]]), True)
    for n, items in enumerate(FACE_GIFTS):
        out[f"gifts_{n}"] = (cards_prompt(items).replace("Subjects, left to right", FACE_GIFT_NOTE + "\nSubjects, left to right").replace(
            "People are carnival figures whose faces are covered by masks, each with exactly two arms and five fingers on each hand. ", ""), True)
    out["kit_card"] = (grid_prompt("six small label pieces for the cards of a masquerade card game", 3, 2, KIT_CARD, KIT_NOTE), True)
    for h in HOUSE_FRAMES:
        out[f"frames_{h}"] = (frames_prompt(h), OUT / "frames.png")
    for k, v in SCENES.items():
        out[k] = (HEAD + REF + "Image: " + v + "\n\n" + STYLE if k in ("host", "frames") else scene_prompt(v), True)
    out["splash"] = (HEAD + REF + "Image: " + SPLASH + "\n\n" + STYLE, True)
    return out


# The boot splash: one emblem centred on a flat field, so the engine can show it on any screen
# with the same colour round it (application/boot_splash/bg_color).
SPLASH = ("the boot splash emblem of a masquerade card game about masks with two sides. In the exact centre, a single ivory "
          "carnival half-mask seen straight from the front, perfectly symmetrical, with two dusty-rose silk ribbons hanging and curling "
          "gently below it, and a thin old-gold engraved oval wreath of simple laurel leaves around the mask. The left half of the mask "
          "is lit warm by candle light, the right half lies in cool teal shadow. The emblem takes about the middle 55% of the width. "
          "Everything around the emblem is an even, flat, plain deep night-teal field (#13262B) with only the faint paper grain, "
          "no scenery, no vignette, no frame at the edges, so the image can be extended by a flat colour. Portrait 9:16.")


JOBS = jobs()


def image_of(output):
    m = re.search(r"session id:\s*([0-9a-f-]+)", output)
    if not m:
        return None
    pngs = sorted((GEN / m.group(1)).glob("*.png"), key=lambda p: p.stat().st_mtime)
    return pngs[-1] if pngs else None


def run(name):
    prompt, ref = JOBS[name]
    dst = OUT / f"{name}.png"
    if dst.exists():
        print("skip", name, flush=True)
        return
    cmd = [shutil.which("codex.cmd") or "codex", "exec", "--skip-git-repo-check", "--sandbox", "read-only"]
    if isinstance(ref, Path):
        cmd += ["-i", str(ref)]
    elif ref:
        cmd += ["-i", str(STYLE_REF)]
    cmd += ["-"]
    r = subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", errors="replace", capture_output=True, cwd=str(ROOT))
    p = image_of((r.stdout or "") + (r.stderr or ""))
    if p is None:
        print("FAIL", name, (r.stdout or "")[-400:], (r.stderr or "")[-400:], flush=True)
        return
    shutil.copy(p, dst)
    print("ok", name, flush=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    want = sys.argv[1:] or list(JOBS)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(run, want))


if __name__ == "__main__":
    main()
