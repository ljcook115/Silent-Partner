// Who is in the game: body, face, clothes and hair for every character. Shapes are 0..1 amounts of
// the files in tools/human/targets. Styles lists the haircuts the player can choose between; how each grows is in Groom.cs. Clothes list the garment, then "piece:slot" pairs.
using System;
using System.Collections.Generic;
using System.IO;

public static partial class Human {
    static Dictionary<string, double> F(params object[] a) { Dictionary<string, double> d = new Dictionary<string, double>(); for (int i = 0; i < a.Length; i += 2) d[(string)a[i]] = Convert.ToDouble(a[i + 1]); return d; }
    static string[] W(params string[] a) { return a; }
    static readonly string[] SUIT3 = W("toigo_male_suit_3", "0:4", "1:5", "2:2", "3:3", "4:2", "5:2", "6+:15");
    static readonly string[] FEM = W("toigo_female_suit_2", "0:4", "1:5", "2:2", "3:3", "4:2", "5:2", "6+:15");
    static readonly string[] DOUBLE = W("toigo_male_double-breasted_suit", "0:5", "1:4", "2:2", "3:3", "4:2", "5:2", "6:2", "7+:15");
    static readonly string[] FIELD = W("male_casualsuit05", "0:4", "3:4", "1:5", "2:2");
    static readonly string[] SHOES = W("shoes04", "0+:6"), EYES = W("high-poly", "0+:9"), LASHES = W("eyelashes02", "0+:14");

