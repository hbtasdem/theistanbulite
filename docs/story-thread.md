# Story thread: Deniz's list

**Status:** revision 4. Bae's answers to the open questions are in. Gizem, her
legends and the paper glider are built. Deniz's list, her three texts, the way back to the airport and the postcard at the gate
are now built in the game (see "What's built").

**What changed in revision 4 (Bae's decisions, Dec 20)**

- **Deniz is not a chat partner.** She sends **one** message with her whole list,
  right after the boarding pass scan (only if there's time to leave the airport).
  You do the list. Items you tick don't get a reply.
- **She texts only twice more:** "time to head back" when it's time to return to
  the airport, and a thank-you once the postcard is posted. No sunset tip.
- **The postcard is your surprise (Bae, Dec 23).** Deniz never asks for one, and
  it isn't on her list. At the gate, the game notices the postbox and suggests it.
  That's why her thank-you is genuinely surprised.
- **Her text comes before the Touristanbul tip.** At the signs, the tip waits
  until you've read her text on the phone and swiped the phone away. Then the
  tip, then you choose the city or Transfer.
- **The postcard goes to New York**: Deniz lives in the West Village. The address
  uses a made-up street number, so it feels real without pointing at anyone's home.
- **Not in this version:** passengers who stay in the airport (they will need a
  story of their own, designed later) and returning players (after we ship).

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
texts a list of things to do for her. The list is why you go to each place. You do
the list, and at your gate you surprise her with a postcard. The tips come from that friend,
written into her list, not from an info card.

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
- **She lives in New York now**, in the West Village. That's where the postcard goes.
- **She isn't a chat partner.** She texts three times in the whole layover (see
  "Deniz's three texts"), so the city stays the star and the phone stays quiet.
- Deniz is the "Istanbulite" in the title. The list is her teaching you to be one.

## When it arrives, and who gets it

The list only comes **after the player scans their boarding pass** in Chapter 1,
and only if the layover is long enough to leave the airport. The scan is what lets
the game check the time, so the list never invites anyone into the city who can't
make it back (pillar 1).

- **Enough time for the city:** the phone buzzes once, a few seconds after the scan.
  > **Deniz:** Wait, you have a layover in Istanbul?! I'm so jealous.
  > **Deniz:** I made you a list of my favourite things. Do them for me! 🙏

  The list comes with the message, as a note on the phone titled "for Deniz".
- **Not enough time, or staying airside:** no text from Deniz and no list. These
  players get the airport chapter and the cozy story mode as the plan describes
  them. Deniz isn't part of that mode for now. **They will still need a storyline
  that takes them all around the airport**; that's designed later, separately.
- **No boarding pass scanned:** no list.

The "enough time" check uses the same rule as the Arrivals sign
(`Layover.can_fit(CITY_TRIP_MINUTES)`, 6 hours plus the 90 minutes to reach the
gate, at least as much as Touristanbul asks for).

## Deniz's three texts

Deniz texts exactly three times. Each one is about **you**, not about more tasks.

1. **Her list**, after the boarding pass scan (above).
2. **Time to head back**, in the city, when it's time to return to the airport:
   > **Deniz:** Time to head back to the airport!
   > **Deniz:** Don't you dare miss your flight because of me. Safe travels! ✈️

   This turns the never-miss-a-flight reminder into something warm instead of a
   system alert (pillar 1). It comes 30 minutes before you really have to leave,
   and the clock waits there, so the way back always fits.
3. **Thank you**, a few seconds after you post the postcard at your gate. You send
   her a photo of it ("It's in the post! 📮"), and she answers:
   > **Deniz:** Wait, you sent me a postcard?! 😭
   > **Deniz:** It's going on my fridge the second it arrives. You're basically an Istanbulite now. 🧡

   It thanks you for what you did and never mentions what you missed (pillar 3).

Ticking an item doesn't get a reply. The game shows a small "Ticked off Deniz's
list" line instead, and the item gets a tick on her list.

## The list

The list is sized to the layover. Deniz only adds items that fit the time. The
postcard is not on it: that's your own surprise for her. You can do the items in any order, and you don't
have to finish them all.

| # | Item, in Deniz's words | Where | Real tip it carries |
|---|---|---|---|
| 1 | "Climb Galata Tower! You can see the whole city from the top, even where the Golden Horn meets the Bosphorus." | Galata Tower | Go about an hour before sunset; expect a queue (the tower card we already have) |
| 2 | "Walk across the Galata Bridge, say hi to the fishermen, and eat a balık ekmek (a fish sandwich) with lemon." | Galata Bridge | Fish sandwich at the Eminönü end; mind the fishing lines; pickle juice (*turşu suyu*) on the side |
| 3 | "Find Hasan amca's simit cart by the Yeni Mosque. Say hi from me, and pet his cat." | Eminönü | How you address an older man; how to eat simit; street cats |
| 4 | "Go and see the Blue Mosque. Take your shoes off and look up." | Sultanahmet | Visiting etiquette; it closes to visitors around prayer times |
| 5 | "Drink tea in a tea garden. Two glasses minimum, that's the law!" | Karaköy, the walk down from Galata | Tea in tulip glasses, no milk; ask for *açık* if you want it lighter |

The order follows the walk: Galata, down to the water, across the bridge, into
Eminönü. Items 1 and 5 are covered by the vertical slice (Galata), items 2 and 3
come next, and the others go live as their levels are
built. Later levels (bazaars, ferry, Balat, Kadıköy) become new items the same way.

**Rules for the list**

- **The postcard is never on the list.** When it's time to head back, Deniz
  only says not to miss your flight. At the gate, the postbox is there, and the
  game suggests surprising her. The calm time at the gate that keeps people from
  missing their flight becomes the ending of the story (pillar 1).
- **Each item carries its real tip in the item itself**, since Deniz doesn't reply
  to ticks. For example: "Climb Galata Tower! You can see the whole city from the top,
  even where the Golden Horn meets the Bosphorus. Go an hour before sunset if you
  can."
- **Items that stop fitting your time are greyed out with a kind line from Deniz**,
  never a red lock.
- **Not finishing is fine.** Deniz's last reply thanks you for what you did and
  doesn't mention what you missed (pillar 3).

## The postcard (built)

The last item, written at your gate after the trip back from the city.

- **Pick a picture.** Istanbul from the sky is always there (you saw it landing).
  Galata at golden hour comes from the postcard rack, and the view from Galata
  Tower from ticking the tower.
- **Write it with a few taps.** The back shows your message, a tulip stamp and
  Deniz's address. You tap lines to add or take them out, up to five. The lines
  come from what you did ("I found the Golden Horn from the top of Galata Tower",
  "Two glasses of tea. I obeyed the law.", "I poured chocolate all over a San
  Sebastian cheesecake"), plus a hello and a goodbye. No typing, so it takes
  seconds (pillar 2).
- **The address:** Deniz, 812 Perry Street, Apt 3, West Village, New York, NY 10014,
  USA. Perry Street and the zip code are real; the street number is made up.
- **Post it** in the yellow postbox at the gate ("POSTA"), then Deniz's thank-you
  arrives.

## Deniz's voice

**Rules**

- Writes like a warm text message: full sentences with normal capitals and
  punctuation, a few emoji, no long paragraphs. (Bae, Dec 23: the all-lowercase
  style read as chopped.)
- One real tip per message, slipped in the way a friend would say it, not as a fact.
- Uses one Turkish word at a time and explains it on the spot (*amca*, *açık*,
  *afiyet olsun*).
- Warm and a bit homesick, never sad for long. Teases you, never makes you feel guilty.
- Always on your side about the flight. She would rather you skip something than
  run for the gate.

**Where her tips go now**

Since Deniz only texts three times, the tips she used to send after each item move
to two places:

- **Into her list**, one tip per item, in her words (see the table above and
  `data/quests/deniz_list.json`).
- **Into the locals.** People in the city carry the rest in person. For example,
  Hasan amca says it himself:
  > **Hasan amca:** Deniz sent you? The little one who used to steal sesame seeds off my tray! Tell her I said hi.

  and shows you how to tear a simit rather than bite it. The tower guide tells the
  couples legend, without a text from Deniz.

An item that doesn't fit your time is greyed out on the list with a line from her,
written in advance (not a new text):
> No mosque today. Your flight comes first, so save it for next time.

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
  are said to stay together forever. (Deniz doesn't text about it: she only texts
  three times. Gizem could mention that "a girl called Deniz climbed it alone
  once", which tells you a bit about her.) If we later switch to a more
  sentimental story, this legend can become a key moment.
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

## The simit moment (Eminönü, built)

Simit belongs to Eminönü, by Yeni Mosque and the ferry piers, so each district has
its own treat (cheesecake in Galata, simit in Eminönü). **Built (Dec 23):** the
simit cart moved from Galata to Eminönü, and Galata's old seller (Kemal Bey) is
gone, along with his granddaughter Defne's story (Bae's call). Where his cart
stood in Galata's square, there's now a bench with a cat on it.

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

  You keep the simit you made as a souvenir for the avatar's Istanbul home. It's a
  side quest, not a list item, so it never counts against your time or the list.
  (It can become a line on the postcard: "I made my own simit!")
- The simit shop in the IST hall stays as shop dressing. It isn't a quest.

## The cat: Susam

**Now:** the Galata spike has three cats that wander around and sit. They look
lovely but they aren't part of anything. The Galata cats stay as they are.

**With the thread:**

- **Susam** ("sesame") is Hasan amca's cat, so she lives in Eminönü with him.
  She's named after the seeds she waits for under the cart.
- **Finding Susam is a clear little story, not a hidden extra** (Bae, Dec 23: just
  following her wasn't obvious). The first time you make a simit with Hasan amca,
  the oven's crackle scares her off. Hasan amca asks you to check on her and gives
  you some cat food. The camera glides over to show her hiding by the fountain in
  Yeni Mosque's courtyard, the goal at the top says "Find Susam in Yeni Mosque's
  courtyard", and she has a "Susam" label over her until you find her.
- **Finding her:** she eats, rubs against your legs, and you get a real tip:
  street cats belong to the whole street, neighbours feed them and take them to the
  vet, and if you want to help, leave food and water and let the cat come to you.
  That's true and useful in real life too (pillar 4). After that she lives in the
  courtyard; tap her any time for a slow blink.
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

## What's built (December 20)

- **The list arrives after the scan.** In the IST hall, a few seconds after the
  boarding pass scan (and only with time to leave the airport), a banner slides
  down: Deniz. The phone gets two new apps with tabs: **Messages** and
  **For Deniz** (her list). The Touristanbul tip waits until you've read her text and put the phone away.
- **The live items** are the ones whose levels exist: Galata Tower, tea in a tea
  garden (Galata's tea garden, standing in for Karaköy for now).
  The bridge, Hasan amca and the Blue Mosque are written and switch on as their
  levels are built.
- **Ticking:** going up the tower (Gizem's door, then the balcony) ticks the
  tower, and pouring tea ticks the tea. The clock moves on by the item's time.
  Items that stop fitting grey out with her line.
- **Head back:** when it's time, Deniz texts, the goal changes and a **To the
  airport** button glows. That button works at any time; the city map plays the
  trip home and you arrive at your gate.
- **The gate:** a new gate scene with the window, your plane and a yellow postbox.
  The game suggests surprising Deniz with a postcard. Write and post it; her
  surprised thank-you arrives a moment later.
- **The words** live in `data/dialogue/deniz.json` and `data/quests/deniz_list.json`,
  so the copy can change without touching code.

**Build order from here**

1. ~~In Galata: Gizem and the two legends, with the paper glider.~~ Built.
2. ~~Eminönü: Yeni Mosque and its courtyard, the Spice Bazaar, the ferry iskele,
   Hasan amca at the cart, making simit with him, finding Susam, and the list
   tick.~~ Built (PR #18). Until the bridge walk exists, the bridge exits take
   you straight across (the clock moves on 15 minutes).
3. Galata Bridge: the first-person walk with the fishermen. At the Eminönü end, a
   short balık ekmek activity. If it feels like too much food, swap it for taking
   a photo with a fisherman to send Deniz (Bae, Dec 23).

## Open questions for Bae

**Answered (Dec 20)**

1. ~~Should Deniz ever reply live?~~ No. One message with the list, then the
   postcard. Only two more texts: "time to head back" and a thank-you.
2. ~~Returning players?~~ Later, after we ship this version.
3. ~~Players who can't leave?~~ Later, separately. They'll still need a storyline
   that takes them all around the airport.

**Still open**

4. ~~The tower guide's name.~~ Gizem.
5. ~~Susam's walk.~~ Replaced (Dec 23): she runs off when the oven is lit, and
   Hasan amca asks you to find her in Yeni Mosque's courtyard.
