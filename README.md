<div align="center">

<img src="docs/logo.png" width="96" alt="Guise" />

# Guise

### A card roguelike at a masquerade that never ends: three nights to win your face back

[Website](https://bigdevwhale.github.io/stillcraft/apps/guise/) · [Download APK](https://github.com/bigdevwhale/guise/releases/latest/download/Guise.apk) · [Русский](README.ru.md) · [Changelog](CHANGELOG.md)

</div>

A city on the water has been holding the same carnival for a hundred years. At the door every guest gives up their face to the Master of Ceremonies and gets a guise instead. You want yours back, and the only way out is through three nights of the ball.

No ads, no purchases, no internet.

<p align="center">
<img src="docs/screenshots/en/1-battle.png" width="160" alt="A duel">
<img src="docs/screenshots/en/2-card.png" width="160" alt="A card up close: Mask and Face">
<img src="docs/screenshots/en/3-houses.png" width="160" alt="Choosing a House and an ally">
<img src="docs/screenshots/en/4-shop.png" width="160" alt="The mask-maker's shop">
<img src="docs/screenshots/en/5-event.png" width="160" alt="An encounter in the corridor">
</p>

## How it plays

- **Every card has two sides.** The Mask is steady, the Face is sharp and often conditional. A played card goes to the discard **flipped**, so it comes back on its other side next time round. Once a turn you can flip a card in hand for free.
- **Flair.** Alternate Mask and Face and every number on your cards grows within the turn. Composure rewards the opposite: three cards of the same side in a row make the third one cheaper.
- **Foes wear guises too.** A masked guest is polite and predictable. Break their Poise and the guise falls: they lose a turn and take 50% more damage, but turn dangerous. Unmask early or keep them masked: every House prefers something different.
- **Six Houses and a secret seventh.** Harlequins, Plague Doctors, Glassblowers, Gondoliers, Puppeteers and Card Sharps, each with its own way of using the flip. A run takes a main House and an ally. Three Houses are open from the start, the rest open as you play, and the Faceless open up through the story.
- **Three nights.** A map with forks: duels, dangerous guests, encounters in the corridors, the mask-maker's shop, the balcony to rest or improve a card, and a host of the night at the end, with rules of their own.
- **Between runs.** House mastery adds new cards to your rewards, fifteen Circles of the ball add one rule each, one card from a winning run can be kept as a memento, and the album in the Palazzo collects cards, guests and curios.
- **A mystery.** Twelve notes are hidden at the ball. Who is the Master of Ceremonies, and what happened to those who won before you? Nine notes open another way out.
- **Numbers:** 192 cards, 39 guests including 9 hosts of the night, 36 curios, 17 encounters, a daily ball and a ball by invitation with your own seed and rules.
- **English and Russian.**

## Build

Godot 4.5.1 (GL Compatibility), portrait. Open `project.godot` in the editor, or run the checks headless:

```
godot --headless --path . -s tests/rules.gd                         # battle rules
godot --path . --resolution 540x1170 -s tests/screens.gd             # plays a run, screenshots to build/screens
godot --headless --path . --export-debug Android build/Guise.apk      # debug APK
```

Pictures come from `tools/gen_art.py` (prompts) and `tools/cut.py` (cuts the sheets). Package id: `app.guise` (`app.stillcraft.guise` in the Google Play bundle). Pushing a `v*` tag builds a signed APK and AAB in GitHub Actions and publishes a release with the notes from `CHANGELOG.md`.

The APK is a Gradle build, so the Android launch screen shows no icon before the boot splash: unzip `android_source.zip` from the 4.5.1 export templates into `android/build`, then run `python tools/android_splash.py` (the release workflow does both).

Part of [StillCraft](https://bigdevwhale.github.io/stillcraft/), small free apps without ads.

## License

MIT. Font: Alegreya (SIL OFL). Pictures were made with the help of a neural network; prompts are in `tools/gen_art.py`.
