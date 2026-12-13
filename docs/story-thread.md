# Story thread: Deniz's list

**Status:** draft for review (revision 3). Built so far: the cheesecake café, and
Gizem with her legends and the paper glider. Deniz's list isn't built yet.

**What changed in revision 3**

- Simit moves from Galata to **Eminönü**, the second district we build, next to
  Yeni Mosque. Hasan amca and Susam go with it.
- Galata gets a new local character: **Gizem**, the tower guide, who tells the
  tower's two legends.
- Galata's treat is now the **San Sebastian cheesecake** café.
- **Galata Bridge** is a walk of its own, in first person like the jet bridge,
  with the fishermen, the view and balık ekmek.

## The problem

Right now the layover is a set of places and tip cards with nothing linking them.
You see the tower, you get a fact card, you pass the simit cart and get a toast.
There is no reason to go from one spot to the next.

## The fix in one line

For players who have time to leave the airport, a friend who grew up in Istanbul
texts a list of things to do for her. The list is why you go to each place, and
each item you finish gets a reply from her. The tips come from that friend, not
from an info card.

## Who sends the list: Deniz

- **Deniz** grew up in Istanbul and knows the whole city, from Galata to
  Sultanahmet and across the water to Kadıköy. She moved abroad for work years ago
  and hasn't been home for a long time.