    static List<Person> Cast() {
        List<Person> c = new List<Person>();
        c.Add(new Person { Name = "player_suit", Height = 1.84, Age = 41, Muscle = .58, Weight = .42, Ideal = .7, Styles = W("long", "slick", "curtain", "knot", "pony", "side"), Beard = "full", Extra = "tie", Slim = .17, Fine = true,
            Face = F("torso/measure-shoulder-dist-decr", .6, "cheek/l-cheek-bones-incr", .5, "cheek/l-cheek-volume-decr", .45, "chin/chin-width-incr", .25, "nose/nose-hump-incr", .2, "nose/nose-scale-vert-incr", .25, "head/head-rectangular", .35, "eyebrows/eyebrows-trans-down", .4, "eyebrows/eyebrows-angle-down", .7, "eyes/l-eye-height2-decr", .4, "forehead/forehead-temple-decr", .2, "mouth/mouth-scale-horiz-incr", .15),
            Wear = { SUIT3, SHOES, EYES, LASHES, W("eyebrow009", "0+:10") } });
        c.Add(new Person { Name = "player_red", Height = 1.82, Age = 31, Muscle = .60, Weight = .38, Ideal = .85, Styles = W("quiff", "tousle", "mohawk", "mullet", "curtain", "buzz"), Beard = "goatee", Slim = .32, Fine = true,
            Face = F("torso/measure-shoulder-dist-decr", .6, "chin/chin-width-incr", .45, "chin/chin-jaw-drop-incr", .25, "chin/chin-prominent-incr", .3, "cheek/l-cheek-bones-incr", .35, "head/head-square", .45, "mouth/mouth-lowerlip-volume-incr", .35, "mouth/mouth-upperlip-volume-incr", .2, "nose/nose-width2-decr", .2, "eyes/l-eye-height2-decr", .25),
            Wear = { FIELD, W("shoes01", "0+:6"), EYES, LASHES, W("eyebrow001", "0+:10"), W("spamrakuen_sagerfrogs_glasses_01", "0:12", "1:12", "2:12", "3:11", "4:11", "5+:12") } });
        c.Add(new Person { Name = "player_coat", Height = 1.86, Age = 44, Muscle = .68, Weight = .50, Ideal = .5, Cauc = .35, Afr = .35, Asian = .3, Styles = W("coil", "afro", "locs", "fade", "mohawk", "buzz"), Beard = "stubble", Extra = "coat", Slim = .28, Fine = true,
            Face = F("torso/measure-shoulder-dist-decr", .4, "cheek/l-cheek-bones-incr", .45, "head/head-square", .3, "chin/chin-width-incr", .3, "eyebrows/eyebrows-trans-down", .3, "eyebrows/eyebrows-angle-down", .8, "nose/nose-width3-incr", .2, "neck/neck-scale-horiz-incr", .3),
            Wear = { FIELD, W("shoes03", "0+:6"), EYES, LASHES, W("eyebrow010", "0+:10") } });
        c.Add(new Person { Name = "player_bull", Height = 1.85, Age = 29, Muscle = .72, Weight = .46, Ideal = .7, Style = "", Slim = .26, Fine = true,
            Face = F("torso/measure-shoulder-dist-decr", .4, "neck/neck-scale-horiz-incr", .3), Wear = { FIELD, W("shoes03", "0+:6"), EYES } });
        // Building security
        c.Add(new Person { Name = "guard_a", Height = 1.80, Age = 34, Muscle = .62, Weight = .52, Ideal = .4, Style = "crop", Beard = "stubble", Face = F("torso/measure-shoulder-dist-decr", .4, "head/head-square", .5, "chin/chin-width-incr", .5, "nose/nose-width3-incr", .3, "nose/nose-hump-incr", .4), Wear = { SUIT3, SHOES, EYES, LASHES, W("eyebrow003", "0+:10") } });
        c.Add(new Person { Name = "guard_b", Height = 1.83, Age = 38, Muscle = .66, Weight = .54, Ideal = .5, Cauc = 0, Afr = 1, Style = "coil", Beard = "goatee", Face = F("torso/measure-shoulder-dist-decr", .4, "cheek/l-cheek-bones-incr", .4, "head/head-oval", .3), Wear = { DOUBLE, SHOES, EYES, LASHES, W("eyebrow010", "0+:10") } });
        c.Add(new Person { Name = "guard_c", Height = 1.76, Age = 31, Muscle = .56, Weight = .46, Ideal = .6, Cauc = 0, Asian = 1, Style = "side", Face = F("torso/measure-shoulder-dist-decr", .3, "chin/chin-triangle", .3, "cheek/l-cheek-bones-incr", .3), Wear = { SUIT3, SHOES, EYES, LASHES, W("eyebrow001", "0+:10") } });
        c.Add(new Person { Name = "guard_d", Height = 1.71, Age = 33, Muscle = .58, Weight = .44, Ideal = .8, Woman = true, Style = "pony", Slim = .08, Face = F("cheek/l-cheek-bones-incr", .4, "mouth/mouth-lowerlip-volume-incr", .2, "nose/nose-scale-horiz-decr", .3), Wear = { FEM, SHOES, EYES, LASHES, W("eyebrow005", "0+:10") } });
        c.Add(new Person { Name = "guard_e", Height = 1.79, Age = 52, Muscle = .55, Weight = .68, Ideal = .2, Style = "tousle", Beard = "full", Face = F("torso/measure-shoulder-dist-decr", .3, "head/head-round", .5, "nose/nose-volume-incr", .5, "neck/neck-double-incr", .4), Wear = { DOUBLE, SHOES, EYES, LASHES, W("eyebrow008", "0+:10") } });
        c.Add(new Person { Name = "heavy", Height = 1.92, Age = 36, Muscle = .95, Weight = .62, Ideal = .3, Style = "", Extra = "vest", Slim = .20, Face = F("head/head-square", .5), Wear = { FIELD, W("shoes03", "0+:6"), EYES, W("toigo_gloves_short", "0+:7"), W("culturalibre_motorcycle_helmet", "0:13", "1:11") } });
        c.Add(new Person { Name = "elite_a", Height = 1.86, Age = 47, Muscle = .66, Weight = .40, Ideal = .8, Style = "slick", Beard = "goatee", Face = F("torso/measure-shoulder-dist-decr", .5, "cheek/l-cheek-bones-incr", .8, "cheek/l-cheek-volume-decr", .6, "nose/nose-scale-vert-incr", .4, "nose/nose-hump-incr", .3, "eyebrows/eyebrows-angle-down", .5), Wear = { SUIT3, SHOES, EYES, LASHES, W("toigo_gloves_short", "0+:7"), W("eyebrow009", "0+:10") } });
        c.Add(new Person { Name = "elite_b", Height = 1.77, Age = 35, Muscle = .64, Weight = .38, Ideal = .9, Woman = true, Cauc = .3, Asian = .7, Style = "slick", Slim = .08, Face = F("cheek/l-cheek-bones-incr", .7, "chin/chin-triangle", .4, "eyebrows/eyebrows-angle-down", .5), Wear = { FEM, SHOES, EYES, LASHES, W("toigo_gloves_short", "0+:7"), W("eyebrow005", "0+:10") } });
        c.Add(new Person { Name = "target_a", Height = 1.75, Age = 63, Muscle = .35, Weight = .86, Ideal = .1, Style = "pomp", Beard = "", Slim = .08, Face = F("head/head-round", .7, "neck/neck-double-incr", .7, "nose/nose-volume-incr", .6, "cheek/l-cheek-volume-incr", .5), Wear = { DOUBLE, W("shoes01", "0+:6"), EYES, LASHES, W("eyebrow008", "0+:10"), W("spamrakuen_sagerfrogs_glasses_03", "0:12", "1:12", "2:12", "3:12", "4:12", "5:11", "6:11", "7+:12") } });
        c.Add(new Person { Name = "target_b", Height = 1.81, Age = 58, Muscle = .45, Weight = .55, Ideal = .5, Style = "side", Beard = "full", Slim = .10, Face = F("cheek/l-cheek-bones-incr", .3, "head/head-oval", .5, "nose/nose-hump-incr", .4), Wear = { SUIT3, W("shoes01", "0+:6"), EYES, LASHES, W("eyebrow003", "0+:10") } });
        return c;
    }
    public static void All(string src, string dir, string only) { Src = src; foreach (Person p in Cast()) if (only == "" || p.Name.Contains(only)) Build(p, dir); }
}
