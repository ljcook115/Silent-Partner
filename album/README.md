# Winding Up

*Music from Silent Partner.* "Winding up" is the legal term for ending a partnership. It is also what lifts and nerves do.

## The idea

Ostrander Pike had five founders, and the fifth was written out. So the album has one tune, five notes long, and **the fifth note is always missing**.

The tune is four notes that lean hard on a fifth: in F minor, A♭ C D♭ G, and then a hole where the F should be. Every track carries it, and the tune never gets its last note. Each track fills the hole with something else: silence, a crowd shouting, a dialled digit. The credits are the only place it is finished.

Three rules keep it sounding like this game and not like any dark club record:

1. **Everything is office equipment or a wronged person.** Phone lines, ticker machines, trading bells, lift chimes, a stadium organ, breathing. All synthesised, no samples.
2. **The phone is an instrument.** A real dial tone is an F and an A, so it is F major. Most of the album is in F minor. The line going sour as the A slides down to A♭ is the sound of the contract starting.
3. **Fives against fours.** The tune also runs as a five-step machine pattern over four-beat bars, so loops drift and never sit in the same place twice.

## Tracks

| # | Title | bpm | Key | Where it plays | Idea |
| --- | --- | --- | --- | --- | --- |
| 1 | Whereas | 92 | F minor | Title screen | A dial tone in an empty lobby. The tune, one note per bar, on a voice you can't make out |
| 2 | Please Hold | 80 | F major | Lift between floors | The same tune as polite hold music. It decays a little more every floor you climb |
| 3 | **Closing** | 128 | F minor | Floors | Dial four digits, never the fifth. The game's first track grown to full length |
| 4 | Golden Parachute | 130 | G minor | The Salesman | Glossy and fast, with the ground getting closer. From the game's `parachute` |
| 5 | Material Misstatement | 118 | D minor | The Widower | An adding machine keeps time under a piano that won't balance. The quietest rage on the record |
| 6 | Repossession | 100 | C minor | The Collector | Slow, heavy, limping. The bass speaks through a mechanical throat |
| 7 | **Opening Bell** | 124 shuffle | E minor, then F minor | The Broker | The mascot's stadium organ, distorted, over a stomp. The crowd shouts in the fifth note's place |
| 8 | Hostile | 134 | E♭ minor | Combat | No tune until the last minute, only its rhythm, as a weapon. From the game's `hostile` |
| 9 | Written Off | free | F minor | Death | Under a minute. The tune backwards, the tape running down |
| 10 | The Fifth Signature | 128 | F minor, ending in F major | Credits | Every track's version of the tune in turn, and at the very end the fifth note |

Bold tracks are finished. The rest wait on which direction to take.

## The two finished tracks

**Closing**, built from the game's `closing` loops: the same bass line, pluck, acid line and chords, with a new melody and a full arrangement.

| Time | What happens |
| --- | --- |
| 0:00 | Dial tone, four digits, one ring |
| 0:15 | Kick and rolling bass, opening up |
| 1:00 | The tune, sung by the voice on the line |
| 1:45 | First drop: acid and stabs |
| 2:15 | Breakdown on electric piano. The tune alone, then silence where the fifth note belongs |
| 2:45 | Second drop: everything |
| 3:15 | Taken apart. The line goes dead |

**Opening Bell**, new.

| Time | What happens |
| --- | --- |
| 0:00 | An empty arena: far-off organ, a murmuring trading pit, a bull breathing |
| 0:15 | The bell. Stomp and riff |
| 0:46 | The organ takes the tune, the crowd fills the hole |
| 1:52 | Breakdown: the shuffle turns into a slow fairground waltz |
| 2:23 | The ballpark build, the organ climbing a step a bar |
| 2:39 | Last chorus, a step higher. The market is up |
| 3:17 | The market is not up |

## Rebuilding

`album/make_album.ps1` renders everything here. `-only closing` does one track, `-solo lead` renders one instrument by itself.

| File | What it holds |
| --- | --- |
| `Studio.cs` | Mixer, reverbs, echo, mastering and measurements |
| `Voices.cs` | Every instrument |
| `Closing.cs`, `OpeningBell.cs` | The songs: notes, sections and levels |

It uses the filters and oscillators in `tools/Synth.cs` and the equaliser in `tools/Meter.cs`. Godot ignores this folder, so nothing here ends up in the game.