- She's the player's friend. It doesn't matter where they met. A friend works for
  any player, Turkish or not, and it matches where the game came from (friends who
  aren't Turkish asking "what should I do on my IST layover?").
- **She's the guide for the whole city, not one neighbourhood.** Every city level
  (Galata Tower, the Blue Mosque, Hagia Sophia, the bazaars, the ferry, Kadıköy,
  Balat) can be an item on her list, so new levels plug into the same thread.
- Deniz is never seen in the game, only heard through the phone. That keeps the
  art budget small and makes the postcard at the end feel like it's really going
  to someone.
- Deniz is the "Istanbulite" in the title. The list is her teaching you to be one.

## When it arrives, and who gets it

The list only comes **after the player scans their boarding pass** in Chapter 1,
and only if the layover is long enough to leave the airport. The scan is what lets
the game check the time, so the list never invites anyone into the city who can't
make it back (pillar 1).

- **Enough time for the city:** the phone buzzes once, a few seconds after the scan.
  > **Deniz:** wait, you have a layover in ISTANBUL?? ok. do these for me. 🙏
  The list then appears as a note on the phone, titled "for Deniz".
- **Not enough time, or staying airside:** no text from Deniz and no list. These
  players get the airport chapter and the cozy story mode as the plan describes
  them. Deniz isn't part of that mode for now.
- **No boarding pass scanned:** no list.

The "enough time" check uses the same rule as the city itself (`Layover.can_fit()`
with the larger city buffer from the plan, at least as much as Touristanbul asks
for).

## The list

The list is sized to the layover. Deniz only adds items that fit the time, and the
postcard is always the last one. You can do the items in any order, and you don't
have to finish them all.

| # | Item, in Deniz's words | Where | Real tip it carries |
|---|---|---|---|
| 1 | "watch the sun go down from the top of the tower. ask the guide about the guy who flew 🪽" | Galata Tower | Go about an hour before sunset; expect a queue (the tower card we already have) |
| 2 | "walk across Galata Bridge. say hi to the fishermen and eat a balık ekmek" | Galata Bridge | Fish sandwich at the Eminönü end; mind the fishing lines; pickle juice (*turşu suyu*) on the side |
| 3 | "find Hasan amca's simit cart by Yeni Mosque. say hi from me. and pet his cat" | Eminönü | How you address an older man; how to eat simit; street cats |
| 4 | "go see the Blue Mosque. shoes off, look up" | Sultanahmet | Visiting etiquette; it closes to visitors around prayer times |
| 5 | "drink tea at the bottom of the hill, where the boats are" | Karaköy, the walk down from Galata | Tea in tulip glasses, no milk; ask for *açık* if you want it lighter |
| 6 | "send me a postcard before you fly" | Your gate | None. This is where the day comes together |

The order follows the walk: Galata, down to the water, across the bridge, into
Eminönü. Items 1 and 6 are covered by the vertical slice (Galata, plus the gate
screen), items 2 and 3 come next, and the others go live as their levels are
built. Later levels (bazaars, ferry, Balat, Kadıköy) become new items the same way.

**Rules for the list**

- **Item 6 always comes last, and it happens at the gate.** When the layover clock
  says it's time to head back, the screen doesn't just say "go to your gate". It
  says "write Deniz's postcard at your gate". The reminder that keeps people from
  missing their flight becomes the ending of the story (pillar 1).
- **Items that stop fitting your time are greyed out with a kind line from Deniz**,
  never a red lock.
- **Not finishing is fine.** Deniz's last reply thanks you for what you did and
  doesn't mention what you missed (pillar 3).

## Deniz's voice

**Rules**

- Writes like a text message: short, all lowercase, a few emoji, no long paragraphs.
- One real tip per message, slipped in the way a friend would say it, not as a fact.
- Uses one Turkish word at a time and explains it on the spot (*amca*, *açık*,
  *afiyet olsun*).
- Warm and a bit homesick, never sad for long. Teases you, never makes you feel guilty.
- Always on your side about the flight. She would rather you skip something than
  run for the gate.

**Sample messages**

Item 1, sunset from Galata:
> **Deniz:** ok I'm jealous. the water on the left is the Golden Horn, the wide one is the Bosphorus. see the domes across the water? that's where you're going next

After Gizem's couples legend (see "Galata's local character"):
> **Deniz:** they say if you climb it with someone you stay together forever. I climbed it alone so 🙃 your turn

Item 2, Galata Bridge:
> **Deniz:** the fishermen are there every single day, rain or not. don't walk right behind them when they cast 🎣 and get the balık ekmek at the end, with lemon. trust me

Item 3, the simit cart in Eminönü:
> **Hasan amca:** Deniz sent you? The little one who used to steal sesame seeds off my tray! Tell her I said hi.
> **Deniz:** HE REMEMBERS ME 😭 *amca* means uncle. it's how you talk to any older man here, he'll love that you used it
> **Deniz:** tear the simit, don't bite it like a bagel. afiyet olsun 🥯 (= enjoy your meal)

Item 4, the Blue Mosque:
> **Deniz:** shoulders and knees covered, they lend you a scarf at the door if you need one. and check the prayer times, they close to visitors for a bit around each one. worth the wait

Item 5, tea in Karaköy:
> **Deniz:** two glasses minimum, that's the law. if it's too strong just say *açık*, it means light. nobody will judge you (they will a little)

An item that doesn't fit your time:
> **Deniz:** no mosque today, your flight wins. save it for the stopover 😉

Time to head back:
> **Deniz:** ok, time to head back. write me that postcard from your gate, I'm not letting you miss your flight because of me

The postcard reply (the ending):
> **Deniz:** got it. I'm putting it on my fridge. you're basically an Istanbulite now 🧡

## Galata's local character: Gizem, the tower guide (built)

With Hasan amca moving to Eminönü, Galata needs someone who belongs to the tower.
That's **Gizem**, a guide who has taken people up the tower for twelve years and
loves its stories.

- Gizem stands by the tower door. Talking to Gizem is how you hear the tower's two
  legends, in any order. Both are told **as legends**, never as facts.
- **Hezârfen Ahmed Çelebi.** Gizem tells how, in the 17th century, Hezârfen is
  said to have flown from the tower across the Bosphorus to Üsküdar on wings he
  made himself. The story comes from the traveller Evliya Çelebi, and historians
  doubt it really happened, which Gizem admits with a wink.
  - **Optional moment at the top:** tap the tower door ("Climb up") to go out on
    the balcony. Drag sideways to walk round it and see the whole city. Facing
    Üsküdar, swipe up to throw a paper glider at the Maiden's Tower; a strong
    throw lands right by it. It's short, can't fail, and shows off the view.
    Later, a throw could become a postcard photo.
- **The couples legend.** Gizem adds that couples who climb the tower together
  are said to stay together forever. Deniz reacts by text (see "Deniz's voice"),
  which tells you a bit about her. If we later switch to a more sentimental story,
  this legend can become a key moment.
- Gizem also carries the tower's real tips (go an hour before sunset, expect a
  queue), so they come from a person rather than an info card.

## Galata's treat: San Sebastian cheesecake (built)

A small café on the street left of the square serves San Sebastian cheesecake,
which has become a favourite in Istanbul. You get one slice and pour warm chocolate
over it from a blue jug, like the cafés do at the table. It's a side activity, not
a list item, and it can't go wrong: a drizzle, a perfect coat and a chocolate flood
each get a friendly line.

## Galata Bridge: a first-person walk

Galata and Eminönü are joined by the bridge, and crossing it is its own moment. Like
the jet bridge in the airport, the walk switches to **first person**, so you feel
like you're really on the bridge.

- **What you see:** the ornate railing in front of you, fishermen in a long row
  with their rods over the water and buckets at their feet, ferries crossing, and
  Yeni Mosque and Süleymaniye on the skyline ahead, in low golden light.
