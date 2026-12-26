# Winding Up

*Music from Silent Partner.* "Winding up" is the legal term for ending a partnership. It is also what lifts and nerves do. Ten tracks, 31 minutes.

## The idea

Ostrander Pike had five founders, and the fifth was written out. So the album has one tune, five notes long, and **the fifth note is always missing**.

The tune is four notes that lean hard on a fifth: in F minor, A♭ C D♭ G, and then a hole where the F should be. Every track carries it, and the tune never gets its last note. Each track fills the hole with something else: silence, a crowd shouting, a dialled digit. The credits are the only place it is finished.

Three rules keep it sounding like this game and not like any dark club record:

1. **Everything is office equipment or a wronged person.** Phone lines, adding machines, trading bells, lift chimes, knuckles on a door, breathing. All synthesised, no samples.
2. **The phone is an instrument.** A real dial tone is an F and an A, so it is F major. Most of the album is in F minor. The line going sour as the A slides down to A♭ is the sound of the contract starting.
3. **Fives against fours.** The tune also runs as a five-step machine pattern over four-beat bars, so loops drift and never sit in the same place twice.

The sound follows Closing: cold, driving and hypnotic. Opening Bell is the one loud, unhinged track, because The Broker is.

## Tracks

| # | Title | Length | bpm | Key | Where it plays | What happens |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Whereas | 2:42 | 92 | F minor | Title screen | A dial tone in an empty lobby. A voice sings one note a bar, so each phrase is five bars long and the fifth is empty. The machine starts up behind it, and at the end the lift arrives |
| 2 | Please Hold | 2:11 | 80 | F major, going sour | Lift between floors | Polite hold music on a wearing tape. The next floor pounds underneath at its own speed, three beats to the music's two, until the doors open |
| 3 | Closing | 3:36 | 128 | F minor | Floors | Dial four digits, never the fifth. The game's first track grown to full length |
| 4 | Golden Parachute | 3:23 | 130 | G minor | The Salesman | From the game's `parachute`. A chord that falls for ever without getting lower. At 2:27 the parachute opens. At 3:12 it doesn't |
| 5 | Material Misstatement | 3:38 | 118 | D minor | The Widower | A piano figure fifteen steps long in bars of sixteen, so the ledger slips by one every bar. An adding machine keeps time: four figures, then the lever, except at the end |
| 6 | Repossession | 3:22 | 100 | A minor | The Collector | He limps, breathes through a machine and knocks four times. The bass sings the tune through its throat |
| 7 | Opening Bell | 3:32 | 124 shuffle | E minor, then F minor | The Broker | The mascot's stadium organ, distorted, over a stomp. The crowd shouts in the fifth note's place |
| 8 | Hostile | 3:31 | 134 | E♭ minor | Combat | From the game's `hostile`. The tune is only a rhythm, four blows and a gap, until the notes arrive at 2:37. The engaged tone is the alarm |
| 9 | Written Off | 0:47 | 64 | F minor | Death | The floor's music is stopped by hand, the heart goes on for a little, the tune plays backwards. The number you have dialled is not in service |
| 10 | The Fifth Signature | 4:26 | 128 | F minor, ending in F major | Credits | Everyone signs in turn: piano, lift, organ, throat, fall. At 3:14 somebody dials the fifth digit |

## In the game

`Loops.cs` cuts the same songs into the six layers `scripts/sound.gd` fades with the fighting, so a changed note reaches both. `tools/make_audio.ps1 -music` writes them to `audio/`.

| Where | Music |
| --- | --- |
| Title screen | Whereas |
| Calls in the lift | Please Hold. The tape is more worn on every floor, and the next floor gets closer while you talk |
| Floors 1 and 8 | Closing |
| Floors 2, 7 and 10 | The theme of whoever you are playing |
| Floors 3 and 9 | Hostile |
| Floors 4, 5 and 6 | The other three themes |
| Floor 11 | The Fifth Signature, starting under the last call. The only place in the game where the tune is finished |
| After that | The same ten again |
| Death | The music is stopped by hand, then Written Off plays once |

Sneaking brings up the dark layer, fighting the lead. The lead is sixteen bars long and the rest eight, so the tune arrives every other time round.

## Rebuilding

`album/make_album.ps1` renders all ten here in about two minutes. `-only closing` does one track, `-solo lead` renders one instrument by itself. The short names are at the top of the script. Rendered tracks are large and always come out identical, so git ignores new ones.

| File | What it holds |
| --- | --- |
| `songs/` | One file per track: notes, sections and levels |
| `Rig.cs` | The tone and level each instrument starts from, and shorthand for writing parts |
| `Voices.cs` | Every instrument |
| `Studio.cs` | Mixer, reverbs, echo, mastering and measurements |
| `Loops.cs` | The game's version of every track: which instruments go in which layer |

It uses the filters and oscillators in `tools/Synth.cs` and the equaliser in `tools/Meter.cs`. Godot ignores this folder: the game only ever sees `audio/`.