- **Fish places:**
  - Fishermen you can stop by. One shows you their bucket and says a line.
  - The fish restaurants on the lower level, under the road.
  - A **balık ekmek** (fish sandwich) stall at the Eminönü end, with lemon, salt
    and pickle juice (*turşu suyu*).
- Walking is simple: hold to walk forward, tap things on the way to stop for them.
  The walk is short (well under a minute without stops), and the layover clock
  keeps running like everywhere else (pillar 1).

## The simit moment (Eminönü)

**Now:** in the Galata build, a placeholder simit seller stands in the square.

**With the thread:** simit belongs to Eminönü, by Yeni Mosque and the ferry piers,
so each district has its own treat (cheesecake in Galata, simit in Eminönü). The
placeholder seller moves there when Eminönü is built.

- The cart gets a seller, **Hasan amca**, who knew Deniz as a kid. Walking up to him
  plays one short line (above) instead of the toast. This is the first time the
  city talks back to you.
- You still get the simit stamp, but it shows up as a tick on Deniz's list, not as
  a separate toast.
- **Side quest: make your own simit.** After you've said hi, Hasan amca offers to
  show you how. It's optional, short and cozy, a few gestures:
  1. Roll the dough into two ropes.
  2. Twist them together and close the ring.
  3. Dip it in *pekmez* (grape molasses) water.
  4. Press it into sesame seeds.
  5. Bake it, then watch it turn golden.

  You keep the simit you made as a souvenir for the avatar's Istanbul home, and
  Deniz gets a photo: "you made THAT? ok you can stay". It's a side quest, not a
  list item, so it never counts against your time or the list.
- The simit shop in the IST hall stays as shop dressing. It isn't a quest.

## The cat: Susam

**Now:** the Galata spike has three cats that wander around and sit. They look
lovely but they aren't part of anything. The Galata cats stay as they are.

**With the thread:**

- **Susam** ("sesame") is Hasan amca's cat, so she lives in Eminönü with him.
  She's named after the seeds she waits for under the cart.
- **Susam shows you the way without an arrow.** Once you've said hi to Hasan amca,
  Susam walks ahead of you to Yeni Mosque's courtyard and sits by the steps.
- **Tapping her is optional.** She blinks slowly and Deniz sends one tip: "street
  cats here belong to the whole street. neighbours feed them. let her come to you".
  That's true and useful in real life too (pillar 4).
- **She's in the postcard if you want.** If you took a photo with her, it's one of
  the postcard images you can pick (pillar 5).
- She stays in Eminönü. She's a reason to come back, not a pet you have to look after.

**Art rules for Susam** (so she's easy to see but never bigger than the player):

- **Size:** sitting, her head comes up to about the avatar's knee. Standing, she's
  no longer than about half the avatar's height. Check this with the avatar and
  Susam side by side in the same scene, at the game's normal zoom.
- **Easy to see:** give her a coat no other cat has and that stands out from the
  stones of the square (for example ginger and white). Add a thin dark outline or a
  soft shadow under her so she doesn't get lost on busy tiles.
- **Readable shape:** a clear silhouette with ears and tail, which reads at phone
  size even when she's small.
- **Check on a real phone:** before signing off, take a screenshot on the smallest
  phone we support at normal zoom. Susam should be easy to find in under two seconds.

## What changes when we build this (for later, not this PR)

- A small "for Deniz" app on the phone (the list) and a messages app for the
  replies. The first message is sent by the boarding pass scan, after the time check.
- `data/dialogue/deniz.json` for every Deniz line, so the copy can change without
  touching code. `data/quests/deniz_list.json` for the items and how long each takes.
- **Build order:**
  1. In Galata: Gizem and the two legends, with the paper glider (built).
  2. Galata Bridge: the first-person walk with the fishermen and balık ekmek.
  3. Eminönü: Yeni Mosque, Hasan amca at the cart, the simit-making side quest,
     Susam's walk, and the list tick instead of the simit toast.
- The gate screen becomes the postcard screen for players who have the list.

## Open questions for Bae

1. **Should Deniz ever reply live?** For example, "Deniz is typing…" after you send
   the postcard. It's cute, but it adds a few seconds of waiting.
2. **Returning players.** On a second layover, does Deniz send a new list (for
   Balat, Kadıköy, the ferry)? That could give returning players a reason to come
   back, alongside the Istanbul home.
3. **Players who can't leave.** For now they don't hear from Deniz at all. Should she
   come into the cozy story mode later, or should that mode get its own thread?
4. **Susam's walk.** In Eminönü she leads you to Yeni Mosque's courtyard. Is that
   the right place, or should she lead you somewhere else (the ferry pier, the
   Spice Bazaar)?
